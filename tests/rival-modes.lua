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
local _, manualHistory = L.BattlegroundRivalStats(db, "manual:only-name")
assert(#manualHistory == 0)
newest.players[1].killingBlows = 0
db.battlegroundArchive = { ["b-newest"] = newest, ["z-duplicate"] = archive["z-duplicate"] }
summary, history = L.BattlegroundRivalStats(db, unknown)
assert(summary.matches == #history and #history == 1 and summary.kills == nil)
db.battlegroundArchive = { allies = archive.allies, conflict = archive.conflict }
summary, history = L.BattlegroundRivalStats(db, unknown)
assert(summary.matches == nil and #history == 0)
do
    local start = 1700000000
    local function Match(id, map, finish, duration, team)
        local match = Archived(id, start + finish, 1, 1, team, bg)
        match.map, match.duration = map, duration
        return match
    end
    local function Death(second)
        local event = Kill(bg, me, "death-recap", start + second + 0.125)
        event.time = start + second
        return event
    end
    local function History(map, events)
        local battle = Battle(bg, events)
        battle.instanceMapID = map
        return battle
    end

    local first = Match("first", 489, 2000, 1778, 0)
    local second = Match("second", 489, 4000, 1400, 0)
    local otherMap = Match("other-map", 529, 2000, 1778, 0)
    local allied = Match("allied", 489, 5000, 400, 1)
    local noLocalGUID = Match("unverified-local", 489, 6000, 400, 0)
    noLocalGUID.players[1].guid = nil
    local zero = Match("zero", 489, 7000, 400, 0)
    zero.players[1].deaths = 0

    local outgoing = Kill(me, bg, "party-kill")
    outgoing.time = start + 3500
    local uptimeOnly = Kill(me, bg, "party-kill")
    uptimeOnly.offset = 3501
    local inconsistent = Death(3503)
    inconsistent.time = start + 1003
    local saved = {
        rivals = { [bg] = {} },
        skirmishes = {
            ["bg:1"] = History(489, { Death(1000), Death(1200) }),
            ["bg:2"] = History(489, { Death(1200), Death(3500), outgoing, uptimeOnly, inconsistent }),
            ["bg:3"] = History(529, { Death(1100) }),
            ["bg:4"] = History(489, { Death(4750), Death(5800) }),
            ["bg:5"] = History(nil, { Death(1000), Death(1500) }),
        },
        battlegroundArchive = {
            first = first, duplicate = first, second = second, otherMap = otherMap,
            allied = allied, noLocalGUID = noLocalGUID, zero = zero,
        },
    }
    -- Two valid recaps can belong to a 29:38 Warsong battle, even after
    -- overlapping copies of the same death are read from historical records.
    local totals, entries = L.BattlegroundRivalStats(saved, bg)
    assert(totals.matches == #entries and #entries == 5)
    assert(totals.kills == 2 and totals.deaths == 8)
    local byID, kills, deaths = {}, 0, 0
    for _, entry in ipairs(entries) do
        byID[entry.match.id] = entry.personal
        kills = kills + (entry.personal.kills or 0)
        deaths = deaths + (entry.personal.deaths or 0)
    end
    assert(byID.first.deaths == 2 and byID.first.kills == nil)
    assert(byID.second.deaths == 1 and byID.second.kills == 1)
    assert(byID["other-map"].deaths == 1)
    assert(byID["unverified-local"].deaths == nil and not byID.allied)
    assert(byID.zero.deaths == 0 and byID.zero.kills == nil)
    assert(totals.kills == kills + totals.unassigned.kills and totals.deaths == deaths + totals.unassigned.deaths)
    assert(totals.unassigned.kills == 1 and totals.unassigned.deaths == 4)

    saved.battlegroundArchive.overlap = Match("overlap", 489, 1250, 500, 0)
    totals, entries = L.BattlegroundRivalStats(saved, bg)
    assert(totals.deaths == 8 and totals.unassigned.deaths == 6)
    for _, entry in ipairs(entries) do
        if entry.match == first or entry.match.id == "overlap" then assert(entry.personal.deaths == nil) end
    end
    saved.battlegroundArchive.overlap.players[1].guid = nil
    totals, entries = L.BattlegroundRivalStats(saved, bg)
    assert(totals.deaths == 8 and totals.unassigned.deaths == 6)
    saved.battlegroundArchive.overlap = nil

    -- Conflicting map evidence on different copies of the same recap never
    -- assigns that death twice or picks a map by record order.
    assert(L.SaveSkirmish(saved, "bg:6", History(529, { Death(1000) })))
    totals, entries = L.BattlegroundRivalStats(saved, bg)
    assert(totals.deaths == 8 and totals.unassigned.deaths == 5)
    for _, entry in ipairs(entries) do if entry.match == first then assert(entry.personal.deaths == 1) end end

    saved.battlegroundArchive = { first = first }
    totals, entries = L.BattlegroundRivalStats(saved, bg)
    assert(totals.matches == 1 and totals.deaths == 8 and entries[1].personal.deaths == 1)
    assert(totals.unassigned.deaths == 7)
end
do
    -- Timing and roster shape from a historical Warsong case, with shifted
    -- server timestamps and anonymous identities.
    local finish, duration = 1700001778, 1778
    local former = "Player-former"
    local stamp = finish - 1443
    local match = Archived("warsong", finish, 1, 1, nil, nil)
    match.map, match.duration, match.hasScoreboard = 489, duration, true
    match.players[2] = nil
    for index = 2, 20 do match.players[index] = { guid = "Player-roster-" .. index,
        faction = index <= 10 and 1 or 0, killingBlows = 0 } end
    local event = Kill(former, me, "death-recap", stamp + 0.593)
    event.time = stamp
    local battle = Battle(former, { event })
    battle.instanceMapID = 489
    local saved = { rivals = { [former] = { displayName = "Former Opponent" } },
        skirmishes = { ["bg:66"] = battle }, battlegroundArchive = { warsong = match } }
    local function AssertRestored()
        local stats, entries = L.BattlegroundRivalStats(saved, former)
        assert(stats.kills == nil and stats.deaths == 1 and stats.matches == #entries and #entries == 1)
        assert(stats.unassigned.deaths == 0 and entries[1].personal.deaths == 1 and entries[1].personal.kills == nil)
        assert(entries[1].rival.name == "Former Opponent" and entries[1].rival.guid == former)
        assert(entries[1].rival.killingBlows == nil and entries[1].rival.deaths == nil)
        assert(#match.players == 20 and entries[1].match == match)
        for _, row in ipairs(match.players) do assert(row.guid ~= former and row ~= entries[1].rival) end
    end
    AssertRestored()
    AssertRestored()
    local duplicate = Battle(former, { Kill(former, me, "death-recap", event.recapTimestamp) })
    duplicate.instanceMapID = 489
    assert(L.SaveSkirmish(saved, "bg:67", duplicate))
    AssertRestored()

    local function AssertUnassigned()
        local stats, entries = L.BattlegroundRivalStats(saved, former)
        assert(stats.deaths == 1 and stats.unassigned.deaths == 1 and stats.matches == nil and #entries == 0)
    end
    local overlap = Archived("other", finish - 30, 1, 1, nil, nil)
    overlap.map, overlap.duration = 489, duration
    saved.battlegroundArchive.other = overlap
    AssertUnassigned()
    saved.battlegroundArchive.other = nil

    match.players[20] = { guid = former, faction = 1 }
    AssertUnassigned()
    match.players[20].faction = nil
    AssertUnassigned()
    match.players[20] = nil
    match.players[1].guid = "Player-other-local"
    AssertUnassigned()
    match.players[1].guid = me
    match.map = 529
    AssertUnassigned()
    match.map = 489
    match.duration = 1200
    AssertUnassigned()
    assert(saved.skirmishes["bg:66"].events[1] == event and event.time == stamp)
end
do
    local stamp = 1700000100
    local death = Kill(bg, me, "death-recap", stamp + 0.125)
    death.time = stamp
    local historical = Battle(bg, { death })
    historical.instanceMapID = 489
    local function Match(id, finish, duration, rivalTeam)
        local match = Archived(id, finish, 1, 1, rivalTeam, bg)
        match.map, match.duration = 489, duration
        return match
    end
    local enemy = Match("duplicate", stamp + 40, 100, 0)
    local ally = Match("duplicate", stamp + 40, 100, 1)
    local saved = { rivals = { [bg] = {} }, skirmishes = { ["bg:1"] = historical } }
    for _, archive in ipairs({ { a = enemy, z = ally }, { a = ally, z = enemy } }) do
        saved.battlegroundArchive = archive
        local stats, entries = L.BattlegroundRivalStats(saved, bg)
        assert(stats.matches == nil and #entries == 0)
        assert(stats.deaths == 1 and stats.unassigned.deaths == 1)
        assert(enemy.players[2].faction == 0 and ally.players[2].faction == 1)
    end

    local later = Match("duplicate", stamp + 300, 100, 0)
    local third = Match("third", stamp + 30, 80, 0)
    saved.battlegroundArchive = { first = enemy, later = later, third = third }
    local stats, entries = L.BattlegroundRivalStats(saved, bg)
    assert(stats.matches == 1 and #entries == 1 and entries[1].match == third)
    assert(stats.deaths == 1 and stats.unassigned.deaths == 1 and entries[1].personal.deaths == nil)

    local identical = Match("duplicate", stamp + 40, 100, 0)
    saved.battlegroundArchive = { first = enemy, identical = identical }
    stats, entries = L.BattlegroundRivalStats(saved, bg)
    assert(stats.matches == 1 and #entries == 1 and stats.deaths == 1)
    assert(stats.unassigned.deaths == 0 and entries[1].personal.deaths == 1)
end
print("Rival modes remain separate, with direct battleground evidence and independently proved zeros")
