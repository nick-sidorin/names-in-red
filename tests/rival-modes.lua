local addon = {}
for _, name in ipairs({ "Ledger", "RivalModeStats" }) do assert(loadfile("NamesInRed/" .. name .. ".lua"))("NamesInRed", addon) end

local L = addon.Ledger
local world, bg, mixed, unknown, me = "Player-world", "Player-bg", "Player-mixed", "Player-unknown", "Player-self"
local db = {
    rivals = {
        [world] = { encounters = { { time = 20, origin = "world", manual = true, outcome = "win" } } },
        [bg] = { encounters = { { time = 21, origin = "battleground", outcome = "win", honor = 12 } } },
        [mixed] = { encounters = {
            { time = 22, direction = "killsAgainstThem", origin = "world" },
            { time = 23, direction = "deathsToThem", origin = "battleground", honor = 40 },
        } },
        [unknown] = {},
    },
    skirmishes = {},
    battlegroundArchive = {
        covered = { localTeam = 1, players = {
            { guid = me, isSelf = true, faction = 1, killingBlows = 0 },
            { guid = unknown, faction = 0, killingBlows = 4, deaths = 5 },
            { guid = mixed, faction = 0, killingBlows = 3, deaths = 6 },
        } },
    },
}
local function Kill(actor, target, source, stamp)
    return { kind = "kill", actorID = actor, targetID = target, source = source, recapTimestamp = stamp }
end
local function Battle(id, events)
    return {
        origin = "battleground", allies = { { id = me, isSelf = true } },
        enemies = { { id = id, rivalID = id } }, events = events, outcome = "win",
        rewards = { [id] = { honor = 50, honorableKills = 10 } },
    }
end

db.skirmishes["bg:1"] = Battle(bg, {
    Kill(me, bg, "party-kill"), Kill("Player-ally", bg, "party-kill"),
    Kill("Pet-local", bg, "party-kill"), Kill(bg, me, "death-recap", 50),
})
db.skirmishes["bg:2"] = Battle(bg, { Kill(bg, me, "death-recap", 50), Kill(bg, me, "death-recap", 51) })
db.skirmishes["bg:3"] = Battle(mixed, { Kill(me, mixed, "unverified"), { kind = "death", targetID = mixed } })
local ws = L.WorldRivalStats(db, world)
assert(ws.available and ws.wins == 1 and ws.losses == 0 and not L.BattlegroundRivalStats(db, world).matches)
local bs = L.BattlegroundRivalStats(db, bg)
assert(bs.kills == 1 and bs.deaths == 2 and not L.WorldRivalStats(db, bg).available)
assert(not bs.matches)
ws, bs = L.WorldRivalStats(db, mixed), L.BattlegroundRivalStats(db, mixed)
assert(ws.available and ws.wins == 1 and ws.losses == 0 and ws.honor == 0 and ws.honorableKills == 0)
assert(bs.matches == 1 and bs.kills == nil and bs.deaths == nil)
assert(L.RivalRewards(db, mixed) == 10) -- the historical ledger still owns its rewards

bs = L.BattlegroundRivalStats(db, unknown)
assert(bs.matches == 1 and bs.kills == 0 and bs.deaths == nil)
db.battlegroundArchive.partial = {
    players = { { isSelf = true, faction = 1, deaths = 0 }, { guid = unknown, faction = 0 } },
}
bs = L.BattlegroundRivalStats(db, unknown)
assert(bs.matches == 2 and bs.kills == nil and bs.deaths == nil)
db.battlegroundArchive.partial.players[1].killingBlows = 0
assert(L.BattlegroundRivalStats(db, unknown).kills == 0)
db.battlegroundArchive.partial.players[2].guid = nil
db.battlegroundArchive.partial.players[2].name = "A matching name alone is insufficient"
assert(L.BattlegroundRivalStats(db, unknown).matches == 1)
assert(L.BattlegroundRivalStats(db, "manual:only-name").kills == nil)
local function Archived(id, time, localTeam, selfTeam, rivalTeam, rivalGUID)
    return { id = id, finishedAt = time, localTeam = localTeam, players = {
        { guid = me, isSelf = true, faction = selfTeam },
        { guid = rivalGUID, name = "Same Name-Realm", faction = rivalTeam },
    } }
end

local older = Archived("older", 10, 0, 0, 1, unknown)
local newest = Archived("newest", 20, nil, 1, 0, unknown)
local nativeTeam = Archived("native-team", 20, 1, nil, 0, unknown)
local archive = {
    ["z-duplicate"] = Archived("newest", 20, nil, 1, 0, unknown),
    ["b-newest"] = newest,
    ["a-native"] = nativeTeam,
    older = older,
    allies = Archived("allies", 21, 0, 0, 0, unknown),
    ambiguous = Archived("ambiguous", 22, nil, nil, 0, unknown),
    conflict = Archived("conflict", 23, 1, 0, 0, unknown),
    nameless = Archived("nameless-guid", 24, 1, 1, 0, nil),
    namesake = Archived("namesake", 25, 1, 1, 0, "Player-namesake"),
    doubleSelf = Archived("double-self", 26, 1, 1, 0, unknown),
    doubleRival = Archived("double-rival", 27, 1, 1, 0, unknown),
    noSelf = Archived("no-self", 28, 1, 1, 0, unknown),
    noRivalTeam = Archived("no-rival-team", 29, 1, 1, nil, unknown),
}
archive.doubleSelf.players[3] = { guid = "Player-other", isSelf = true, faction = 1 }
archive.doubleRival.players[3] = { guid = unknown, faction = 0 }
archive.noSelf.players[1].isSelf = nil
db.battlegroundArchive = archive
local summary, history = L.BattlegroundRivalStats(db, unknown)
assert(summary.matches == #history and #history == 3)
assert(history[1].match == nativeTeam and history[2].match == newest and history[3].match == older)
assert(history[2].localTeam == 1 and history[2].player == newest.players[1] and history[2].rival == newest.players[2])
assert(history[3].localTeam == 0 and archive.allies.players[2].faction == 0)
assert(summary.kills == nil and summary.deaths == nil)
assert(#L.RivalBattlegroundMatches(db, "manual:only-name") == 0)
newest.players[1].killingBlows = 0
db.battlegroundArchive = { ["b-newest"] = newest, ["z-duplicate"] = archive["z-duplicate"] }
summary, history = L.BattlegroundRivalStats(db, unknown)
assert(summary.matches == #history and #history == 1 and summary.kills == nil)
db.battlegroundArchive = { allies = archive.allies, conflict = archive.conflict }
summary, history = L.BattlegroundRivalStats(db, unknown)
assert(summary.matches == nil and #history == 0)
print("Rival modes remain separate, with direct battleground evidence and independently proved zeros")
