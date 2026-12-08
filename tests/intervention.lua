local addon = {}
for _, file in ipairs({ "Ledger", "SkirmishOutcomes", "SkirmishDeathEvidence", "PersonalSkirmishOutcomes",
    "RivalContributions", "Encounter", "SkirmishEvidence", "MeterSourceTotals" }) do
    assert(loadfile("NamesInRed/" .. file .. ".lua"))("NamesInRed", addon)
end
-- Use the production participant writer without creating a game window.
function CreateFrame()
    return { RegisterEvent = function() end, SetScript = function() end }
end
assert(loadfile("NamesInRed/WorldSkirmishes.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/IssueReport.lua"))("NamesInRed", addon)
local fixture = assert(loadfile("tests/fixtures/world40-anonymized.lua"))
local ledger = addon.Ledger

local db, diagnostics, me, ally, one, two, three = fixture()
local battle = db.skirmishes["world:40"]
ledger.Open(db)
assert(#battle.allies == 1 and #battle.events == 2)
assert(ledger.JournalOutcome(battle) == "win")
local function CheckRestored()
    assert(db.skirmishes["world:40"] == battle and #battle.allies == 2 and #battle.enemies == 3)
    assert(battle.allies[2].id == ally and battle.allies[2].level == 33)
    assert(#battle.events == 3 and battle.events[2].targetID == ally and battle.events[2].pvpLinked == false)
    assert(math.abs(battle.events[2].offset - 16.636) < 0.0001)
    assert(not battle.events[2].actorID and not battle.events[2].time and battle.events[2].observedDead)
    assert(ledger.JournalOutcome(battle) == "win" and battle.personalOutcome.casualties.friendly == 0)
    local hk, honor = ledger.SkirmishRewards(battle)
    assert(hk == 2 and honor == 11 and db.encounterSequence == 40)
    for _, id in ipairs({ one, two, three }) do
        local expected = id == three and 0 or 1
        local wins, losses = ledger.RivalContributionScore(db, id)
        assert(wins == expected and losses == 0 and ledger.PersonalCombatScore(db, id) == expected)
    end
end
ledger.Open(db, diagnostics)
CheckRestored()
ledger.Open(db, diagnostics)
ledger.Open(db)
CheckRestored()
local report = addon.BuildIssueReport(db, diagnostics, "world:40")
assert(report:find('"section": "interventionRoster"', 1, true))
assert(not report:find(ally, 1, true) and not report:find("Fixture Friend", 1, true) and #report <= 60 * 1024)

for _, case in ipairs({ "unmatched", "collision", "target-only", "unrelated", "secret", "feign", "pruned", "reused", "old-corpse", "area" }) do
    local saved, rows = fixture()
    local finish = rows.rows[2]
    local contacts = finish.contacts
    if case == "unmatched" then finish.time = finish.time + 1
    elseif case == "collision" then rows.rows[3] = finish
    elseif case == "target-only" then contacts[one].changes = {}
    elseif case == "unrelated" then contacts[two].initial.targetGUID = "Player-fixture-bystander"
    elseif case == "secret" then contacts[two].initial.status.targetGUID = "secret"
    elseif case == "feign" then contacts[ally].initial.feign = true
    elseif case == "old-corpse" then contacts[ally].initial.uptime = rows.rows[1].uptime - 1
    elseif case == "area" then finish.areaChanged = true
    elseif case == "pruned" then finish.contacts = nil
    elseif case == "reused" then contacts[ally].initial.guid = "Player-fixture-bystander" end
    local original = ledger.Open(saved, rows).skirmishes["world:40"]
    assert(#original.allies == 1 and #original.enemies == 3 and #original.events == 2, case)
    if case == "unrelated" then
        local rejected = addon.BuildIssueReport(saved, rows, "world:40")
        assert(rejected:find('"section": "interventionRejected"', 1, true))
        assert(not rejected:find("Player-fixture-bystander", 1, true))
    end
end

for _, case in ipairs({ "dead", "retreated", "stale", "no-join" }) do
    local saved, rows, self, friend, first, second, _, Sample = fixture()
    local fight = saved.skirmishes["world:40"]
    local start, finish = rows.rows[1].uptime, rows.rows[2].uptime
    local contacts = rows.rows[2].contacts
    contacts[friend], contacts[first].changes = nil, nil
    contacts[first].initial.targetGUID, contacts[second].initial.targetGUID = self, self
    local offset = case == "stale" and -9 or -4
    local early = {
        Sample(first, "First Opponent", true, offset, friend, true, false),
        Sample(friend, "Fixture Friend", false, offset, first, true, false),
        Sample(friend, "Fixture Friend", false, -1, nil, false, case == "dead"),
    }
    if case == "no-join" then contacts[first].initial.inCombat = false end
    addon.RecordInterventionRoster(fight, fight.observation.segments[1], 1, contacts, early, start, finish)
    assert(#fight.allies == ((case == "stale" or case == "no-join") and 1 or 2), case)
    assert(#fight.events == 2)
    if case == "dead" then assert(fight.observation.segments[1].interventionRoster[1].corpseOffset == -1) end
end
print("Connected intervention, pruned evidence, untouched awards and repeat reload checks passed")

-- A harmful aura can begin the recorded segment just before the native
-- combat window. Recover a later reciprocal pair using the owned window.
for _, case in ipairs({ "late", "missing", "post-death", "npc-focus", "retargeted", "wrong-map", "wrong-window", "conflict" }) do
    local saved, rows, meID, allyID, enemyID, _, _, Sample = fixture()
    local fight = saved.skirmishes["world:40"]
    local phase = fight.observation.segments[1]
    local start, finish = rows.rows[1], rows.rows[2]
    local contacts = finish.contacts
    fight.mapID, start.mapID = 1444, case == "wrong-map" and 1445 or 1444
    phase.startReason, phase.confirmedBy, phase.localCombatAt = "harmful-aura", "harmful-aura", start.time
    phase.duration = phase.duration + 0.332
    phase.endReason, phase.localExitAlive = "local-combat-ended", true
    phase.contributionLinks = { { category = "DamageDone", actorID = meID, targetID = enemyID } }
    phase.actions = { { kind = "harmful-aura", actorID = meID, targetID = enemyID } }
    fight.enemies = { fight.enemies[1] }
    fight.events = { { kind = "death", targetID = enemyID, offset = 23.413, source = "unit-flags", observedDead = true } }
    fight.rewards = { [enemyID] = { honorableKills = 1, honor = 5 } }
    contacts[enemyID].initial = Sample(enemyID, "First Opponent", true, 0, meID, true, false)
    contacts[enemyID].changes = { Sample(enemyID, "First Opponent", true, 22, allyID, true, false) }
    if case == "retargeted" then
        contacts[enemyID].changes[2] = Sample(enemyID, "First Opponent", true, 22.1, meID, true, false)
    end
    contacts[enemyID].latest = Sample(enemyID, "First Opponent", true, 23.1, nil, false, true)
    local target = case == "npc-focus" and "Creature-fixture" or enemyID
    local appearance = Sample(allyID, "Fixture Friend", false, case == "post-death" and 23.4 or 22.2, target, true, false)
    contacts[allyID] = case ~= "missing" and { initial = appearance, latest = appearance } or nil
    if case == "wrong-window" then phase.reportMeter.combatSequence = 26 end
    if case == "conflict" then
        contacts[allyID].latest = Sample(allyID, "Fixture Friend", true, 22.6, enemyID, true, false)
    end
    for _ = 1, 2 do
        ledger.Open(saved, rows)
        assert(#fight.allies == (case == "late" and 2 or 1), case)
        assert(#fight.events == 1 and not fight.events[1].actorID)
        assert(ledger.JournalOutcome(fight) == "win")
        local hk, honor = ledger.SkirmishRewards(fight)
        assert(hk == 1 and honor == 5)
    end
end
print("Historical late intervention requires a readable, pre-death reciprocal pair in the owned window")
