local addon, frames, timers = {}, {}, {}
local now, balance, cap = 0, 100, 25000
local combatAmount, pvp, battleground, tracking = nil, false, false, true
local secret, restricted = {}, {}
function issecretvalue(value) return value == secret end
function canaccesstable(value) return value ~= restricted end
function CreateFrame()
    local frame = { events = {} }
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:SetScript(_, handler) self.dispatch = handler end
    frames[#frames + 1] = frame
    return frame
end
function GetTime() return now end
C_Timer = { After = function(delay, callback) timers[#timers + 1] = { when = now + delay, callback = callback } end }
C_CurrencyInfo = { GetCurrencyInfo = function(id)
    assert(id == 1792)
    return { quantity = balance, maxQuantity = cap }
end }
C_CombatText = { GetCurrentEventInfo = function() return combatAmount end }
C_QuestLog = { GetQuestRewardCurrencies = function(id)
    if id == 10 then return restricted end
    if id == 11 then return { { currencyID = 1792, totalRewardAmount = secret } } end
    return { { currencyID = 1792, totalRewardAmount = 20 } }
end }
for _, file in ipairs({ "Ledger", "Encounter", "Core", "Honor" }) do
    assert(loadfile("NamesInRed/" .. file .. ".lua"))("NamesInRed", addon)
end
function addon.RecordingPvPOrigin()
    if battleground then return tracking and "battleground" or nil end
    return pvp and "world" or nil
end
local function Fire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events[event] then frame.dispatch(frame, event, ...) end
    end
end
local function Advance(delta)
    local finish = now + delta
    while #timers > 0 do
        table.sort(timers, function(a, b) return a.when < b.when end)
        if timers[1].when > finish then break end
        local timer = table.remove(timers, 1)
        now = timer.when
        timer.callback()
    end
    now = finish
end
local function Currency(delta, source, destroy)
    balance = balance + delta
    Fire("CURRENCY_DISPLAY_UPDATE", 1792, balance, delta, source, destroy)
end
local function CombatText(value)
    combatAmount = value
    Fire("COMBAT_TEXT_UPDATE", "HONOR_GAINED")
end
local function Chat(amount, line)
    Fire("CHAT_MSG_COMBAT_HONOR_GAIN", ("You have been awarded %d honor points."):format(amount),
        nil, nil, nil, nil, nil, nil, nil, nil, nil, line)
end
local ledger = addon.Ledger
local migrate = {
    rivals = { ["Player-test"] = { encounters = { { honor = 5 }, { honor = 5, skirmishID = "known" } } } },
    version = 1, unassignedRewards = { honor = 7 },
    skirmishes = {
        known = { allies = {}, enemies = {}, events = {}, unassignedRewards = { honor = 4 },
            rewards = { ["Player-test"] = { honor = 6 } } },
        demo = { allies = {}, enemies = {}, events = {}, unassignedRewards = { honor = 99 }, demoFaction = "Alliance" },
    },
}
addon.db = ledger.Open(migrate)
local function Check(expected)
    assert(ledger.RecordedHonor(addon.db) == expected, "expected " .. expected .. ", got " .. ledger.RecordedHonor(addon.db))
end
Check(22)
assert(ledger.Overview(addon.db).honor == 22)
ledger.Open(migrate)
Check(22)
assert(ledger.MoveUnassignedRewards(migrate, migrate.skirmishes.known, 0, 7, "Player-test"))
Check(22)
assert(ledger.InitializeHonorBalance(migrate, 0)) -- Existing award regressions run after initialization.

Currency(20, 7) -- initialization before the player enters the world
Fire("QUEST_TURNED_IN", 2)
Advance(3)
Fire("PLAYER_ENTERING_WORLD")
Check(22)
Currency(20, 6, 4)
Fire("QUEST_TURNED_IN", 2)
Currency(5, 6) -- unverified positive delta, including possible refunds
Currency(-2, nil, 4) -- spending
Fire("CURRENCY_DISPLAY_UPDATE", 1792, balance, nil)
Advance(3)
Check(22)

-- Earned rewards outside a combat record and with BG recording disabled.
Chat(9, 1)
CombatText(9)
Chat(9, 1) -- duplicate line
Advance(0.1)
Chat(9, 2)
CombatText("9")
Currency(9, 5)
Advance(3)
Check(40)
battleground, tracking = true, false
CombatText(13)
Currency(13, 9)
CombatText(-2)
Advance(3)
Check(53)
assert(not addon.db.skirmishes["world:1"] and addon.db.skirmishes.known.rewards["Player-test"].honor == 13)

-- Two rapid quest turn-ins. The matching currency signal can arrive
-- before or after the turn-in, and matching combat text remains one grant.
Currency(20, 3, 18)
Fire("QUEST_TURNED_IN", 3)
Advance(0.2)
Fire("QUEST_TURNED_IN", 4)
Currency(20, 3, 18)
CombatText(20)
Advance(3)
Check(93)

-- At the cap a quest preview does not prove that the whole reward landed.
balance = cap - 7
Fire("PLAYER_LEAVING_WORLD")
Fire("PLAYER_ENTERING_WORLD")
Fire("QUEST_TURNED_IN", 5)
Currency(7, 3, 18)
Chat(20, 7)
CombatText(7)
Fire("CURRENCY_DISPLAY_UPDATE", 1792, balance, 0, 2)
Advance(3)
Check(100)
Fire("QUEST_TURNED_IN", 6)
Fire("CURRENCY_DISPLAY_UPDATE", 1792, balance, 0, 2)
Advance(3)
Check(100)

CombatText(secret)
Fire("QUEST_TURNED_IN", 10)
Fire("QUEST_TURNED_IN", 11)
Fire("CURRENCY_DISPLAY_UPDATE", 1792, secret, 20, 1)
Fire("CURRENCY_DISPLAY_UPDATE", 1792, balance, secret, 1)
Fire("CURRENCY_DISPLAY_UPDATE", 1792, balance, 20, secret)
Fire("CURRENCY_DISPLAY_UPDATE", 1792, balance, 20, 1, secret)
Advance(3)
Check(100)
CombatText(4)
Fire("PLAYER_LEAVING_WORLD")
Fire("PLAYER_ENTERING_WORLD")
Chat(4, 3)
Fire("PLAYER_LOGOUT")
Check(104)
ledger.RecalculateOverview(migrate)
ledger.Open(migrate)
ledger.Open(migrate)
Check(104)
CombatText(50)
addon.ResetData()
Advance(3)
Check(0)
assert(not next(migrate.rivals) and not migrate.skirmishes)
assert(ledger.Open(migrate).recordedHonor == 0)

local function LoadForBalance(saved, wallet)
    Fire("PLAYER_LEAVING_WORLD")
    addon.db, balance = ledger.Open(saved), wallet
    Fire("PLAYER_ENTERING_WORLD")
end
for _, example in ipairs({
    { history = 209, wallet = 341, expected = 341 },
    { history = 500, wallet = 341, expected = 500 },
    { history = 0, wallet = 341, expected = 341 },
    { recorded = 209, wallet = 341, expected = 341 },
    { recorded = 500, wallet = 341, expected = 500 },
    { recorded = 209, wallet = 0, expected = 209 },
}) do
    local saved = { version = 1, rivals = {}, unassignedRewards = { honor = example.history }, recordedHonor = example.recorded }
    LoadForBalance(saved, example.wallet)
    assert(ledger.NeedsHonorBalance(saved))
    Advance(3)
    Check(example.expected)
    assert(not ledger.NeedsHonorBalance(saved))
    LoadForBalance(saved, 700)
    Advance(3)
    Check(700)
    LoadForBalance(saved, 100)
    Advance(3)
    Check(700)
end
local existing = { version = 1, rivals = {}, recordedHonor = 5397, honorBalanceVersion = 1 }
LoadForBalance(existing, 5400)
Advance(3)
Check(5400)
assert(not existing.unassignedRewards and not existing.skirmishes and not existing.battlegroundArchive)
balance = 6000
Fire("PLAYER_LEAVING_WORLD")
Fire("PLAYER_ENTERING_WORLD")
Fire("CURRENCY_DISPLAY_UPDATE", 1792, balance, nil)
Advance(3)
Check(5400)
LoadForBalance(existing, 6000)
Currency(-100, nil, 4)
Advance(3)
Check(6000)
LoadForBalance(existing, secret)
Advance(3)
assert(ledger.NeedsHonorBalance(existing))
balance = 6100
Fire("PLAYER_REGEN_ENABLED")
Advance(3)
Check(6100)
LoadForBalance(nil, secret)
Advance(3)
assert(ledger.NeedsHonorBalance(addon.db))
CombatText(9)
Advance(3)
Check(9)
assert(ledger.NeedsHonorBalance(addon.db))
balance = 330
Fire("PLAYER_REGEN_ENABLED")
Currency(11, 5)
CombatText(11)
Chat(11, 100)
Advance(3)
Check(341)
Currency(6, 5)
CombatText(6)
Advance(3)
Check(347)
Currency(-100, nil, 4)
ledger.RecalculateOverview(addon.db)
Advance(3)
Check(347)

-- A grant can be in the wallet before the login callback reads it.
Fire("PLAYER_LEAVING_WORLD")
addon.db, balance = ledger.Open({ version = 1, rivals = {}, recordedHonor = 209 }), 341
CombatText(11)
Fire("PLAYER_ENTERING_WORLD")
Chat(11, 101)
Advance(3)
Check(341)
LoadForBalance({ version = 1, rivals = {}, recordedHonor = 500 }, 341)
Currency(11, 5)
CombatText(11)
Advance(3)
Check(511)
LoadForBalance(nil, 341)
addon.ResetData() -- Clear even while the first readable balance is pending.
Advance(3)
Check(0)
LoadForBalance(addon.db, 341)
Advance(3)
Check(0)
Currency(5, 5)
CombatText(5)
Advance(3)
Check(5)
LoadForBalance({ version = 1, rivals = {}, recordedHonor = 5, honorBalanceReset = addon.db.honorBalanceReset }, 346)
Advance(3)
Check(5)

-- Observed Forever grant: source 3, non-nil loss sentinel and a real
-- wallet delta. The quest event may arrive without a readable reward.
LoadForBalance({ version = 1, rivals = {}, recordedHonor = 621, honorBalanceVersion = 1 }, 621)
Currency(30, 3, 18)
Fire("QUEST_TURNED_IN", 10)
Advance(3)
Check(651)
Currency(-12, nil, 4)
Currency(12, 3, 4)
Currency(8, 6, 18)
Advance(3)
Check(651)
Currency(20, 3, 18)
Fire("QUEST_TURNED_IN", 2)
CombatText(20)
Chat(20, 112)
Advance(3)
Check(671)

local function CurrencyRow(quantity, delta, source)
    return { kind = "HONOR_CURRENCY_UPDATE", currencyID = 1792, quantity = quantity,
        quantityChange = delta, quantityGainSource = source, destroyReason = 18, instanceType = "none", inCombat = false,
        status = { quantity = "readable", quantityChange = "readable", quantityGainSource = "readable",
            destroyReason = "readable" } }
end
NamesInRedDebugDB = { version = 1, rows = { CurrencyRow(621, 80, 49), CurrencyRow(651, 30, 3), CurrencyRow(666, 15, 6) } }
local droppedQuest = { version = 1, rivals = {}, recordedHonor = 636, honorBalanceVersion = 1 }
LoadForBalance(droppedQuest, 666)
Check(636)
Advance(1)
CombatText(30)
Advance(3)
Check(666)
LoadForBalance(droppedQuest, 666)
Advance(3)
Check(666)
addon.ResetData()
LoadForBalance(addon.db, 666)
Check(0)
print("Global Honor awards, matching, caps, scope, migration and resets passed")
