-- Minimal shape of two split world windows and the repeated native recap.
-- Names, GUIDs, combat keys and the server epoch are fixture values.
local me, rival = "Player-pursuit-local", "Player-pursuit-rival"
local zone, epoch, session = "Fixture Dunes", 1700000000, 3
local allies = { { id = me, isSelf = true, name = "Fixture Hunter" } }
local enemies = { { id = rival, rivalID = rival, name = "Fixture Druid" } }
local function Snapshot(id, time, reason, active, dead, target)
    return { guid = id, isPlayer = true, opponent = id == rival, uptime = time, reason = reason,
        dead = dead, inCombat = active, targetGUID = target,
        status = { dead = "readable", guid = "readable", inCombat = "readable", targetGUID = "readable" } }
end
local function Row(kind, sequence, second, uptime)
    return { kind = kind, session = session, combatSequence = sequence, time = epoch + second, uptime = uptime,
        instanceType = "none", zone = zone, player = { guid = me } }
end
local function Window(sequence, from, to, start, finish, dead, npc)
    local open, close = Row("COMBAT_START", sequence, from, start), Row("COMBAT_END", sequence, to, finish)
    close.status, close.meterSelection = { meter = "sampled" }, "current"
    close.contacts = {
        [me] = { initial = Snapshot(me, start, "combat-start", true, false),
            latest = Snapshot(me, finish, "combat-end", false, dead) },
        [rival] = { initial = Snapshot(rival, start, "combat-start", true, false, me),
            latest = Snapshot(rival, finish, "combat-end", dead, false, me) },
    }
    local segment = { offset = 0, duration = finish - start, startedAt = open.time, endedAt = close.time,
        startReason = "local-combat", endReason = "local-combat-ended", localNpcDamage = npc,
        reportMeter = { session = session, combatSequence = sequence, time = close.time, uptime = close.uptime,
            status = "sampled", meterSelection = "current" },
        contributionLinks = { { actorID = rival, targetID = me, category = "DamageTaken" } },
    }
    local battle = { origin = "world", sequence = sequence, captureRevision = "fixture",
        zone = zone, mapID = 1446, startedAt = open.time, time = close.time, allies = allies, enemies = enemies,
        events = {}, personalOutcome = { version = 7, outcome = dead and "unknown" or "draw",
            reason = dead and "insufficient-ending-evidence" or "observed-disengagement" },
        observation = { segments = { segment }, assessment = {}, life = {},
            participation = { state = "finalized", boundary = "quiet-timeout", closedAt = close.time + 12 } },
    }
    return battle, open, close
end
local before, open1, close1 = Window(2, 0, 7, 100, 107.056, false, false)
local after, open2, close2 = Window(3, 11, 28, 110.919, 128.069, true, true)
after.observation.segments[1].observationStopped = "left-world"
after.events[1] = { kind = "death", source = "player-dead", targetID = me, offset = 17.15,
    time = close2.time, segmentIndex = 1 }
after.observation.life = {
    { state = "dead", source = "player-dead", offset = 17.15, at = close2.time },
    { state = "ghost", source = "released-spirit", offset = 20.89, at = epoch + 32 },
}
before.rewards = { [rival] = { honorableKills = 1, honor = 3 } }
after.unassignedRewards = { honorableKills = 1, honor = 7 }
local signal = Row("PLAYER_DEAD", 3, 28, 128.069)
signal.deathSequence, signal.player.dead = 2, true
local read = Row("RECAP", 3, 28, 128.069)
read.deathSequence, read.status = 2, { events = "readable" }
read.events = {
    { sourceGUID = "Creature-pursuit-fixture", sourceName = "Fixture Scorpid", event = "SWING_DAMAGE",
        amount = 104, currentHP = 94, overkill = 10, timestamp = epoch + 28.166,
        status = { row = "readable", sourceGUID = "readable", sourceName = "readable" } },
    { sourceGUID = rival, sourceFlags = 66888, event = "SPELL_PERIODIC_DAMAGE", amount = 93,
        currentHP = 187, timestamp = epoch + 23.773, status = { row = "readable" } },
}
local retry = Row("RECAP", 3, 28, 128.379)
retry.deathSequence, retry.status, retry.events = read.deathSequence, read.status, read.events
local duplicate = Row("PLAYER_DEAD", 3, 29, 128.463)
duplicate.deathSequence, duplicate.player.dead = 3, true
local independent = { origin = "world", sequence = 1, outcome = "win", time = epoch - 60, zone = zone,
    allies = allies, enemies = { { id = "Player-earlier", rivalID = "Player-earlier", name = "Earlier Rival" } }, events = {} }
return { version = 1, recordedHonor = 10, rivals = {},
    skirmishes = { ["world:1"] = independent, ["world:2"] = before, ["world:3"] = after } },
    { version = 1, rows = { open1, close1, open2, close2, signal, read, retry, duplicate } }, rival
