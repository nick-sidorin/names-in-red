local addon = {}
for _, file in ipairs({ "Ledger", "SkirmishOutcomes", "SkirmishDeathEvidence", "PersonalSkirmishOutcomes",
    "RivalContributions", "Encounter", "SkirmishEvidence", "MeterSourceTotals" }) do
    assert(loadfile("NamesInRed/" .. file .. ".lua"))("NamesInRed", addon)
end
function CreateFrame() return { RegisterEvent = function() end, SetScript = function() end } end
assert(loadfile("NamesInRed/WorldSkirmishes.lua"))("NamesInRed", addon)

local ledger = addon.Ledger
local me, ally, enemy, second = "Player-self", "Player-friend", "Player-enemy", "Player-second"
local function Battle()
    local segment = { offset = 0, duration = 12, startedAt = 1100, endedAt = 1112, endReason = "local-combat-ended" }
    local battle = { origin = "world", zone = "Fixture Zone", time = 1100, startedAt = 1100,
        allies = { { id = me, isSelf = true } }, enemies = { { id = enemy, rivalID = enemy } }, events = {},
        observation = { segments = { segment }, assessment = {},
            participation = { state = "finalized", boundary = "quiet-timeout" } } }
    return battle, segment, { version = 1, rivals = {}, skirmishes = { ["world:1"] = battle } }
end

local function LinkedFight()
    local battle, first, db = Battle()
    battle.enemies[2] = { id = second, rivalID = second }
    local last = { offset = 15, duration = 8, endReason = "local-combat-ended", outgoingLocalSurvivor = true,
        continuation = "observed-combat-gap" }
    battle.observation.segments = { first, last }
    battle.events = {
        { kind = "kill", targetID = enemy, actorID = me, offset = 6, segmentIndex = 1 },
        { kind = "kill", targetID = second, actorID = me, offset = 20, segmentIndex = 2 },
    }
    return battle, last, db
end

do
    local battle = LinkedFight()
    local result = addon.EvaluatePersonalSkirmish(battle)
    assert(result.outcome == "win", "connected elimination returned " .. tostring(result.outcome))
    assert(result.reason == "enemy-elimination" and result.casualties.enemy == 2)
end

-- Further life evidence must agree with the final exit across both segments.
for _, case in ipairs({ "reload", "revived-during-gap", "killed-again", "later-unlinked-revival",
    "later-linked-action", "awaiting-continuation", "other-record" }) do
    local battle, last, db = LinkedFight()
    local expected = "unknown"
    if case == "reload" then
        battle.personalOutcome = { version = 6, lifecycle = "finalized", outcome = "unknown" }
        expected = "win"
    elseif case == "revived-during-gap" or case == "killed-again" then
        table.insert(battle.events, 2, { kind = "revive", targetID = enemy, offset = 14 })
        if case == "killed-again" then
            battle.events[4] = { kind = "kill", targetID = enemy, actorID = me, offset = 21, segmentIndex = 2 }
            expected = "win"
        end
    elseif case == "later-unlinked-revival" or case == "later-linked-action" then
        battle.events[3] = { kind = "revive", targetID = enemy, offset = 24 }
        if case == "later-unlinked-revival" then
            expected = "win"
        else
            battle.observation.assessment.lastAction = { actorID = enemy, targetID = me, offset = 25 }
        end
    elseif case == "other-record" then
        local earlier = Battle()
        earlier.startedAt, earlier.time = 1050, 1050
        earlier.events[1] = table.remove(battle.events, 1)
        db.skirmishes["world:2"] = earlier
    else
        battle.observation.participation.state = "awaiting"
        local result = addon.EvaluatePersonalSkirmish(battle)
        assert(result.lifecycle == "awaiting" and not result.outcome)
    end
    if case ~= "awaiting-continuation" then
        for _ = 1, 2 do
            ledger.Open(db)
            assert(ledger.JournalOutcome(battle) == expected, case)
            if case == "killed-again" then assert(battle.personalOutcome.casualties.enemy == 3) end
            if case == "later-unlinked-revival" then
                assert(battle.personalOutcome.lifeCutoff == last.offset + last.duration)
                assert(ledger.ParticipantLife(battle)[enemy].kind == "kill")
            end
        end
    end
