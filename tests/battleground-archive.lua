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
local function Reload()
    assert(loadfile("NamesInRed/BattlegroundArchive.lua"))("NamesInRed", addon)
    local frame = frames[#frames]
    return function(event, ...) frame.dispatch(frame, event, ...) end
end
local Fire = Reload()
addon.db = { rivals = {}, recordedHonor = 666, trackBattlegroundSkirmishes = false, skirmishes = { saved = {} } }
local db = addon.db
Fire("PLAYER_ENTERING_WORLD", true, false)
Fire("PVP_MATCH_ACTIVE")
scores = {
    { name = "Local-Realm", faction = 1, guid = secret, killingBlows = secret, deaths = 0, raceName = "地精", gender = 3,
        stats = { { pvpStatID = 56, pvpStatValue = secret } } },
    restricted,
    { name = secret, faction = 0, guid = secret, damageDone = 100 },
}
assert(not db.battlegroundArchive)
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
local maps = addon.SortedBattlegroundSummaries(prior)
assert(#maps == 2 and maps[1].map == 529 and maps[2].map == 489)
assert(maps[1].outcomes == 0 and maps[1].honorKillsKnown == 0)
assert(maps[2].battles == 1 and maps[2].honorKills == 84 and maps[2].honorPoints == 317)
assert(#addon.SortedBattlegroundMatches(prior.battlegroundArchive, 489) == 1)
local restored = addon.BattlegroundSummary(prior)
prior.battlegroundArchive["489:10"].players[1].honorGained = 0
assert(addon.BattlegroundSummary(prior) == restored and restored.maps[489].honorPoints == 317)
addon.Ledger.RecalculateOverview(prior)
assert(prior.battlegroundSummary ~= restored and prior.battlegroundSummary.maps[489].honorPoints == 0)
assert(prior.battlegroundSummary.maps[489].honorPointsKnown == 1)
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
maps = addon.SortedBattlegroundSummaries(prior)
assert(maps[1].map == 489 and maps[1].battles == 2 and maps[1].outcomes == 2)
assert(maps[1].wins == 1 and maps[1].losses == 0 and maps[1].honorKillsKnown == 1)
prior.battlegroundSummary.version = 0
assert(addon.BattlegroundSummary(prior).maps[489].battles == 2)
addon.Ledger.Clear(db)
Fire("PLAYER_ENTERING_WORLD", false, true)
assert(not db.battlegroundArchive and not db.battlegroundLastComplete and not db.battlegroundSummary)
print("Battleground archive capture, reload, isolation, partial imports and sorting passed")
