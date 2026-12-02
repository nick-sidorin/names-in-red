local _, addon = ...
local Readable, SafeRead = addon.Readable, addon.SafeRead
local windowSeconds, lineLimit = 2, 256
local pending, lastHK
local lines, lineOrder, lineIndex = {}, {}, 0
local earned, currencyReady, lastBalance
-- Observed on Forever for a quest grant. The generated event documents
-- numbers, not gain-source enum names. Other sources still need a witness.
local questGainSource, observedGrantDestroyReason = 3, 18

local function Amount(value)
    if type(value) == "number" and value >= 1 and value < math.huge then return math.floor(value) end
end

local function Balance(value)
    if type(value) == "number" and value >= 0 and value < math.huge then return value end
end

local function Accessible(value)
    return type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function HonorCurrency()
    local info = SafeRead(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, addon.characterHonorCurrencyID)
    if Accessible(info) then return info end
end

local function CurrencyBalance()
    local info = HonorCurrency()
    return info and Balance(Readable(info.quantity))
end

local function Nearby(first, second)
    return math.abs(first.at - second.at) <= windowSeconds
end

local function MergeWitness(awards, witness, kind)
    local amount = witness.amount
    for _, award in ipairs(awards) do
        if not award[kind] and Nearby(award, witness) and award.amount == amount then
            award[kind] = true
            award.amount = amount
            return
        end
    end
    awards[#awards + 1] = { [kind] = true, amount = amount, at = witness.at }
end

local function MergeCappedQuest(awards, currency, expected)
    local nominal, applied, nominalIndex, ambiguous
    for index, award in ipairs(awards) do
        if not award.quest and Nearby(award, currency) then
            if award.amount == expected then
                if nominal then ambiguous = true else nominal, nominalIndex = award, index end
            elseif award.amount == currency.amount then
                if applied then ambiguous = true else applied = award end
            end
        end
    end
    if not nominal then
        MergeWitness(awards, currency, "quest")
    elseif not ambiguous and applied and Nearby(nominal, applied)
        and not (nominal.chat and applied.chat) and not (nominal.text and applied.text) then
        applied.chat, applied.text, applied.quest = applied.chat or nominal.chat, applied.text or nominal.text, true
        table.remove(awards, nominalIndex)
    else
        nominal.amount, nominal.quest = currency.amount, true
    end
end

local function FlushEarned(batch, deferBalance)
    if earned ~= batch then return end
    earned = nil
    if addon.db ~= batch.db then return end
    local awards = {}
    for _, witness in ipairs(batch.chat) do MergeWitness(awards, witness, "chat") end
    for _, witness in ipairs(batch.text) do MergeWitness(awards, witness, "text") end
    -- Match exact deltas first. Two same-sized turn-ins can consume two
    -- separate currency events, even when the notifications interleave.
    for index, quest in ipairs(batch.quests) do
        for _, currency in ipairs(batch.currency) do
            if not currency.used and currency.amount == quest.amount and Nearby(quest, currency) then
                batch.quests[index], currency.used = false, true
                MergeWitness(awards, currency, "quest")
                break
            end
        end
    end
    for _, currency in ipairs(batch.currency) do
        if currency.capped and not currency.used then
            local matched
            for index, quest in ipairs(batch.quests) do
                if quest and quest.amount > currency.amount and Nearby(quest, currency) then
                    if matched then matched = nil; break end
                    matched = index
                end
            end
            if matched then
                MergeCappedQuest(awards, currency, batch.quests[matched].amount)
                batch.quests[matched], currency.used = false, true
            end
        end
    end
    for _, currency in ipairs(batch.currency) do
        if currency.questSource and not currency.used then
            MergeWitness(awards, currency, "quest")
        end
    end
    local total = 0
    for _, award in ipairs(awards) do total = total + award.amount end
    local ledger = addon.Ledger
    if total > 0 then ledger.RecordEarnedHonor(batch.db, total) end
    local initialized
    if not deferBalance and currencyReady and ledger.NeedsHonorBalance(batch.db) then
        local balance = CurrencyBalance()
        if balance then
            -- The wallet can already include the grants just settled above.
            -- Set a floor after settling, rather than adding the wallet first.
            initialized = ledger.InitializeHonorBalance(batch.db, math.max(balance, batch.balanceFloor or 0))
        end
    end
    if total > 0 or initialized then
        if addon.RefreshBook then addon.RefreshBook() end
    end
end

local function FinishEarnedWhenQuiet(batch)
    if earned ~= batch then return end
    local remaining = batch.deadline - GetTime()
    if remaining > 0 then
        C_Timer.After(remaining, function() FinishEarnedWhenQuiet(batch) end)
    else
        FlushEarned(batch)
    end
end

local function EarnedBatch()
    local now = GetTime()
    local balanceFloor
    if earned and (earned.db ~= addon.db or now >= earned.deadline) then
        if earned.db == addon.db then balanceFloor = earned.balanceFloor end
        -- An arriving event can already be reflected in the live wallet.
        FlushEarned(earned, true)
    end
    if not earned then
        local batch = { db = addon.db, deadline = now + windowSeconds, balanceFloor = balanceFloor,
            chat = {}, text = {}, quests = {}, currency = {} }
        earned = batch
        C_Timer.After(windowSeconds, function() FinishEarnedWhenQuiet(batch) end)
    end
    earned.deadline = now + windowSeconds
    return earned, now
end

local function EarnedWitness(kind, value)
    local batch, now = EarnedBatch()
    value.at = now
    table.insert(batch[kind], value)
end

local function ScheduleHonorBalance(balance)
    if not currencyReady or not addon.Ledger.NeedsHonorBalance(addon.db) then return end
    local batch = EarnedBatch()
    if balance then batch.balanceFloor = math.max(batch.balanceFloor or 0, balance) end
end

function addon.ResetEarnedHonorTracking()
    earned = nil
end

local function SessionHK()
    local count = GetPVPSessionStats and Readable(GetPVPSessionStats())
    return type(count) == "number" and count or nil
end

function addon.ResetHonorTracking()
    pending, lastHK = nil, SessionHK()
end

function addon.ReconcileHonorWindow(window, battle)
    local claim = window and window.honorClaim
    if not claim or addon.db ~= claim.db or not window.record or window.record.battle ~= battle then return end
    local target = claim.hkAt and not window.rewardAttributed and addon.OutgoingRewardOpponent
        and addon.OutgoingRewardOpponent(battle, window.segment, window.rewardCorpse,
            claim.hkAt - window.began, claim.honorAt - window.began)
    if addon.Ledger.MoveUnassignedRewards(claim.owner, battle, claim.honorableKills, claim.honor, target) then
        claim.owner = battle
        if target then
            window.rewardAttributed, window.honorClaim = true, nil
            return true
        end
    end
    if claim.owner == battle and not claim.hkAt then window.honorClaim = nil end
end

local function RememberWindowAward(batch, owner, hk, honor)
    local window = batch.window
    if not window or batch.conflict or batch.unlinkedKill or batch.unscopedReward or batch.hkUncertain or batch.kills ~= 0 then return end
    local claim = window.honorClaim
    if not claim then
        claim = { db = batch.db, owner = owner, honorableKills = hk, honor = honor }
        window.honorClaim = claim
        if hk == 1 and honor > 0 and batch.messages == 1 and batch.honorAt
            and (batch.currencyUpdates == 0 or (batch.currencyUpdates == 1 and batch.currencyHonor == honor)) then
            claim.hkAt, claim.honorAt = batch.hkAt, batch.honorAt
        end
    elseif claim.owner == owner then
        claim.honorableKills, claim.honor = claim.honorableKills + hk, claim.honor + honor
        claim.hkAt, claim.honorAt = nil, nil
    else
        claim.hkAt, claim.honorAt = nil, nil
    end
end

local function Save(batch)
    if pending ~= batch then return end
    pending = nil
    if addon.db ~= batch.db then return end
    local hk = batch.hk
    local honor = batch.chatHonor
    if honor == 0 and batch.messages == 1 and batch.currencyUpdates == 1 then honor = batch.currencyHonor end
    if hk == 0 and honor == 0 then return end

    local db, ledger = batch.db, addon.Ledger
    local id, battle = batch.id, batch.battle
    local record = batch.window and batch.window.record
    if not battle and batch.kills == 0 and record then id, battle = record.id, record.battle end
    if batch.conflict or batch.unlinkedKill or batch.unscopedReward or not battle or not db.skirmishes or db.skirmishes[id] ~= battle then
        ledger.AddRewards(db, "unassignedRewards", hk, honor)
        -- Keep a live claim on this exact window while the total is safely
        -- counted in the journal. A later confirmation moves it once.
        if not battle then RememberWindowAward(batch, db, hk, honor) end
        if addon.RefreshBook then addon.RefreshBook() end
        if addon.NotePvPDiagnostic then addon.NotePvPDiagnostic("reward-unassigned-skirmish") end
        return
    end
    if batch.kills == 1 and hk == 1 and batch.targetID and not batch.hkUncertain then
        local targetHonor = 0
        if batch.messages == 1 and (batch.currencyUpdates ~= 1 or batch.currencyHonor == honor) then
            targetHonor = honor
        end
        ledger.AddSkirmishRewards(battle, batch.targetID, hk, targetHonor)
        hk, honor = 0, honor - targetHonor
    end
    if hk > 0 or honor > 0 then
        ledger.AddSkirmishRewards(battle, nil, hk, honor)
        RememberWindowAward(batch, battle, hk, honor)
        if not addon.ReconcileHonorWindow(batch.window, battle) and addon.NotePvPDiagnostic then
            addon.NotePvPDiagnostic("reward-unassigned-opponent")
        end
    end
    addon.RecordSkirmish(id, battle)
end

local function FinishWhenQuiet(batch)
    if pending ~= batch then return end
    local remaining = batch.deadline - GetTime()
    if remaining > 0 then
        C_Timer.After(remaining, function() FinishWhenQuiet(batch) end)
    else
        Save(batch)
    end
end

local function CurrentBatch()
    local now = GetTime()
    local origin = addon.RecordingPvPOrigin()
    local instanceMapID = origin == "battleground" and addon.BattlegroundMapID() or nil
    local window = addon.HonorWorldWindow and addon.HonorWorldWindow()
    if pending and (pending.origin ~= origin or pending.instanceMapID ~= instanceMapID or now >= pending.deadline) then
        Save(pending)
    end
    if pending then
        if window and pending.window and window ~= pending.window then pending.conflict = true end
        pending.window = pending.window or window
        pending.deadline, pending.currentWindow = now + windowSeconds, window
        return pending
    end
    local batch = { kills = 0, hk = 0, messages = 0, currencyUpdates = 0, chatHonor = 0,
        deadline = now + windowSeconds, db = addon.db, origin = origin, instanceMapID = instanceMapID,
        window = window, currentWindow = window }
    pending = batch
    C_Timer.After(windowSeconds, function() FinishWhenQuiet(batch) end)
    return batch
end

function addon.ObserveHonorKill(id, battle, targetID)
    local batch = CurrentBatch()
    batch.kills = batch.kills + 1
    if not battle then
        batch.unlinkedKill = true
    elseif batch.battle and battle ~= batch.battle then
        batch.conflict = true
    elseif not batch.battle then
        batch.id, batch.battle, batch.targetID = id, battle, targetID
    end
end

function addon.HonorFromChat(message)
    if type(message) ~= "string" then return end
    -- The actual ruRU Forever message contains a Blizzard plural marker.
    return tonumber((message:match("^Вы получили (%d+) |4очко чести:очка чести:очков чести;%.$")
        or message:match("^You have been awarded (%d+) honor points?%.$")))
end

local handlers = {}

local function RecoverHistoricalQuest(balance)
    local db, ledger = addon.db, addon.Ledger
    if not balance or earned or db.honorQuestRecoveryChecked or ledger.NeedsHonorBalance(db) then return end
    db.honorQuestRecoveryChecked = true
    local log = NamesInRedDebugDB
    if type(log) ~= "table" or log.version ~= 1 or type(log.rows) ~= "table" then return end
    local before, missing
    for _, row in ipairs(log.rows) do
        if type(row) == "table" and row.kind == "HONOR_CURRENCY_UPDATE" and row.currencyID == addon.characterHonorCurrencyID then
            local status = row.status or {}
            local quantity = status.quantity == "readable" and Balance(row.quantity) or nil
            local delta = status.quantityChange == "readable" and row.quantityChange or nil
            if not before or not quantity or type(delta) ~= "number" or delta < 0 or quantity - before ~= delta then
                missing = nil
            elseif delta > 0 and row.instanceType == "none" and row.inCombat == false
                and status.quantityGainSource == "readable" and row.quantityGainSource == questGainSource
                and status.destroyReason == "readable" and row.destroyReason == observedGrantDestroyReason then
                missing = missing == nil and delta or false
            end
            before = quantity
        end
    end
    if missing and before == balance and ledger.RecordedHonor(db) + missing == balance then
        ledger.RecordEarnedHonor(db, missing)
        if addon.RefreshBook then addon.RefreshBook() end
    end
end

function handlers.PLAYER_ENTERING_WORLD()
    addon.ResetHonorTracking()
    lastBalance = CurrencyBalance()
    RecoverHistoricalQuest(lastBalance)
    currencyReady = true
    ScheduleHonorBalance(lastBalance)
end

function handlers.PLAYER_REGEN_ENABLED()
    ScheduleHonorBalance()
end

function addon.CloseHonorTracking()
    if pending then Save(pending) end
    lastHK = nil
end

function handlers.PLAYER_LEAVING_WORLD()
    currencyReady, lastBalance = nil, nil
    addon.CloseHonorTracking()
end

function handlers.PLAYER_LOGOUT()
    addon.CloseHonorTracking()
    if earned then FlushEarned(earned) end
end

function handlers.PLAYER_PVP_KILLS_CHANGED(unit)
    unit = Readable(unit)
    if unit and unit ~= "player" then return end
    local count = SessionHK()
    if count and lastHK and count > lastHK then
        local batch = CurrentBatch()
        batch.hk = batch.hk + count - lastHK
        batch.hkAt = GetTime()
        if not batch.currentWindow and not batch.battle then batch.unscopedReward = true end
    elseif (not count or (lastHK and count < lastHK)) and pending then
        pending.hkUncertain = true
    end
    lastHK = count
end

function handlers.CHAT_MSG_COMBAT_HONOR_GAIN(message, _, _, _, _, _, _, _, _, _, lineID)
    lineID = Readable(lineID)
    if type(lineID) == "number" and lineID > 0 then
        if lines[lineID] then return end
        lineIndex = lineIndex % lineLimit + 1
        local previous = lineOrder[lineIndex]
        if previous then lines[previous] = nil end
        lineOrder[lineIndex], lines[lineID] = lineID, true
    end
    local amount = Amount(addon.HonorFromChat(Readable(message)))
    if amount then EarnedWitness("chat", { amount = amount }) end
    if not addon.RecordingPvPOrigin() then return end
    local batch = CurrentBatch()
    batch.messages = batch.messages + 1
    if not batch.currentWindow and not batch.battle then batch.unscopedReward = true end
    batch.chatHonor = batch.chatHonor + (amount or 0)
    if amount and amount > 0 and type(lineID) == "number" and lineID > 0 then batch.honorAt = GetTime() end
end

function handlers.COMBAT_TEXT_UPDATE(kind)
    if Readable(kind) ~= "HONOR_GAINED" then return end
    local value = SafeRead(C_CombatText and C_CombatText.GetCurrentEventInfo)
    local amount = Amount((type(value) == "string" and tonumber(value)) or value)
    if amount then EarnedWitness("text", { amount = amount }) end
end

local function QuestRewardHonor(questID)
    local rows = SafeRead(C_QuestLog and C_QuestLog.GetQuestRewardCurrencies, questID)
    if not Accessible(rows) then return nil, "unavailable" end
    if #rows == 0 then return 0, "empty" end
    local total = 0
    for _, row in ipairs(rows) do
        row = Readable(row)
        if not Accessible(row) then return nil, "unavailable" end
        local id = Readable(row.currencyID)
        if not Amount(id) then return nil, "unavailable" end
        if id == addon.characterHonorCurrencyID then
            local amount = Amount(Readable(row.totalRewardAmount))
            if not amount then return nil, "unavailable" end
            total = total + amount
        end
    end
    return total, "readable"
end

function handlers.QUEST_TURNED_IN(questID)
    questID = Readable(questID)
    if not Amount(questID) then return end
    local total, status = QuestRewardHonor(questID)
    if addon.ObserveHonorQuest then addon.ObserveHonorQuest(questID, status, total) end
    if total and total > 0 then EarnedWitness("quests", { amount = total }) end
end

function handlers.CURRENCY_DISPLAY_UPDATE(currencyID, quantity, change, gainSource, destroyReason)
    currencyID = Readable(currencyID)
    if not addon.IsHonorCurrency(currencyID) then return end
    if currencyID == addon.characterHonorCurrencyID and addon.ObserveHonorCurrencyUpdate then
        addon.ObserveHonorCurrencyUpdate(currencyID, quantity, change, gainSource, destroyReason)
    end
    if issecretvalue and (issecretvalue(quantity) or issecretvalue(gainSource) or issecretvalue(destroyReason)) then return end
    change = Readable(change)
    local balance = Balance(quantity)
    local amount = Amount(change)
    if currencyID == addon.characterHonorCurrencyID and currencyReady then
        ScheduleHonorBalance(balance)
        local before = lastBalance
        lastBalance = balance
        local questSource = gainSource == questGainSource and before and balance and balance - before == amount
        if amount and gainSource == questGainSource
            and (not destroyReason or (questSource and destroyReason == observedGrantDestroyReason))
            and (not before or not balance or balance - before == amount) then
            local info = balance and HonorCurrency()
            local cap = info and Amount(Readable(info.maxQuantity))
            EarnedWitness("currency", { amount = amount, capped = cap ~= nil and balance == cap,
                questSource = questSource })
        end
    end
    -- Preserve the existing local combat corroboration. A currency-only
    -- update never assigns an award to a combat window on its own.
    if not amount or destroyReason or gainSource == questGainSource or not addon.RecordingPvPOrigin() then return end
    local batch = CurrentBatch()
    batch.currencyUpdates = batch.currencyUpdates + 1
    batch.currencyHonor = amount
end

local frame = CreateFrame("Frame")
for event in pairs(handlers) do pcall(frame.RegisterEvent, frame, event) end
frame:SetScript("OnEvent", function(_, event, ...)
    if not addon.db then return end
    if event == "PLAYER_PVP_KILLS_CHANGED" and not addon.RecordingPvPOrigin() then return end
    handlers[event](...)
end)