end

local function CheckScore(battle, expectedWin, expectedLoss, expectedKills, expectedDeaths)
    local db = { version = 1, rivals = {}, skirmishes = { ["world:1"] = battle } }
    local summary = assert(ledger.RivalSkirmishes(db, enemy)[1])
    assert(summary.contributionWins == expectedWin and summary.contributionLosses == expectedLoss)
    assert(summary.personalKills == expectedKills and summary.personalDeaths == expectedDeaths)
    assert(summary.opponentDeathIndex == ledger.FirstDeaths(battle)[enemy])
    return summary
end

for _, case in ipairs({ "separate", "linked-action", "linked-meter", "rival-in-combat", "no-exit" }) do
    local battle, segment, db = Battle()
    battle.allies[2] = { id = ally }
    battle.events[1] = { kind = "death", targetID = enemy, offset = 6, segmentIndex = 1, observedDead = true }
    battle.events[2] = { kind = "revive", targetID = enemy, offset = 22 }
    segment.outgoingLocalSurvivor = case ~= "no-exit"
    segment.contributionLinks = { { category = "EnemyDamageTaken", actorID = me, targetID = enemy } }
    local assessment = battle.observation.assessment
    assessment.lastMeterActivity = case == "linked-meter" and 22.5 or 13
    assessment.meterPair = { actorID = enemy, targetID = me }
    assessment.first = { offset = 23, units = {
        [enemy] = { dead = false, combat = case == "rival-in-combat" },
        [me] = { dead = false, combat = false },
    } }
    if case == "linked-action" then assessment.lastAction = { actorID = enemy, targetID = me, offset = 23 } end
    ledger.AddSkirmishRewards(battle, enemy, 1, 4)
    local secondBattle = Battle()
    secondBattle.startedAt, secondBattle.time = 1123, 1123
    local secondState = secondBattle.observation.participation
    secondState.first = { offset = 13, units = { [me] = { dead = false, combat = false } } }
    secondState.last = { offset = 15, units = secondState.first.units }
    db.skirmishes["world:2"] = secondBattle
    for _ = 1, 2 do
        ledger.Open(db)
        local settled = case == "separate"
        assert(ledger.JournalOutcome(battle) == (settled and "win" or "unknown"), case)
        assert(ledger.JournalOutcome(secondBattle) == "draw" and db.skirmishes["world:2"] == secondBattle)
        assert(db.skirmishes["world:1"] == battle and #battle.events == 2)
        local life = ledger.ParticipantLife(battle)
        assert(life[enemy].kind == (settled and "death" or "revive"))
        assert(CheckScore(battle, 1, 0, 0, 0).opponentRevived == not settled)
        local hk, honor = ledger.SkirmishRewards(battle)
        assert(hk == 1 and honor == 4)
    end
end

for _, case in ipairs({ "late-corpse", "late-unobserved", "out-of-window", "target-not-in-combat",
    "target-unreadable", "different-life", "no-outgoing", "interrupt-only", "pve-death" }) do
    local battle, segment, db = Battle()
    battle.enemies[2] = { id = second, rivalID = second }
    battle.events[1] = { kind = "kill", actorID = second, targetID = me, offset = 12, segmentIndex = 1 }
    battle.events[2] = { kind = "death", targetID = enemy, offset = case == "out-of-window" and 15 or 12.25,
        observedDead = case ~= "late-unobserved", nonPvPLethal = case == "pve-death" and "npc" or nil }
    if case == "different-life" then
        table.insert(battle.events, 1, { kind = "death", targetID = me, offset = 2 })
        table.insert(battle.events, 2, { kind = "revive", targetID = me, offset = 4 })
    end
    segment.contacts = { [enemy] = { signal = "combat-end", dead = false,
        deadStatus = case == "target-unreadable" and "secret" or "readable",
        inCombat = case ~= "target-not-in-combat", last = 12 } }
    if case ~= "no-outgoing" then
        segment.contributionLinks = { { actorID = me, targetID = enemy,
            category = case == "interrupt-only" and "Interrupts" or "EnemyDamageTaken" } }
    end
    ledger.Open(db)
    assert(ledger.JournalOutcome(battle) == "loss" and battle.personalOutcome.reason == "terminal-personal-death")
    local expected = case == "late-corpse" and 1 or 0
    assert(battle.personalOutcome.casualties.enemy == expected, case)
    CheckScore(battle, expected, 0, 0, 0)
end

local function Readable(fields)
    local status = {}
    for word in fields:gmatch("%S+") do status[word] = "readable" end
    return status
end

local function MeterCase()
    local battle, segment, db = Battle()
    battle.events = { { kind = "kill", actorID = me, targetID = enemy, offset = 6, segmentIndex = 1, observedDead = true } }
    ledger.AddSkirmishRewards(battle, enemy, 1, 3)
    segment.contacts = { [me] = { signal = "combat-end", deadStatus = "readable", dead = false, inCombat = false, last = 12 } }
    local player = { guid = me, faction = "Alliance" }
    local function Row(kind, seq, uptime)
        return { kind = kind, session = 2, combatSequence = seq, uptime = uptime, time = math.floor(uptime) + 1000,
            zone = battle.zone, instanceType = "none", player = player, status = Readable("availableSessions") }
    end
    local older = Row("COMBAT_END", 6, 94)
    local start, finish = Row("COMBAT_START", 7, 100.1), Row("COMBAT_END", 7, 112)
    segment.localCombatAt, segment.startReason = 1100, "harmful-aura"
    segment.reportMeter = { status = "interrupted", session = 2, combatSequence = 7, time = finish.time, uptime = finish.uptime }
    finish.status.meter, finish.status.meterInterruption = "interrupted", "superseded"
    local nextStart, nextEnd = Row("COMBAT_START", 8, 112.2), Row("COMBAT_END", 8, 138)
    local function Unit(id, at, dead, name, surname, class, hostile)
        return { guid = id, uptime = at, dead = dead, feign = false, isPlayer = true, pvp = true,
            name = name, surname = surname, class = class, opponent = hostile, faction = hostile and "Horde" or "Alliance",
            status = Readable("guid isPlayer faction opponent pvp name surname class dead feign") }
    end
    local victimStart = Unit(enemy, 100.1, false, "Known", "Rival", "SHAMAN", true)
    local victimCorpse = Unit(enemy, 106.3, true, "Known", "Rival", "SHAMAN", true)
    local laterCorpse = Unit(enemy, 115, true, "Known", "Rival", "SHAMAN", true)
    local function Contact(initial, latest)
        return { initial = initial, latest = latest, firstSeen = initial.uptime, lastSeen = latest.uptime }
    end
    local localUnit = Unit(me, 100.1, false, "Local", "Hunter", "HUNTER", false)
    local friend = Unit(ally, 102, false, "Friendly", "Druid", "DRUID", false)
    finish.contacts = { [enemy] = Contact(victimStart, victimCorpse), [me] = Contact(localUnit, localUnit),
        [ally] = Contact(friend, friend) }
    nextEnd.contacts = { [enemy] = Contact(laterCorpse, laterCorpse) }
    nextEnd.status.meter, nextEnd.status.meterWindow, nextEnd.meterSelection = "sampled", "previous-window-pending", "current-fallback"
    nextEnd.newMeterSessionIDs = {}
    local function Signal(kind)
        return { sessionID = 0, meterType = kind, firstUptime = 113, uptime = 136 }
    end
    nextEnd.meterUpdates = { ["0:0"] = Signal(0), ["0:10"] = Signal(10) }
    local function Source(id, total)
        return { sourceGUID = id, totalAmount = total, status = Readable("row sourceGUID totalAmount") }
    end
    local function NoSpell(name, amount)
        return { spellID = 0, creatureName = "", totalAmount = amount, targetCount = 1, detailStatus = "readable",
            status = Readable("row spellID totalAmount creatureName"), target = {
                unitName = name, unitClassFilename = "", amount = 0, isMob = false, isPet = false,
                status = Readable("row unitName unitClassFilename amount isMob isPet") } }
    end
    local rival = Source(enemy, 300)
    rival.name, rival.classFilename = "Known Rival", "SHAMAN"
    rival.status.name, rival.status.classFilename, rival.status.spells = "readable", "readable", "readable"
    rival.spellCount, rival.spells = 2, { NoSpell("Local Hunter", 200), NoSpell("Friendly Druid", 100) }
    local npc = { name = "Fixture Creature", sourceCreatureID = 555, status = Readable("row name sourceCreatureID") }
    local function Category(total, ...)
        local sources = { ... }
        return { totalAmount = total, duration = 38, sourceCount = #sources, sources = sources,
            status = Readable("session sources duration totalAmount") }
    end
    nextEnd.meter = { DamageDone = Category(800, Source(me, 500), Source(ally, 300)),
        EnemyDamageTaken = Category(750, rival, npc) }
    return battle, segment, db, { version = 1, rows = { older, start, finish, nextStart, nextEnd } }, nextEnd, rival
end

for _, case in ipairs({ "match", "overlap", "reset", "duplicate", "new-live-target", "secret-victim", "secret-spell",
    "no-meter-update", "wrong-source", "bad-sum", "wrong-owner", "new-kill", "ambiguous-name", "missing-corpse" }) do
    local battle, segment, db, log, successor, rival = MeterCase()
    if case == "overlap" then successor.meter.DamageDone.duration = 45; successor.meter.EnemyDamageTaken.duration = 45
    elseif case == "reset" then successor.meterReset = true
    elseif case == "duplicate" then log.rows[6] = successor
    elseif case == "new-live-target" then successor.contacts[enemy].latest.dead = false
    elseif case == "secret-victim" then rival.status.sourceGUID = "secret"
    elseif case == "secret-spell" then rival.spells[2].target.status.unitName = "secret"
    elseif case == "no-meter-update" then successor.meterUpdates["0:0"] = nil
    elseif case == "wrong-source" then rival.sourceGUID = second
    elseif case == "bad-sum" then rival.totalAmount = 350
    elseif case == "wrong-owner" then log.rows[3].player = { guid = second, faction = "Alliance" }
    elseif case == "new-kill" then log.rows[6] = { kind = "PARTY_KILL", session = 2, combatSequence = 8 }
    elseif case == "ambiguous-name" then
        local first = log.rows[3].contacts[ally]
        local duplicate = {}
        for k, v in pairs(first.latest) do duplicate[k] = v end
        duplicate.guid = second
        log.rows[3].contacts[second] = { latest = duplicate }
    elseif case == "missing-corpse" then successor.contacts[enemy] = nil end
    for _ = 1, 2 do
        ledger.Open(db, log)
        assert(db.skirmishes["world:1"] == battle and not db.skirmishes["world:2"])
        assert(ledger.JournalOutcome(battle) == "win" and #battle.events == 1, case)
        CheckScore(battle, 1, 0, 1, 0)
        local hk, honor = ledger.SkirmishRewards(battle)
        assert(hk == 1 and honor == 3)
        if case == "match" then
            assert(#battle.allies == 2 and battle.allies[2].id == ally)
            assert(segment.meter.selection == "superseded-victim" and #segment.combatAggregates == 2)
            for _, sum in ipairs(segment.combatAggregates) do
                assert(sum.targetID == enemy and sum.amount == (sum.actorID == me and 200 or 100))
            end
        else
            assert(#battle.allies == 1 and not segment.meter and not segment.combatAggregates, case)
        end
    end
end

print("Superseded PvP meter, settled elimination, posthumous contribution and reload checks passed")
