local addon, frames, timers = {}, {}, {}
local time, map, completed = 100000, 489, false
local secret, restricted = {}, {}
function issecretvalue(value) return value == secret end
function canaccesstable(value) return value ~= restricted end
function CreateFrame()
    local frame = {}
    function frame:RegisterEvent() end
    function frame:SetScript(_, handler) self.dispatch = handler end
    frames[#frames + 1] = frame
    return frame
end
function GetServerTime() return time end
function GetLocale() return "zhCN" end
function GetInstanceInfo() return "Warsong Gulch", map and "pvp" or "none", nil, nil, nil, nil, nil, map end
function GetBattlefieldArenaFaction() return 1 end
function UnitGUID() return "Player-self" end
function UnitFullName() return "Local", "Realm" end
local scores = {}
function GetNumBattlefieldScores() return #scores end
local nativeSortCalls = 0
function SortBattlefieldScoreData() nativeSortCalls = nativeSortCalls + 1 end
function SetBattlefieldScoreFaction() error("archive must not change native scoreboard filters") end
C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
local function Flush()
    local pending = timers
    timers = {}
    for _, callback in ipairs(pending) do callback() end
end
C_PvP = {
    IsMatchComplete = function() return completed end,
    GetActiveMatchWinner = function() return 1 end,
    GetActiveMatchDuration = function() return 600 end,
    GetScoreInfo = function(index) return scores[index] end,
    GetTeamInfo = function() return { size = 40 } end,
    GetMatchPVPStatColumns = function()
        return { { pvpStatID = 57, name = "Flag Returns", orderIndex = 2 },
            { pvpStatID = 56, name = "Flag Captures", orderIndex = 1 } }
    end,
}
assert(loadfile("NamesInRed/Encounter.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/Ledger.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/BattlegroundAppearance.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/Locale.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/BattlegroundSummary.lua"))("NamesInRed", addon)
local summaryFrame = frames[#frames]
local side = "Alliance"
function UnitFactionGroup() return side end
function GetNumBattlegroundTypes() return 3 end
C_PvP.GetBattlegroundInfo = function(index)
    return ({
        { mapID = 489, battlegroundID = 2, name = "Native Warsong" },
        { mapID = 529, battlegroundID = 3, name = "Random", isRandom = true },
        { mapID = 2997, battlegroundID = 1, name = "Wrong battleground list ID" },
    })[index]
end
C_Reputation = { GetFactionDataByID = function(id)
    if id == 729 then return restricted end
    return { factionID = id, name = "Faction " .. id, reaction = id == 889 and 8 or 2,
        currentStanding = -5500, currentReactionThreshold = -6000,
        nextReactionThreshold = id == 510 and secret or -3000 }
end }
local function Reload()
    assert(loadfile("NamesInRed/BattlegroundArchive.lua"))("NamesInRed", addon)
    local frame = frames[#frames]
    return function(event, ...) frame.dispatch(frame, event, ...) end
end
local Fire = Reload()
addon.db = { rivals = {}, recordedHonor = 666, trackBattlegroundSkirmishes = false, skirmishes = { saved = {} } }
local db = addon.db
summaryFrame.dispatch(summaryFrame, "PLAYER_ENTERING_WORLD")
local empty = addon.BattlegroundSummaryRows(db)
assert(#empty == 4 and empty[1].map == 489 and empty[2].map == 529
    and empty[3].map == 2997 and empty[4].map == 30 and not empty[1].totals)
assert(addon.BattlegroundSummaryName(empty[1]) == "Native Warsong")
assert(addon.BattlegroundSummaryName(empty[2]) == addon.L.battlegroundArathi)
assert(addon.BattlegroundSummaryName(empty[3]) == addon.L.battlegroundDarkspear)
local previousGetBattlegroundInfo = C_PvP.GetBattlegroundInfo
C_PvP.GetBattlegroundInfo = function(index)
    if index == 3 then return { mapID = 2997, battlegroundID = 1157, name = "Native Darkspear" } end
    return previousGetBattlegroundInfo(index)
end
summaryFrame.dispatch(summaryFrame, "PLAYER_ENTERING_WORLD")
assert(addon.BattlegroundSummaryName(empty[3]) == "Native Darkspear")
assert(empty[3].tab == addon.L.battlegroundDarkspearTab)
assert(empty[1].reputation.factionID == 890 and empty[2].reputation.factionID == 509
    and empty[3].reputation.factionID == 2799 and empty[4].reputation.factionID == 730)
assert(empty[1].reputation.current == -5500 and empty[1].reputation.minimum == -6000)
side = "Horde"
summaryFrame.dispatch(summaryFrame, "UPDATE_FACTION")
local horde = addon.BattlegroundSummaryRows(db)
assert(horde[4].reputation.factionID == 729 and not horde[4].reputation.standing)
assert(horde[1].reputation.factionID == 889 and horde[1].reputation.standing == 8)
assert(horde[2].reputation.factionID == 510 and not horde[2].reputation.maximum)
assert(horde[3].reputation.factionID == 2798)
Fire("PLAYER_ENTERING_WORLD", true, false)
Fire("PVP_MATCH_ACTIVE")
scores = {
    { name = "Local-Realm", faction = 1, guid = secret, killingBlows = secret, deaths = 0, raceName = "地精", gender = 3,
        stats = { { pvpStatID = 56, pvpStatValue = secret } } },
    restricted,
    { name = secret, faction = 0, guid = secret, damageDone = 100 },
}
assert(not db.battlegroundArchive)
Fire("PLAYER_LEAVING_WORLD")
local emptyTotals = addon.BattlegroundTotals(db)
assert(emptyTotals.played == 0 and emptyTotals.wins == 0 and emptyTotals.losses == 0)
Fire("PLAYER_ENTERING_WORLD")
Fire("PVP_MATCH_ACTIVE")
completed = true
Fire("PVP_MATCH_COMPLETE", 1, 600)
local match = addon.SortedBattlegroundMatches(db.battlegroundArchive)[1]
local cache = addon.BattlegroundSummary(db)
local warsong = cache.maps[489]
assert(warsong.battles == 1 and warsong.wins == 1 and warsong.losses == 0)
assert(warsong.honorKillsKnown == 0 and warsong.honorPointsKnown == 0)
assert(match.name == "Warsong Gulch" and match.duration == 600 and match.expectedCount == 80)
assert(addon.BattlegroundMatchOutcome(match) == "win")
assert(#match.players == 1 and match.players[1].isSelf and match.players[1].deaths == 0)
assert(match.players[1].killingBlows == nil and match.players[1].objectives[56] == nil)
assert(match.players[1].raceFile == "goblin" and match.players[1].raceName == "地精")
assert(match.objectives[56].name == "Flag Captures" and match.objectives[57].orderIndex == 2)

scores = {
    { name = "Enemy-Realm", faction = 0, guid = "Player-enemy", killingBlows = 12, healingDone = 0, raceName = secret,
        stats = { { pvpStatID = 57, pvpStatValue = 2 } } },
    { name = "Local-Realm", faction = 1, guid = "Player-self", killingBlows = 7, deaths = secret, damageDone = 900,
        honorableKills = 14, honorGained = 0,
        stats = { { pvpStatID = 56, pvpStatValue = 0 } } },
}
for index = 3, 80 do
    scores[index] = { name = ("Player%02d-Realm"):format(index), faction = index < 43 and 1 or 0 }
end
Flush()
assert(addon.BattlegroundSummary(db) == cache and cache.maps[489] == warsong and warsong.battles == 1)
assert(warsong.honorKills == 14 and warsong.honorPoints == 0 and warsong.honorPointsKnown == 1)
assert(#match.players == 80 and match.players[1].guid == "Player-self")
assert(match.players[1].raceFile == "goblin" and match.players[2].raceName == nil)
assert(match.players[1].deaths == 0 and match.players[1].objectives[56] == 0)
local sorted = addon.SortedBattlegroundPlayers(match, "killingBlows", false)
assert(sorted[1].name == "Enemy-Realm" and sorted[2].isSelf and sorted[3].killingBlows == nil)
sorted = addon.SortedBattlegroundPlayers(match, "killingBlows", true)
assert(sorted[1].isSelf and sorted[2].name == "Enemy-Realm" and sorted[80].killingBlows == nil)
assert(addon.SortedBattlegroundPlayers(match, 57, false)[1].name == "Enemy-Realm")
assert(addon.SortedBattlegroundPlayers(match, "name", true)[1].name == "Enemy-Realm")
assert(match.players[1].isSelf and nativeSortCalls == 0)

-- A reload on the scoreboard enriches the same record; a later match of the
-- same map creates a new record. Arena or out-of-instance events add nothing.
Fire("PLAYER_LEAVING_WORLD")
time = time + 20
Fire = Reload()
Fire("PLAYER_ENTERING_WORLD", false, true)
Flush()
assert(#addon.SortedBattlegroundMatches(db.battlegroundArchive) == 1 and #match.players == 80)
Fire("PLAYER_LEAVING_WORLD")
map = nil
Fire("PLAYER_ENTERING_WORLD")
Fire("PVP_MATCH_COMPLETE", 1, 600)
assert(#addon.SortedBattlegroundMatches(db.battlegroundArchive) == 1)
time, map = time + 3600, 489
Fire("PVP_MATCH_ACTIVE")
Fire("PVP_MATCH_COMPLETE", 0, 600)
Fire("PVP_MATCH_COMPLETE", 0, 600)
Flush()
local ordered = addon.SortedBattlegroundMatches(db.battlegroundArchive)
assert(#ordered == 2 and ordered[2] == match and addon.BattlegroundMatchOutcome(ordered[1]) == "loss")
assert(warsong.battles == 2 and warsong.wins == 1 and warsong.losses == 1 and warsong.honorKills == 28)
local totals = addon.BattlegroundTotals(db)
assert(totals.played == 2 and totals.wins == 1 and totals.losses == 1)
assert(db.recordedHonor == 666 and db.skirmishes.saved and not next(db.rivals))

-- The same completion exists in the rolling buffer and in the full research
-- capture. A reference supplies its objective definitions and final roster.
local finish = { time = 10, zone = "Warsong Gulch", instanceType = "pvp", instanceMapID = 489,
    kind = "PVP_MATCH_COMPLETE", winner = 1, matchDuration = 1778,
    player = { guid = "Player-self", name = "Local", faction = "Alliance" }, score = { deaths = 9 } }
local snapshot = { count = 2,
    columns = { { pvpStatID = 57, name = "Returns" }, { pvpStatID = 56, name = "Captures" } },
    roster = {
        { name = "Local-Realm", guid = "Player-self", faction = 1, killingBlows = 21, honorGained = 317,
            stats = { { pvpStatID = 56, pvpStatValue = 0 } } },
        { name = "Other-Realm", guid = "Player-other", faction = 0, stats = { { pvpStatID = 57, pvpStatValue = 3 } } },
    },
}
local research = { last = { map = 489, rows = { finish,
    { time = 10, phase = "complete", kind = "BG_RESEARCH_SNAPSHOT", instanceMapID = 489, scoreSnapshot = snapshot },
    { time = 15, phase = "complete+5", kind = "BG_RESEARCH_SNAPSHOT", instanceMapID = 489, scoreSnapshotRef = 2 },
} } }
local prior = { rivals = {}, battlegroundMatchTotals = {
    duplicate = { time = 10, instanceMapID = 489, honorableKills = 84 },
    partial = { time = 20, instanceMapID = 529, zone = "Arathi Basin", deaths = 0 },
} }
local rolling = { rows = { finish,
    { time = 11, kind = "BG_SCORE_ROSTER", phase = "complete-delayed", instanceMapID = 489, scoreCount = 2,
        roster = { { faction = 0, guid = "Player-other", raceName = "Orc" } } },
    { time = 30, kind = "BG_SCORE_ROSTER", phase = "complete", instanceMapID = 489, scoreCount = 1,
        roster = { { faction = 0, guid = "Player-wrong-match" } } },
} }
addon.ImportBattlegroundArchive(prior, rolling, research)
addon.ImportBattlegroundArchive(prior, rolling, research)
local imported = addon.SortedBattlegroundMatches(prior.battlegroundArchive)
assert(#imported == 2 and imported[2].hasScoreboard and #imported[2].players == 2)
assert(imported[2].players[2].raceName == "Orc")
local localRow = imported[2].players[1]
assert(localRow.name == "Local-Realm" and localRow.deaths == 9 and localRow.honorableKills == 84
    and localRow.killingBlows == 21 and localRow.honorGained == 317 and localRow.objectives[56] == 0)
assert(imported[1].players[1].deaths == 0 and not imported[1].hasScoreboard
    and addon.BattlegroundMatchOutcome(imported[1]) == "unknown")
local maps = addon.BattlegroundSummaryRows(prior)
assert(#maps == 4 and maps[4].map == 30 and not maps[4].totals)
assert(maps[2].map == 529 and maps[2].totals.outcomes == 0 and maps[2].totals.honorKillsKnown == 0)
local wsg = maps[1].totals
assert(maps[1].map == 489 and wsg.battles == 1 and wsg.honorKills == 84 and wsg.honorPoints == 317)
assert(#addon.SortedBattlegroundMatches(prior.battlegroundArchive, 489) == 1)
local restored = addon.BattlegroundSummary(prior)
prior.battlegroundArchive["489:10"].players[1].honorGained = 0
assert(addon.BattlegroundSummary(prior) == restored and restored.maps[489].honorPoints == 317)
addon.Ledger.RecalculateOverview(prior)
assert(prior.battlegroundSummary ~= restored and prior.battlegroundSummary.maps[489].honorPoints == 0)
assert(prior.battlegroundSummary.maps[489].honorPointsKnown == 1
    and prior.battlegroundSummary.reputation[489].factionID == 889)
prior.battlegroundArchive["489:10"].players[1].honorGained = 22
addon.UpdateBattlegroundSummary(prior, "489:10", prior.battlegroundArchive["489:10"])
prior.battlegroundArchive["489:10"].players[1].honorGained = 19
addon.UpdateBattlegroundSummary(prior, "489:10", prior.battlegroundArchive["489:10"])
assert(prior.battlegroundSummary.maps[489].honorPoints == 19 and prior.battlegroundSummary.maps[489].honorPointsKnown == 1)
local unknown = { map = 489, finishedAt = 30, winner = 2,
    players = { { isSelf = true, honorableKills = 22 }, { isSelf = true, honorableKills = 7 } } }
prior.battlegroundArchive["489:30"] = unknown
addon.UpdateBattlegroundSummary(prior, "489:30", unknown)
addon.UpdateBattlegroundSummary(prior, "489:30", unknown)
local unresolved = { map = 489, finishedAt = 40, winner = 0 }
prior.battlegroundArchive["489:40"] = unresolved
addon.UpdateBattlegroundSummary(prior, "489:40", unresolved)
maps = addon.BattlegroundSummaryRows(prior)
wsg = maps[1].totals
assert(maps[4].map == 30 and maps[1].map == 489 and wsg.battles == 3 and wsg.outcomes == 2)
assert(wsg.wins == 1 and wsg.losses == 0 and wsg.honorKillsKnown == 1)
prior.battlegroundSummary.version = 0
assert(addon.BattlegroundSummary(prior).maps[489].battles == 3)
addon.Ledger.Clear(db)
Fire("PLAYER_ENTERING_WORLD", false, true)
assert(not db.battlegroundArchive and not db.battlegroundLastComplete and not db.battlegroundSummary)
print("Battleground archive capture, reload, isolation, partial imports and sorting passed")
