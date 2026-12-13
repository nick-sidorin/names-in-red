local me, enemy = "Player-terminal-local", "Player-terminal-enemy"
local zone, map = "Fixture Marsh", 600
local function Battle(sequence, startedAt, outcome)
    return {
        sequence = sequence, startedAt = startedAt, time = startedAt,
        origin = "world", zone = zone, mapID = map, captureRevision = "fixture",
        allies = { { id = me, name = "Mock Hunter", isSelf = true } },
        enemies = { { id = enemy, name = "Mock Warlock", rivalID = enemy } },
        events = {}, personalOutcome = { outcome = outcome, version = 7, lifecycle = "finalized" },
        observation = { segments = {}, life = {}, assessment = {}, participation = { state = "finalized" } },
    }
end

local loss = Battle(1, 2000, "loss")
loss.time = 2033
loss.events[1] = {
    kind = "kill", source = "death-recap", targetID = me, actorID = enemy,
    segmentIndex = 1, recapTimestamp = 2033.3, time = 2033, offset = 32.151,
}
loss.observation.life[1] = { state = "dead", source = "player-dead", at = 2032, offset = 32.151 }
loss.observation.segments[1] = {
    offset = 0, duration = 32.151, startedAt = 2000, endedAt = 2032,
    startReason = "local-combat", endReason = "local-combat-ended", confirmedBy = "kill",
    reportMeter = { session = 4, combatSequence = 19, time = 2032, uptime = 732.151, status = "sampled" },
}
local fragment = Battle(2, 2032, "unknown")
fragment.events[1] = {
    kind = "death", source = "player-dead", targetID = me, observedDead = true, time = 2033, offset = 0.342, segmentIndex = 1,
}
fragment.observation.life = {
    { state = "dead", source = "player-dead", at = 2033, offset = 0.342 },
    { state = "ghost", source = "released-spirit", at = 2037, offset = 4.615 },
}
fragment.observation.segments[1] = {
    offset = 0, duration = 0.501, startedAt = 2032, endedAt = 2033,
    startReason = "harmful-aura", endReason = "local-observation-ended", confirmedBy = "harmful-aura",
    actions = { { kind = "harmful-aura", actorID = me, targetID = enemy, targetIsPlayer = true,
        spellID = 14, first = 0, last = 0, count = 1 } },
}
local win = Battle(3, 2200, "win")
win.events[1] = { kind = "kill", source = "party-kill", targetID = enemy, actorID = me, segmentIndex = 1, offset = 4, time = 2204 }
win.observation.segments[1] = { startedAt = 2200, offset = 0, duration = 4 }
win.rewards = { [enemy] = { honorableKills = 1, honor = 10 } }

local function Row(kind, time, uptime, deathSequence)
    return { kind = kind, time = time, uptime = uptime, deathSequence = deathSequence,
        session = 4, combatSequence = 19, instanceType = "none", zone = zone }
end

local function Player(row, dead, ghost)
    row.player = { guid = me, dead = dead, ghost = ghost,
        status = { guid = "readable", dead = "readable", ghost = "readable" } }
    return row
end

local function Recap(sequence, time, uptime)
    local row = Row("RECAP", time, uptime, sequence)
    row.status = { events = "readable" }
    row.events = { { event = "SPELL_PERIODIC_DAMAGE", sourceGUID = enemy, timestamp = 2033.3, overkill = 35,
        status = { row = "readable", sourceGUID = "readable", timestamp = "readable", overkill = "readable" } } }
    return row
end

local start, finish = Player(Row("COMBAT_START", 2000, 700), false), Player(Row("COMBAT_END", 2032, 732.151), true)
start.mapID = map
finish.status, finish.contacts = { meter = "sampled" }, {}
local log = { version = 1, rows = {
    start, Player(Row("PLAYER_DEAD", 2032, 732.151, 1), true), Recap(1, 2032, 732.151), finish,
    Player(Row("PLAYER_DEAD", 2033, 732.625, 2), true), Recap(2, 2033, 732.625),
    Player(Row("PLAYER_ALIVE", 2037, 736.898), true, true),
    Player(Row("PLAYER_UNGHOST", 2178, 898.333), false, false),
} }
local db = { version = 1, rivals = { [enemy] = { displayName = "Mock Warlock" } },
    skirmishes = { ["world:1"] = loss, ["world:2"] = fragment, ["world:3"] = win }, encounterSequence = 3 }
return db, log, enemy
