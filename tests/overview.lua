function GetLocale() return "enUS" end
local addon = {}
for _, file in ipairs({ "Locale", "Ledger", "Encounter", "Overview" }) do
    assert(loadfile("NamesInRed/" .. file .. ".lua"))("NamesInRed", addon)
end
local ledger = addon.Ledger
local db = ledger.Open()
local rival = "Player-rival"
local function Check(wins, losses, draws, unknown)
    local totals = ledger.Overview(db)
    assert(totals.totalWins == wins and totals.totalLosses == losses and totals.totalDraws == draws
        and totals.totalUnknown == unknown and totals.totalSkirmishes == wins + losses + draws + unknown)
    return totals
end
local function Battle(outcome, lifecycle)
    return { allies = { { id = "Player-self", isSelf = true } },
        enemies = { { id = rival, rivalID = rival }, { id = "Player-other", rivalID = "Player-other" } }, events = {},
        personalOutcome = { lifecycle = lifecycle or "finalized", outcome = outcome } }
end
Check(0, 0, 0, 0)
ledger.Overview(db).totalWins = 100
Check(0, 0, 0, 0)
local outcomes = { "win", "loss", "draw", "unknown" }
for i = 1, 128 do ledger.SaveSkirmish(db, tostring(i), Battle(outcomes[(i-1) % 4 + 1])) end
ledger.SaveSkirmish(db, "active", Battle("win", "active"))
local finalizing = ledger.SaveSkirmish(db, "pending", Battle("loss", "awaiting"))
local sample = Battle("win")
sample.demoFaction = "Alliance"
ledger.AddSkirmishRewards(sample, rival, 999, 999)
ledger.SaveSkirmish(db, "seed:battle:sample", sample)
Check(32, 32, 32, 32)
local journalOutcome, evaluated = ledger.JournalOutcome, 0
function ledger.JournalOutcome(...)
    evaluated = evaluated + 1
    return journalOutcome(...)
end
for _ = 1, 3 do Check(32, 32, 32, 32) end
assert(evaluated == 0)
finalizing.personalOutcome.lifecycle = "finalized"
ledger.SaveSkirmish(db, "pending", finalizing)
Check(32, 33, 32, 32)
assert(evaluated == 1)
local correction = db.skirmishes["4"]
correction.personalOutcome.outcome = "win"
ledger.SaveSkirmish(db, "4", correction)
Check(33, 33, 32, 31)
ledger.RemoveSkirmish(db, "2")
Check(33, 32, 32, 31)

addon.db = db
addon.RecordEncounter(rival, "A Rival", "deathsToThem", { time = 8, honor = 3, honorableKills = 1 })
local ledgerRival = db.rivals[rival]
addon.RecordEncounter(rival, "A Rival", "killsAgainstThem", { skirmishID = "4", outcome = "win", honor = 900 })
addon.RecordEncounter("manual:test", "A Rival", "killsAgainstThem", { manual = true, outcome = "win" })
local totals = Check(34, 33, 32, 31)
assert(totals.honor == 3 and totals.honorableKills == 1)
assert(ledger.MergeManualRival(db, "manual:test", rival) == ledgerRival)
Check(34, 33, 32, 31)
ledger.AddRewards(db, "unassignedRewards", 2, 9)
ledger.AddSkirmishRewards(correction, nil, 1, 4)
ledger.AddSkirmishRewards(correction, rival, 1, 5)
ledger.SaveSkirmish(db, "4", correction)
totals = Check(34, 33, 32, 31)
assert(totals.honorableKills == 5 and totals.honor == 21)
assert(ledger.MoveUnassignedRewards(db, correction, 1, 5, rival))
ledger.SaveSkirmish(db, "4", correction)
totals = Check(34, 33, 32, 31)
assert(totals.honorableKills == 5 and totals.honor == 21)
local oldEntry = correction.personalOutcome
ledger.RecalculateOverview(db)
assert(correction.personalOutcome == oldEntry and db.rivals[rival] == ledgerRival)
Check(34, 33, 32, 31)
ledger.Open(db)
totals = Check(34, 33, 32, 31)
assert(totals.honorableKills == 5 and totals.honor == 21)
ledger.Remove(db, rival)
Check(33, 32, 32, 31)
ledger.Clear(db)
assert(Check(0, 0, 0, 0).honor == 0)

local secret, restricted = {}, {}
function issecretvalue(value) return value == secret end
function canaccesstable(value) return value ~= restricted end
local progress = { renownLevel = 2, renownReputationEarned = 450, renownLevelThreshold = 1000, maxLevel = 14 }
local lifetime = 120
Enum = { PvPRanks = { Rank_1 = 5 } }
PVP_RANK_0_NAME = "Unranked"
C_MajorFactions = { GetMajorFactionProgressionInfo = function(id) assert(id == 2800); return progress end }
function GetPVPLifetimeStats() return lifetime, 16 end
local faction = "Alliance"
function UnitFactionGroup(unit) assert(unit == "player"); return faction end
function UnitSex(unit) assert(unit == "player"); return 3 end
function GetText(key, sex) assert(sex == 3); return key == "PVP_RANK_6_1" and "Fixture Rank" or key end
local read = addon.ReadOverviewCharacter
local data = read()
assert(data.rankTitle == "Fixture Rank" and data.rankAtlas == "UI-Character-Info-Honor-Icon-2")
assert(data.current == 450 and data.required == 1000 and data.lifetimeHK == 120 and not data.maxRank)
progress.renownLevel, progress.renownLevelThreshold, lifetime = 14, 0, 0
data = read()
assert(data.maxRank and not data.required and data.lifetimeHK == 0)
progress.renownLevel, progress.renownReputationEarned, progress.renownLevelThreshold, faction = 0, 0, 1000, "Horde"
data = read()
assert(data.current == 0 and data.required == 1000 and not data.maxRank and data.rankTitle == PVP_RANK_0_NAME)
assert(data.rankAtlas == "UI-Character-Info-Honor-Icon-Horde")
progress.renownLevelThreshold, lifetime = secret, secret
data = read()
assert(not data.current and not data.required and not data.lifetimeHK and not data.maxRank)
for _, value in ipairs({ restricted, secret, false }) do
    progress = value
    data = read()
    assert(not data.rankAtlas and not data.rankTitle and not data.required)
end
C_MajorFactions = nil
function GetPVPLifetimeStats() error("restricted call") end
data = read()
assert(not data.rankTitle and not data.lifetimeHK)
print("Overview aggregates, legacy ownership, rewards, restricted rank and lifetime API checks passed")
