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
assert(addon.IsBattlegroundTrackingEnabled() and addon.RecordingPvPOrigin() == "battleground")
assert(addon.BattlegroundMapID() == 489)

-- Two local segments in one connected fight. A teammate's unrelated raid kill
-- near the start, with a visible victim, cannot start a battle or seed its roster.
Begin()
Fire("PARTY_KILL", remote, units.mouseover.id)
assert(not addon.db.skirmishes)
Aura("player", "target")
Aura("raid2", "target")
End()
Advance(1)
Aura("target", "raid2")
Begin()
Aura("player", "target")
Advance(4)
units.target.dead = true
Fire("PARTY_KILL", me, rival)
local first = assert(addon.db.skirmishes["bg:1"])
assert(#first.observation.segments == 2 and first.observation.segments[2].continuation == "observed-hostility")
assert(first.instanceMapID == 489 and not addon.db.rivals[remote] and not addon.db.rivals[units.mouseover.id])
hk = 1
Fire("PLAYER_PVP_KILLS_CHANGED", "player")
Fire("CHAT_MSG_COMBAT_HONOR_GAIN", "You have been awarded 7 honor points.")
Advance(0.8)
units.target.dead = false
Fire("UNIT_FLAGS", "target")
Advance(2.3)
units.target.dead = true
Fire("PARTY_KILL", me, rival)
Fire("PARTY_KILL", me, rival)
assert(#first.events == 3 and first.events[2].kind == "revive")
local hkEarned, honor = addon.Ledger.SkirmishRewards(first)
assert(hkEarned == 1 and honor == 7)

-- A fresh archived meter session explicitly links the healing-only ally.
Advance(0.9)
archive = { { sessionID = 11 } }
Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 2, 11)
End()
Advance(3.0)
assert(#first.allies == 3 and first.allies[3].id == healer)
assert(#first.enemies == 1 and not first.rosterComplete and first.origin == "battleground")
assert(first.observation.segments[2].meter.sessionID == 11)
local report = addon.BuildIssueReport(addon.db, NamesInRedDebugDB, "bg:1")
assert(report:find('"origin": "Battleground"', 1, true) and report:find("exact-combat-window", 1, true))
assert(not report:find(units.raid1.name, 1, true))

-- A separate fight against the same enemy can reuse the same instance, zone
-- and meter history. A fresh local window does not inherit those participants.
units.target.dead = false
Begin()
Aura("player", "target")
recap = { { sourceGUID = rival, sourceName = units.target.name, sourceFlags = 0x440, timestamp = now, overkill = 5 } }
units.player.dead = true
Fire("PLAYER_DEAD")
End()
local second = assert(addon.db.skirmishes["bg:2"])
assert(#second.allies == 1 and #second.events == 1 and second.events[1].targetID == me)
ghost = true
Fire("PLAYER_ALIVE")
Fire("AREA_SPIRIT_HEALER_IN_RANGE")
units.player.dead, ghost = false, false
Advance(0.1)
Fire("UNIT_FLAGS", "player")
assert(#second.events == 1)
Fire("PLAYER_UNGHOST")
assert(#second.events == 1 and second.resolution.reason == "battleground-spirit-respawn")
assert(second.personalOutcome.outcome == "loss" and second.personalOutcome.boundary == "battleground-spirit-respawn")
Begin()
Aura("player", "target")
units.target.dead = true
Fire("PARTY_KILL", me, rival)
End()
Advance(3)
local third = assert(addon.db.skirmishes["bg:3"])
assert(#third.events == 1 and addon.Ledger.SkirmishOutcome(third) == "win")
match = 5
Fire("PVP_MATCH_COMPLETE", 0, 1500) -- the local Alliance lost the overall match
assert(addon.Ledger.SkirmishOutcome(third) == "win")
assert(third.personalOutcome.outcome == "win" and third.personalOutcome.casualties.enemy == 1)
assert(not addon.Ledger.SkirmishOutcome(second))
Fire("PARTY_KILL", me, rival)
assert(not addon.db.skirmishes["bg:4"])
match = 3
Fire("PVP_MATCH_ACTIVE")

-- Turning BG tracking off leaves the old ledger and recognition intact.
Begin()
units.target.dead = false
Aura("player", "target")
addon.SetBattlegroundTrackingEnabled(false)
local diagnosticCount = #NamesInRedDebugDB.rows
Fire("PARTY_KILL", me, rival)
Fire("PLAYER_DEAD")
hk = 2
Fire("PLAYER_PVP_KILLS_CHANGED", "player")
Fire("CHAT_MSG_COMBAT_HONOR_GAIN", "You have been awarded 12 honor points.")
End()
Advance(3)
assert(#NamesInRedDebugDB.rows == diagnosticCount and not addon.db.skirmishes["bg:4"])
assert(addon.FindVisibleRival(rival, "target") == addon.db.rivals[rival])
local kills, deaths = addon.Ledger.PersonalCombatScore(addon.db, rival)
assert(kills == 3 and deaths == 1)
assert(addon.Ledger.Open(addon.db) == addon.db and addon.db.skirmishes["bg:1"] == first)
assert(not addon.IsBattlegroundTrackingEnabled())

for _, context in ipairs({ "arena", "party", "raid", "scenario" }) do
    instanceType = context
    Fire("PLAYER_LEAVING_WORLD")
    Fire("PLAYER_ENTERING_WORLD")
    Begin()
    Aura("player", "target")
    Fire("PARTY_KILL", me, rival)
    Fire("PLAYER_DEAD")
    End()
    Advance(3)
    assert(addon.db.encounterSequence == 3 and not addon.RecordingPvPOrigin())
end
instanceType = "none"
Fire("PLAYER_ENTERING_WORLD")
assert(addon.RecordingPvPOrigin() == "world")
Begin()
Aura("player", "target")
units.target.dead = true
Fire("PARTY_KILL", me, rival)
assert(addon.db.skirmishes["world:4"].origin == "world")
assert(addon.db.skirmishes["bg:1"] == first and addon.FindVisibleRival(rival, "target") == addon.db.rivals[rival])

-- A dedicated Current window directly identifies a player damaging the local
-- character. The unit token and enemy GUID are unavailable throughout.
End()
Advance(4)
instanceType, archive = "pvp", {}
addon.ResetData()
addon.SetBattlegroundTrackingEnabled(true)
Fire("PLAYER_ENTERING_WORLD")
Enum.DamageMeterType.DamageTaken = 7
C_DamageMeter.GetCombatSessionFromType = function()
    return { durationSeconds = 8, totalAmount = 184,
        combatSources = { { sourceGUID = me, isLocalPlayer = true, totalAmount = 184 } } }
end
C_DamageMeter.GetCombatSessionSourceFromType = function(_, _, guid)
    assert(guid == me)
    return { combatSpells = { { combatSpellDetails = { unitName = "Hidden Attacker", unitClassFilename = "SHAMAN",
        amount = 184, isPet = false, isMob = false } } } }
end
Begin()
Advance(4)
Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 7, 0)
Advance(4)
End()
Advance(4)
local restrictedBattle = assert(addon.db.skirmishes["bg:1"])
assert(restrictedBattle.instanceMapID == 489 and #restrictedBattle.enemies == 1
    and restrictedBattle.enemies[1].name == "Hidden Attacker" and not restrictedBattle.enemies[1].rivalID)
assert(addon.Ledger.JournalOutcome(restrictedBattle) == "unknown" and #restrictedBattle.events == 0)
local restrictedHK, restrictedHonor = addon.Ledger.SkirmishRewards(restrictedBattle)
assert(restrictedHK == 0 and restrictedHonor == 0 and not next(addon.db.rivals))
local diagnostics = NamesInRedDebugDB
local recovered = addon.Ledger.Open({ version = 1, rivals = {} }, diagnostics)
assert(recovered.skirmishes["bg:1"] and recovered.encounterSequence == 1)
assert(addon.Ledger.Open(recovered, diagnostics).encounterSequence == 1)
assert(not addon.Ledger.Open({ version = 1, rivals = {}, trackBattlegroundSkirmishes = false }, diagnostics).skirmishes)
local endRow
for _, row in ipairs(diagnostics.rows) do if row.kind == "COMBAT_END" then endRow = row end end
assert(endRow and endRow.meterEvidence.DamageTaken == "eligible")
local target = endRow.meter.DamageTaken.sources[1].spells[1].target
target.status.unitName, target.unitName = "secret", nil
assert(not addon.Ledger.Open({ version = 1, rivals = {} }, diagnostics).skirmishes)
target.status.unitName, target.unitName = "readable", "Local Hunter"
assert(not addon.Ledger.Open({ version = 1, rivals = {} }, diagnostics).skirmishes)
target.unitName = "Hidden Attacker"
endRow.meterEvidence.DamageTaken = "current-overlaps-previous-window"
assert(not addon.Ledger.Open({ version = 1, rivals = {} }, diagnostics).skirmishes)

-- A rolling Current slot outlasts this local window. Only the new per-target
-- amounts qualify, including the local pet beyond the ordinary sample cap.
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
local finishedDamage = false
local function Target(name, class, amount)
    return { unitName = name, unitClassFilename = class, amount = amount, isMob = false, isPet = false }
end
local function CurrentDamage(_, kind)
    local sources = {}
    if kind == 2 then return { durationSeconds = 0, totalAmount = 0, combatSources = {} } end
    for index = 1, 13 do sources[index] = { sourceGUID = restricted } end
    sources[14] = { sourceGUID = me, isLocalPlayer = true, totalAmount = 100 }
    if kind == 0 then sources[15] = { sourceGUID = pet, totalAmount = finishedDamage and 75 or 30 } end
    return { durationSeconds = finishedDamage and 48 or 37, totalAmount = 175, combatSources = sources }
end
C_DamageMeter.GetCombatSessionFromType = CurrentDamage
C_DamageMeter.GetCombatSessionSourceFromType = function(_, _, guid)
    if guid == me then
        return { combatSpells = { { spellID = 5, combatSpellDetails = Target("Previous Target", "MAGE", 100) } } }
    elseif guid == pet then
        local targets = { Target("Previous Target", "MAGE", 30) }
        if finishedDamage then targets[2] = Target("New Attacker", "SHAMAN", 45) end
        return { combatSpells = { { spellID = 6, combatSpellDetails = targets } } }
    end
end
Fire("PLAYER_ENTERING_WORLD")
Fire("PVP_MATCH_ACTIVE")
Fire("UPDATE_BATTLEFIELD_SCORE")
Begin()
Advance(4)
Fire("PARTY_KILL", me, victim)
Fire("PARTY_KILL", me, victim)
Fire("PARTY_KILL", me, restricted)
finishedDamage = true
Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 0, 0)
Advance(4)
End()
Advance(4)
local deltaBattle = assert(addon.db.skirmishes["bg:1"])
assert(#deltaBattle.enemies == 1 and deltaBattle.enemies[1].name == "New Attacker" and not deltaBattle.enemies[1].rivalID)
match, archive = 5, { { sessionID = 99 } }
Fire("PVP_MATCH_COMPLETE", 1, 300)
Advance(3)
assert(deltaBattle.enemies[1].rivalID == "Player-delta" and #deltaBattle.enemies == 2)
assert(#deltaBattle.events == 1 and deltaBattle.events[1].targetID == victim)
assert(not addon.db.rivals["Player-old"] and not addon.db.rivals["Player-no-proof"])
assert(addon.Ledger.JournalOutcome(deltaBattle) == "unknown")
local stages, finalScore, archiveCapture, meterEnd = {}
for _, row in ipairs(NamesInRedDebugDB.rows) do
    if row.kind == "BG_SCORE_ROSTER" then
        stages[row.phase] = row.roster[2].status.guid
        finalScore = row.matchTotals or finalScore
    elseif row.kind == "PVP_MATCH_COMPLETE" then
        archiveCapture = row
    elseif row.kind == "COMBAT_END" then
        meterEnd = row
    end
end
assert(stages.enter == "secret" and stages.active == "secret" and stages.during == "secret")
assert(stages.complete == "readable" and stages["complete-delayed"] == "readable")
assert(finalScore.honorableKills == 36 and finalScore.killingBlows == 6 and finalScore.deaths == 0)
local matchKey, durableMatch = next(addon.db.battlegroundMatchTotals)
assert(not next(addon.db.battlegroundMatchTotals, matchKey) and durableMatch.killingBlows == 6)
assert(archiveCapture.archiveCount == 1 and archiveCapture.archives[1].id == 99)
assert(meterEnd.meter.DamageDone.sources[13].sourceIndex == 14 and meterEnd.meter.DamageDone.sources[14].sourceIndex == 15)
assert(addon.Ledger.Open(addon.db, NamesInRedDebugDB).encounterSequence == 1 and #deltaBattle.events == 1)
meterEnd.status.meter = "interrupted"
local killOnly = addon.Ledger.Open({ version = 1, rivals = {} }, NamesInRedDebugDB)
local confirmed = assert(killOnly.skirmishes["bg:1"])
assert(#confirmed.enemies == 1 and confirmed.enemies[1].rivalID == victim and #confirmed.events == 1)
assert(addon.Ledger.JournalOutcome(confirmed) == "unknown")
for _, row in ipairs(NamesInRedDebugDB.rows) do
    if row.kind == "PARTY_KILL" then row.status.victim, row.victim = "secret", nil end
end
assert(not addon.Ledger.Open({ version = 1, rivals = {} }, NamesInRedDebugDB).skirmishes)
meterEnd.status.meter = "sampled"
meterEnd.meterReset = true
assert(not addon.Ledger.Open({ version = 1, rivals = {} }, NamesInRedDebugDB).skirmishes)
addon.ResetData()
assert(not addon.db.battlegroundMatchTotals)

-- A deliberately armed capture survives eviction from the standard buffer.
instanceType, match, archive = "none", 3, {}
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

print("Battleground settings, linked support, continuations, respawn, repeated kills, outcomes, and legacy records passed")
