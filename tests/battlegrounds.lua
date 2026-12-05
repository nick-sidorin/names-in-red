local addon, frames, timers = {}, {}, {}
local now, instanceType, inCombat, ghost, hk = 1000, "pvp", false, false, 0
local match, recap, archive = 3, nil, {}
local me, rival, healer, remote = "Player-self", "Player-rival", "Player-healer", "Player-remote"
local units = {
    player = { id = me, name = "Local Hunter", faction = "Alliance", class = "HUNTER" },
    target = { id = rival, name = "Enemy Shaman", faction = "Horde", class = "SHAMAN" },
    raid1 = { id = healer, name = "Local Healer", faction = "Alliance", class = "PRIEST" },
    raid2 = { id = remote, name = "Remote Ally", faction = "Alliance", class = "PALADIN" },
    mouseover = { id = "Player-other", name = "Other Enemy", faction = "Horde", class = "MAGE" },
}
function GetLocale() return "enUS" end
function GetBuildInfo() return "1.60.1", "70959", "", 16001 end
function IsInInstance() return instanceType ~= "none", instanceType end
function GetInstanceInfo() return "Warsong Gulch", instanceType, 0, nil, 10, nil, false, 489 end
function GetRealZoneText() return "Warsong Gulch" end
function GetTime() return now end
function GetServerTime() return math.floor(now) end
function InCombatLockdown() return inCombat end
function UnitAffectingCombat(unit) return units[unit] and inCombat end
function UnitIsDeadOrGhost(unit) return units[unit] and (units[unit].dead == true or (unit == "player" and ghost)) end
function UnitIsFeignDeath() return false end
function UnitIsGhost(unit) return unit == "player" and ghost end
function UnitIsVisible(unit) return units[unit] ~= nil end
function UnitIsPlayer(unit) return units[unit] ~= nil end
function UnitIsPVP(unit) return units[unit] ~= nil end
function UnitGUID(unit) return units[unit] and units[unit].id end
function UnitName(unit) return units[unit] and units[unit].name end
function UnitClass(unit) return nil, units[unit] and units[unit].class end
function UnitFactionGroup(unit) return units[unit] and units[unit].faction end
function UnitCanAttack(_, unit) return UnitFactionGroup(unit) == "Horde" end
function GetPVPSessionStats() return hk end
function IsInRaid() return true end
function GetNumGroupMembers() return 2 end

C_PvP = { GetActiveMatchState = function() return match end }
C_DeathRecap = { GetRecapEvents = function() return recap end }
bit = { band = function() return 0x440 end }
Enum = { PvPMatchState = { Complete = 5 }, DamageMeterType = { HealingDone = 2 },
    DamageMeterSessionType = { Current = 0 } }
C_DamageMeter = {
    GetAvailableCombatSessions = function() return archive end,
    GetCombatSessionFromID = function()
        return { durationSeconds = 8, combatSources = { { sourceGUID = healer } } }
    end,
    GetCombatSessionSourceFromID = function()
        return { combatSpells = { { combatSpellDetails = { unitName = "Local Hunter", unitClassFilename = "HUNTER",
            amount = 25, isPet = false, isMob = false } } } }
    end,
}
SlashCmdList = {}

function CreateFrame()
    local frame = { events = {} }
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:SetScript(_, fn) self.handler = fn end
    frames[#frames + 1] = frame
    return frame
end

local function Fire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events[event] then frame.handler(frame, event, ...) end
    end
end
C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = now + delay, run = fn } end }
local function Advance(delta)
    local stop = now + delta
    while #timers > 0 do
        table.sort(timers, function(a, b) return a.at < b.at end)
        if timers[1].at > stop then break end
        local nextTimer = table.remove(timers, 1)
        now = nextTimer.at
        nextTimer.run()
    end
    now = stop
end
local function Begin()
    inCombat = true
    Fire("PLAYER_REGEN_DISABLED")
end
local function End()
    inCombat = false
    Fire("PLAYER_REGEN_ENABLED")
end
local function Aura(source, target)
    Fire("UNIT_AURA", target, { addedAuras = { { sourceUnit = source, isHarmful = true, spellId = 55 } } })
