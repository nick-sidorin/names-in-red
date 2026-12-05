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
print("Rival modes remain separate, with direct battleground evidence and independently proved zeros")
