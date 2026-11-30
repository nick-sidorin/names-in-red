-- Roster, timing and rewards from the retained SavedVariables. Targeting
-- rows are reconstructed from the documented #65 findings. The rolling
-- diagnostic window was already absent from the attachment.
local me, ally = "Player-fixture-self", "Player-fixture-friend"
local one, two, three = "Player-fixture-first", "Player-fixture-second", "Player-fixture-third"
local startTime, start = 1000, 200
local segment = { offset = 0, startedAt = startTime, endedAt = startTime + 48, duration = 47.48,
    localNpcDamage = true, reportMeter = { session = 81, combatSequence = 25,
        time = startTime + 48, uptime = start + 47.48 } }
local function Rival(id, name)
    return { id = id, rivalID = id, name = name }
end
local self = { id = me, isSelf = true, name = "Fixture Local" }
local enemies = { Rival(one, "First Opponent"), Rival(two, "Second Opponent"), Rival(three, "Third Opponent") }
local battle = {
    sequence = 40, origin = "world", zone = "Fixture Valley", startedAt = startTime, time = startTime + 48,
    allies = { self }, enemies = enemies,
    events = {
        { kind = "kill", actorID = me, targetID = one, offset = 15.718, source = "party-kill", observedDead = true },
        { kind = "kill", actorID = me, targetID = two, offset = 27.370, source = "party-kill", observedDead = true },
    },
    rewards = { [one] = { honorableKills = 1, honor = 5 }, [two] = { honorableKills = 1, honor = 6 } },
    observation = { segments = { segment }, assessment = {}, participation = {
        state = "finalized", boundary = "quiet-timeout",
        first = { offset = 49, units = { [me] = { dead = false, combat = false }, [three] = { dead = false, combat = false } } },
        last = { offset = 52, units = { [me] = { dead = false, combat = false }, [three] = { dead = false, combat = false } } },
    } },
}
local db = { version = 1, rivals = {}, encounterSequence = 40, skirmishes = { ["world:40"] = battle } }
for _, rival in ipairs(enemies) do db.rivals[rival.id] = { displayName = rival.name } end

local function Sample(id, name, hostile, offset, target, active, dead)
    return { guid = id, name = name, faction = hostile and "Horde" or "Alliance", isPlayer = true,
        opponent = hostile, pvp = true, uptime = start + offset, targetGUID = target, inCombat = active,
        dead = dead, feign = false, status = { guid = "readable", faction = "readable", isPlayer = "readable",
            opponent = "readable", pvp = "readable", targetGUID = target and "readable" or "absent",
            inCombat = "readable", dead = "readable", feign = "readable" } }
end
local player = Sample(me, self.name, false, 0, one, true, false)
local corpse = Sample(ally, "Fixture Friend", false, 16.636, nil, false, true)
corpse.class, corpse.level, corpse.race, corpse.sex = "ROGUE", 33, "Human", 3
local contacts = {
    [me] = { initial = player },
    [one] = { initial = Sample(one, enemies[1].name, true, 0, ally, true, false),
        changes = { Sample(one, enemies[1].name, true, 6, ally, true, false) } },
    [two] = { initial = Sample(two, enemies[2].name, true, 0, ally, true, false) },
    [three] = { initial = Sample(three, enemies[3].name, true, 32.487, me, false, false) },
    [ally] = { initial = corpse, latest = corpse },
}
local diagnostics = { version = 1, rows = {
    { session = 81, combatSequence = 25, kind = "COMBAT_START", instanceType = "none", zone = battle.zone,
        player = player, time = startTime, uptime = start },
    { session = 81, combatSequence = 25, kind = "COMBAT_END", instanceType = "none", zone = battle.zone,
        player = player, time = segment.endedAt, uptime = segment.reportMeter.uptime, contacts = contacts },
} }
return db, diagnostics, me, ally, one, two, three, Sample