end

for _, file in ipairs({ "Locale", "Ledger", "SkirmishOutcomes", "SkirmishDeathEvidence", "PersonalSkirmishOutcomes", "Encounter", "Core", "SkirmishEvidence", "MeterSourceTotals",
    "CombatDiagnostics", "WorldSkirmishes", "Honor", "Kills", "Deaths", "IssueReport", "BattlegroundResearch", "Debug" }) do
    assert(loadfile("NamesInRed/" .. file .. ".lua"))("NamesInRed", addon)
end
addon.db = addon.Ledger.Open()
Fire("ADDON_LOADED", "NamesInRed")
Fire("PLAYER_ENTERING_WORLD")
assert(addon.IsBattlegroundTrackingEnabled() and addon.IsBattlegroundMatchActive())
assert(not addon.RecordingPvPOrigin() and addon.BattlegroundMapID() == 489)
Begin()
Aura("player", "target")
Fire("PARTY_KILL", me, rival)
Fire("PLAYER_DEAD")
End()
Advance(5)
assert(not addon.db.skirmishes and not next(addon.db.rivals))

local legacyCard = {
    origin = "battleground", mapID = 489, recordedAt = now,
    allies = { { id = me, name = "Local Hunter", isPlayer = true } },
    enemies = { { rivalID = rival, name = "Enemy Shaman" } },
    events = {}, personalOutcome = { lifecycle = "finalized", outcome = "unknown" },
}
local oldMatch = { killingBlows = 6, honorableKills = 36, deaths = 0 }
addon.db.skirmishes, addon.db.battlegroundMatchTotals = { ["bg:1"] = legacyCard }, { oldMatch }
addon.db = addon.Ledger.Open(addon.db, NamesInRedDebugDB)
assert(addon.db.skirmishes["bg:1"] == legacyCard and legacyCard.personalOutcome.outcome == "unknown")
assert(addon.db.battlegroundMatchTotals[1] == oldMatch)
addon.ResetData()

local restricted, victim, pet = {}, "Player-hidden-victim", "Pet-local"
function issecretvalue(value) return value == restricted end
units.pet = { id = pet, name = "Local Pet", faction = "Alliance", class = "WARRIOR" }
local matchRows = {
    { guid = me, name = "Local Hunter", faction = 1, classToken = "HUNTER", honorableKills = 36, killingBlows = 6, deaths = 0 },
    { guid = "Player-delta", name = "New Attacker", faction = 0, classToken = "SHAMAN" },
    { guid = victim, name = "Verified Victim", faction = 0, classToken = "MAGE" },
    { guid = "Player-old", name = "Previous Target", faction = 0, classToken = "MAGE" },
    { guid = "Player-no-proof", name = "Unrelated Player", faction = 0, classToken = "ROGUE" },
}
function GetNumBattlefieldScores() return #matchRows end
C_PvP.GetScoreInfo = function(index)
    local copy = {}
    for k, v in pairs(matchRows[index]) do copy[k] = v end
    if match ~= 5 and index ~= 1 then copy.guid = restricted end
    return copy
end
Enum.DamageMeterType.DamageDone = 0
local function Target(name, class, amount)
    return { unitName = name, unitClassFilename = class, amount = amount, isMob = false, isPet = false }
end
local function CurrentDamage(_, kind)
    local sources = {}
    if kind == 2 then return { durationSeconds = 0, totalAmount = 0, combatSources = {} } end
    for index = 1, 13 do sources[index] = { sourceGUID = restricted } end
    sources[14] = { sourceGUID = me, isLocalPlayer = true, totalAmount = 100 }
    if kind == 0 then sources[15] = { sourceGUID = pet, totalAmount = 30 } end
    return { durationSeconds = 37, totalAmount = 175, combatSources = sources }
end
C_DamageMeter.GetCombatSessionFromType = CurrentDamage
C_DamageMeter.GetCombatSessionSourceFromType = function(_, _, guid)
    if guid == me then
        return { combatSpells = { { spellID = 5, combatSpellDetails = Target("Previous Target", "MAGE", 100) } } }
    elseif guid == pet then
        local targets = { Target("Previous Target", "MAGE", 30) }
        return { combatSpells = { { spellID = 6, combatSpellDetails = targets } } }
    end
