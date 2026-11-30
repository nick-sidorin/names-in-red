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