end
-- A deliberately armed capture survives eviction from the standard buffer.
instanceType, match, archive = "none", 3, {}
local demo
function addon.SetBattlegroundDemo(enabled) demo = enabled end
SlashCmdList.NAMESINREDDEBUG("bgdemo")
assert(demo == true)
SlashCmdList.NAMESINREDDEBUG("bgdemo off")
assert(demo == false)
SlashCmdList.NAMESINREDDEBUG("bgresearch on")
assert(addon.BattlegroundResearchStatus() == "armed")
Fire("PLAYER_ENTERING_WORLD")
assert(not NamesInRedBattlegroundDebugDB.active)
instanceType = "pvp"
matchRows[1].stats = { { pvpStatID = 42, pvpStatValue = restricted } }
C_PvP.GetMatchPVPStatColumns = function() return { { pvpStatID = 42, name = "Flag Captures" } } end
Fire("PLAYER_ENTERING_WORLD")
local trace = assert(NamesInRedBattlegroundDebugDB.active)
local entry = assert(trace.rows[1])
assert(not entry.combatLogRegistration)
for _, frame in ipairs(frames) do assert(not frame.events.COMBAT_LOG_EVENT_UNFILTERED) end
assert(entry.phase == "entry" and entry.scoreSnapshot.roster[2].status.guid == "secret")
assert(entry.scoreSnapshot.roster[1].stats[1].status.pvpStatValue == "secret")
assert(entry.scoreSnapshot.columns[1].pvpStatID == 42)
assert(entry.current.DamageDone.sources[14].sourceGUID == me and entry.current.DamageDone.sources[15].sourceGUID == pet)
Fire("PVP_MATCH_ACTIVE")
Fire("UPDATE_BATTLEFIELD_SCORE")
assert(trace.rows[#trace.rows].scoreSnapshotRef == 1)
Fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", restricted, 1)
local feedback = trace.rows[#trace.rows]
assert(feedback.kind == "BG_RESEARCH_UNIT_COMBAT" and feedback.status.amount == "secret" and feedback.amount == nil)
Fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", restricted, 1)
assert(trace.rows[#trace.rows] == feedback)
for _ = 1, 1001 do addon.ObserveHonorCurrencyUpdate(1792, 666, 0, nil, nil) end
assert(#NamesInRedDebugDB.rows == 1000 and trace.rows[1] == entry and #trace.rows > 1000)
Fire("PLAYER_LEAVING_WORLD")
assert(not addon.BattlegroundResearchCurrent() and NamesInRedBattlegroundDebugDB.active == trace)
assert(loadfile("NamesInRed/BattlegroundResearch.lua"))("NamesInRed", addon)
Fire("PLAYER_ENTERING_WORLD", false, true)
assert(addon.BattlegroundResearchCurrent() == trace)
match, archive = 5, { { sessionID = 99 } }
matchRows[1].stats[1].pvpStatValue = 2
Fire("PVP_MATCH_COMPLETE", 1, 300)
Advance(8)
assert(trace.complete and trace.rows[1] == entry)
local completed
for _, row in ipairs(trace.rows) do if row.phase == "complete+5" then completed = row end end
assert(completed and completed.archives[1].id == 99 and completed.sessions[1].sessionID == 99)
local finalSnapshot = completed.scoreSnapshot or trace.rows[completed.scoreSnapshotRef].scoreSnapshot
assert(finalSnapshot.roster[2].guid == "Player-delta" and finalSnapshot.roster[1].stats[1].pvpStatValue == 2)
Fire("PLAYER_LEAVING_WORLD")
instanceType = "none"
Fire("PLAYER_ENTERING_WORLD")
assert(NamesInRedBattlegroundDebugDB.last == trace and addon.BattlegroundResearchStatus() == "saved")
assert(not addon.db.skirmishes and not next(addon.db.rivals))

print("Battleground capture, historical records, and full-match diagnostics passed")
