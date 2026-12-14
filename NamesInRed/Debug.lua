local addonName, addon = ...
local L = addon.L
local frame = CreateFrame("Frame")
local db
local deathSequence = 0
local combatSequence = 0
local combat, settling, passive, lastCombatEnd, lastMeterSnapshot
local bgMatch, bgMatchSequence, bgDuring
local earlyContacts = {}
local limit = 1000
local plateTokens = {}
local diagnosticRegistration, diagnosticBuild
local debugFactions = { alliance = "Alliance", horde = "Horde" }

local function ClearDiagnostics()
    if addon.ClearBattlegroundResearch then addon.ClearBattlegroundResearch() end
    if not db then
        NamesInRedDebugDB = nil
        return
    end
    db.rows, db.dropped = {}, 0
    deathSequence = deathSequence + 1
    combatSequence, combat, settling, passive, lastCombatEnd, lastMeterSnapshot = 0, nil, nil, nil, nil, nil
    bgMatch, bgMatchSequence, bgDuring = nil, nil, nil
end

local function ReadDeathLevel(row, victim, attacker)
    if not row.player or row.player.guid ~= victim then return end
    local player = row.contacts[victim] and row.contacts[victim].latest
    local rival = row.contacts[attacker] and row.contacts[attacker].latest
    if player and player.guid == victim and player.dead == true
        and rival and rival.guid == attacker and type(rival.level) == "number" and (rival.level > 0 or rival.level == -1) then
        return rival.level
    end
end

local function RestoreDeathLevels(journal, diagnostics)
    if type(journal.skirmishes) ~= "table" or type(diagnostics) ~= "table"
        or diagnostics.version ~= 1 or type(diagnostics.rows) ~= "table" then return end
    local combatEnds = {}
    for _, row in ipairs(diagnostics.rows) do
        if type(row) == "table" and row.kind == "COMBAT_END" and row.instanceType == "none" and type(row.time) == "number"
            and type(row.contacts) == "table" and type(row.zone) == "string" then
            -- Leave colliding timestamps ambiguous.
            local previous = combatEnds[row.time]
            combatEnds[row.time] = previous == nil and row or false
        end
    end
    if not next(combatEnds) then return end
    for id, battle in pairs(journal.skirmishes) do
        if type(id) == "string" and id:match("^world:%d+$") and type(battle) == "table"
            and type(battle.events) == "table" and type(battle.enemies) == "table" then
            for _, event in ipairs(battle.events) do
                local row = event.kind == "kill" and combatEnds[event.time]
                local level = row and row.zone == battle.zone and ReadDeathLevel(row, event.targetID, event.actorID)
                if level then
                    for _, rival in ipairs(battle.enemies) do
                        if rival.id == event.actorID and rival.level == nil then
                            rival.level = level
                            addon.Ledger.SaveSkirmish(journal, id, battle)
                            break
                        end
                    end
                end
            end
        end
    end
end

if addon then
    addon.ClearDiagnostics = ClearDiagnostics
    addon.RestoreDeathLevels = RestoreDeathLevels
end

local function Value(value)
    if issecretvalue and issecretvalue(value) then
        return nil, "secret"
    end
    local kind = type(value)
    if kind == "string" or kind == "number" or kind == "boolean" then
        return value, "readable"
    end
    return nil, value == nil and "absent" or "unsupported-type"
end

local function AccessibleTable(value)
    if issecretvalue and issecretvalue(value) then
        return false, "secret"
    end
    if type(value) ~= "table" then
        return false, value == nil and "absent" or "unsupported-type"
    end
    if canaccesstable and not canaccesstable(value) then
        return false, "restricted-table"
    end
    return true
end

local function Capture(result, key, value)
    local clean, status = Value(value)
    result[key] = clean
    result.status[key] = status
end

local function Call(result, key, fn, ...)
    if type(fn) ~= "function" then
        result.status[key] = "unavailable"
        return
    end
    local ok, value, second, third = pcall(fn, ...)
    if not ok then
        result.status[key] = "error"
        return
    end
    Capture(result, key, value)
    return second, third
end

local function Unit(unit)
    local data = { status = {} }
    Call(data, "guid", UnitGUID, unit)
    Capture(data, "surname", Call(data, "name", UnitName, unit))
    Call(data, "faction", UnitFactionGroup, unit)
    Call(data, "isPlayer", UnitIsPlayer, unit)
    Call(data, "opponent", UnitCanAttack, "player", unit)
    Call(data, "level", UnitLevel, unit)
    if addon.ReadUnitLevel then
        Call(data, "effectiveLevel", UnitEffectiveLevel, unit)
        local level = addon.ReadUnitLevel(unit)
        if level then data.level, data.status.level = level, "readable" end
    end
    Capture(data, "class", Call(data, "className", UnitClass, unit))
    return data
end

local function NewRow(kind)
    local row = {
        kind = kind, status = {}, session = db.session,
        combatSequence = combatSequence > 0 and combatSequence or nil,
    }
    Call(row, "time", GetServerTime)
    Call(row, "uptime", GetTime)
    Call(row, "instanceType", function()
        local _, instanceType = IsInInstance()
        return instanceType
    end)
    if row.instanceType == "pvp" then
        row.origin = "battleground"
        Call(row, "instanceMapID", addon.BattlegroundMapID)
        if row.instanceMapID then
            if not bgMatch or bgMatch.map ~= row.instanceMapID then
                bgMatchSequence = (bgMatchSequence or 0) + 1
                bgMatch, bgDuring = { map = row.instanceMapID, id = bgMatchSequence }, nil
            end
            row.bgMatch = bgMatch.id
        end
    end
    Call(row, "inCombat", InCombatLockdown)
    Call(row, "zone", GetRealZoneText)
    return row
end

local researchMilestone = { COMBAT_START = true, COMBAT_END = true, PVP_MATCH_COMPLETE = true,
    PARTY_KILL = true, PLAYER_DEAD = true, RECAP = true, HONOR_CURRENCY_UPDATE = true }
local function Add(kind)
    local row = NewRow(kind)
    if #db.rows >= limit then
        table.remove(db.rows, 1)
        db.dropped = db.dropped + 1
    end
    db.rows[#db.rows + 1] = row
    if addon.AppendBattlegroundResearch then addon.AppendBattlegroundResearch(row, researchMilestone[kind]) end
    return row
end

local function Context(row)
    row.player = Unit("player")
    row.target = Unit("target")
    row.mouseover = Unit("mouseover")
end

local recapFields = {
    "sourceGUID", "sourceName", "sourceFlags", "event", "spellId", "spellName",
    "amount", "overkill", "absorbed", "timestamp", "currentHP",
}

local function Recap(sequence, delay)
    if sequence ~= deathSequence then
        return
    end
    local row = Add("RECAP")
    row.deathSequence, row.delay = sequence, delay
    local api = C_DeathRecap
    Call(row, "hasEvents", api and api.HasRecapEvents)
    if not api or not api.GetRecapEvents then
        row.status.events = "unavailable"
        return
    end
    local ok, events = pcall(api.GetRecapEvents)
    if not ok then
        row.status.events = "error"
        return
    end
    local accessible, status = AccessibleTable(events)
    row.status.events = accessible and "readable" or status
    if not accessible then
        return
    end
    row.eventCount = #events
    row.events = {}
    for index = 1, math.min(row.eventCount, 32) do
        local event = events[index]
        local hit = { status = {} }
        local readable, reason = AccessibleTable(event)
        hit.status.row = readable and "readable" or reason
        if readable then
            for _, field in ipairs(recapFields) do
                Capture(hit, field, event[field])
            end
        end
        row.events[index] = hit
    end
end

local function Score(row)
    local result = { status = {} }
    row.score = result
    local playerGUID = row.player.guid
    local api = C_PvP and C_PvP.GetScoreInfoByPlayerGuid
    if not playerGUID or not api then
        result.status.row = not api and "unavailable" or row.player.status.guid
        return
    end
    local ok, score = pcall(api, playerGUID)
    if not ok then
        result.status.row = "error"
        return
    end
    local readable, reason = AccessibleTable(score)
    result.status.row = readable and "readable" or reason
    if readable then
        Capture(result, "killingBlows", score.killingBlows)
        Capture(result, "honorableKills", score.honorableKills)
        Capture(result, "deaths", score.deaths)
        Capture(result, "healingDone", score.healingDone)
    end
end


local function Sample(row)
    Context(row)
    Call(row, "sessionHK", GetPVPSessionStats)
    Capture(row, "damageMeterFailure", Call(row, "damageMeterAvailable", C_DamageMeter and C_DamageMeter.IsDamageMeterAvailable))
    if row.instanceType == "pvp" or row.instanceType == "arena" then
        Score(row)
    end
end

local function ReadResult(result, key, fn, ...)
    if type(fn) ~= "function" then
        result.status[key] = "unavailable"
        return
    end
    local ok, value = pcall(fn, ...)
    if not ok then
        result.status[key] = "error"
        return
    end
    local readable, reason = AccessibleTable(value)
    result.status[key] = readable and "readable" or reason
    if readable then return value end
end

local function CopyRow(input, fields, output)
    output = output or { status = {} }
    local readable, reason = AccessibleTable(input)
    output.status.row = readable and "readable" or reason
    if readable then
        for _, key in ipairs(fields) do Capture(output, key, input[key]) end
    end
    return output
end

local function PetToken(unit)
    if unit == "player" then return "pet" end
    local prefix, index = unit:match("^(party)(%d+)$")
    if not prefix then prefix, index = unit:match("^(raid)(%d+)$") end
    if prefix then return prefix .. "pet" .. index end
end

local function CopyGroup(row)
    Call(row, "groupSize", GetNumGroupMembers)
    Call(row, "subgroupSize", GetNumSubgroupMembers)
    Call(row, "inRaid", IsInRaid)
    local count = row.inRaid and row.groupSize or row.subgroupSize
    row.group = {}
    if type(count) ~= "number" then return end
    for index = 1, math.min(count, 10) do
        local token = (row.inRaid and "raid" or "party") .. index
        row.group[index] = Unit(token)
        Call(row.group[index], "targetGUID", UnitGUID, token .. "target")
        Call(row.group[index], "petGUID", UnitGUID, PetToken(token))
    end
end

local scoreFields = { "name", "guid", "faction", "raceName", "gender", "className", "classToken" }
local matchTotalFields = { "honorableKills", "killingBlows", "deaths", "honorGained", "damageDone", "healingDone" }
local function BattlegroundRoster(phase)
    local _, instance = addon.SafeRead(IsInInstance)
    if instance ~= "pvp" or not addon.IsBattlegroundTrackingEnabled()
        or not GetNumBattlefieldScores or not (C_PvP and C_PvP.GetScoreInfo) then return end
    local row = Add("BG_SCORE_ROSTER")
    row.phase, row.player = phase, Unit("player")
    Call(row, "scoreCount", GetNumBattlefieldScores)
    local count = row.scoreCount
    row.roster = {}
    if type(count) ~= "number" or count < 0 or count > 80 or count ~= math.floor(count) then return row end
    for index = 1, count do
        local entry = { status = {} }
        row.roster[index] = entry
        local score = ReadResult(entry, "row", C_PvP and C_PvP.GetScoreInfo, index)
        if score then
            for _, key in ipairs(scoreFields) do Capture(entry, key, score[key]) end
            if phase:match("^complete") and entry.guid and entry.guid == row.player.guid then
                row.matchTotals = { status = {} }
                for _, key in ipairs(matchTotalFields) do Capture(row.matchTotals, key, score[key]) end
            end
        end
    end
    return row
end

local function SessionIDs(result, api)
    local sessions = ReadResult(result, "availableSessions", api.GetAvailableCombatSessions)
    if not sessions then return end
    local known = {}
    for _, session in ipairs(sessions) do
        local id = AccessibleTable(session) and Value(session.sessionID)
        if type(id) ~= "number" then
            result.status.availableSessions = "partial"
            return
        end
        known[id] = true
    end
    return known
end

local sourceFields = {
    "sourceGUID", "sourceCreatureID", "name", "classFilename", "classification",
    "factionGroup", "isLocalPlayer", "totalAmount", "deathRecapID", "deathTimeSeconds",
    "sourceDisplayType",
}
local sourceKeyFields = { "sourceGUID", "sourceCreatureID", "totalAmount", "isLocalPlayer" }
local spellFields = { "spellID", "totalAmount", "overkillAmount", "creatureName" }
local targetFields = { "unitName", "unitClassFilename", "classification", "isPet", "isMob", "amount" }

local meterCategories = {
    "DamageDone", "DamageTaken", "EnemyDamageTaken", "HealingDone", "Absorbs", "Interrupts", "Dispels", "Deaths",
}

local function Count(counts, reason)
    counts[reason] = (counts[reason] or 0) + 1
end

local function Retryable(reason)
    return reason == "secret" or reason == "restricted-table" or reason == "absent" or reason == "error"
end

local function SpellTargets(entry, sample, actor, category, evidence, counts, scratch, accept, probe, source, targetLimit)
    local details = entry.combatSpellDetails
    local readable, reason = AccessibleTable(details)
    if not readable then
        if sample then sample.detailStatus = reason end
        if actor then
            Count(counts, "details-" .. reason)
            if probe then addon.SampleCombatMeter(probe, category, actor, source, entry, nil, "details-" .. reason) end
        end
        return actor and Retryable(reason)
    end
    if next(details) == nil then
        if sample then sample.detailStatus = "empty" end
        if actor then
            Count(counts, "details-empty")
            if probe then addon.SampleCombatMeter(probe, category, actor, source, entry, nil, "details-empty") end
        end
        return
    end
    local listed = #details > 0
    local size = listed and #details or 1
    if sample then
        sample.detailStatus = "readable"
        sample.targetCount = size
        if listed then sample.targets = {} end
    end
    local retry = false
    for index = 1, actor and size or math.min(size, targetLimit) do
        local retain = sample and index <= targetLimit
        local input = details
        if listed then input = details[index] end
        local target = CopyRow(input, targetFields, not retain and scratch or nil)
        if retain then
            if listed then sample.targets[index] = target else sample.target = target end
        end
        if actor then
            local resolution, other = evidence:Link(category, actor, target, accept, source.sourceGUID ~= actor.guid)
            if probe then addon.SampleCombatMeter(probe, category, actor, source, entry, target, resolution, other) end
            Count(counts, resolution)
            retry = retry or resolution:match("%-secret$") ~= nil or resolution == "detail-restricted-table"
        end
    end
    return retry
end

local function MeterSources(result, sources, readSource, evidence, category, sampleLimit, accept, probe, priority, research)
    local counts, linkedActors = {}, {}
    result.sourceCount = #sources
    result.sources = {}
    if evidence then result.resolution = counts end
    local sourceScratch, targetScratch = { status = {} }, { status = {} }
    local retry, secondaryReads = false, 0
    sampleLimit = sampleLimit or 12
    for index = 1, (evidence or priority) and #sources or math.min(#sources, sampleLimit) do
        local retain = index <= sampleLimit
        local source = CopyRow(sources[index], retain and sourceFields or sourceKeyFields, not retain and sourceScratch or nil)
        local preferred = priority and (priority[source.sourceGUID] or source.isLocalPlayer == true)
        if preferred and not retain then
            retain = true
            source = CopyRow(sources[index], sourceFields)
        end
        local rowStatus = source.status.row
        if retain then
            if priority then source.sourceIndex = index end
            result.sources[#result.sources + 1] = source
        end
        if rowStatus == "readable" then
            local guid, creature = source.sourceGUID, source.sourceCreatureID
            if research and retain then Capture(source, "amountPerSecond", sources[index].amountPerSecond) end
            local actor
            if evidence then
                local why
                actor, why = evidence:Source(category, source)
                if why then Count(counts, why) end
                retry = retry or why == "source-guid-secret"
            end
            local canSample = retain and ((source.isLocalPlayer and (guid or creature))
                or (type(guid) == "string" and (guid:match("^Player%-") or guid:match("^Pet%-"))))
            local primary = preferred and (priority[guid] == 2 or source.isLocalPlayer == true)
            if actor or (canSample and (not research or (preferred and (primary or secondaryReads < 6)))) then
                if research and not primary then secondaryReads = secondaryReads + 1 end
                local detail = readSource(source, guid, creature)
                local spells = detail and detail.combatSpells
                local hasSpells, why = AccessibleTable(spells)
                source.status.spells = hasSpells and "readable" or why
                if hasSpells then
                    if retain then source.spellCount, source.spells = #spells, {} end
                    if actor and #spells == 0 then Count(counts, "no-spells") end
                    local previousLinks = counts.link
                    local spellLimit = preferred and 64 or 16
                    for spellIndex = 1, actor and #spells or math.min(#spells, spellLimit) do
                        local entry = spells[spellIndex]
                        local readable, reason = AccessibleTable(entry)
                        local sample
                        if retain and spellIndex <= spellLimit then
                            sample = CopyRow(entry, spellFields)
                            if research and readable then
                                Capture(sample, "amountPerSecond", entry.amountPerSecond)
                                Capture(sample, "isAvoidable", entry.isAvoidable)
                                Capture(sample, "isDeadly", entry.isDeadly)
                            end
                            source.spells[spellIndex] = sample
                        end
                        if readable then
                            local retryTarget = SpellTargets(entry, sample, actor, category, evidence, counts,
                                targetScratch, accept, probe, source, preferred and 32 or 4)
                            retry = retry or retryTarget
                        elseif actor then
                            Count(counts, "spell-" .. reason)
                            if probe then addon.SampleCombatMeter(probe, category, actor, source, {}, nil, "spell-" .. reason) end
                            retry = retry or Retryable(reason)
                        end
                    end
                    if actor and counts.link ~= previousLinks then linkedActors[actor] = true end
                elseif actor then
                    local reason = detail and why or source.status.detail
                    Count(counts, "spells-" .. reason)
                    if probe then addon.SampleCombatMeter(probe, category, actor, source, {}, nil, "spells-" .. reason) end
                    retry = retry or Retryable(reason)
                end
            elseif research and retain then
                if preferred then
                    source.status.detail = canSample and "probe-budget" or ("source-key-" .. source.status.sourceGUID)
                else
                    source.status.detail = "not-selected"
                end
            end
        elseif evidence then
            Count(counts, "source-row-" .. rowStatus)
            retry = retry or Retryable(rowStatus)
        end
    end
    return retry, linkedActors
end

local function BattlegroundMeter(categories, id, priority, research)
    local api, types = C_DamageMeter, Enum and Enum.DamageMeterType
    local selector = id or (Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current)
    if not api or not types or selector == nil then return end
    local read = id and api.GetCombatSessionFromID or api.GetCombatSessionFromType
    local readSource = id and api.GetCombatSessionSourceFromID or api.GetCombatSessionSourceFromType
    local snapshot = {}
    for _, category in ipairs(categories) do
        local kind = types[category]
        if type(kind) == "number" then
            local result = { status = {} }
            snapshot[category] = result
            local session = ReadResult(result, "session", read, selector, kind)
            if session then
                Capture(result, "duration", session.durationSeconds)
                Capture(result, "totalAmount", session.totalAmount)
                local readable, status = AccessibleTable(session.combatSources)
                result.status.sources = readable and "readable" or status
                if readable then
                    MeterSources(result, session.combatSources, function(source, guid, creature)
                        return ReadResult(source, "detail", readSource, selector, kind, guid, creature)
                    end, nil, category, research and 160 or 0, nil, nil, priority, research)
                end
            end
        end
    end
    return snapshot
end

local researchCategories = { "DamageDone", "Dps", "HealingDone", "Hps", "Absorbs", "Interrupts", "Dispels",
    "DamageTaken", "AvoidableDamageTaken", "Deaths", "EnemyDamageTaken" }
local statFields = { "pvpStatID", "pvpStatValue", "orderIndex", "name", "tooltip", "iconName" }
local statColumnFields = { "pvpStatID", "columnHeaderID", "orderIndex", "name", "tooltipTitle", "tooltip" }
local researchRoster, researchRosterIndex, researchRosterMatch
local researchRecaps, researchRecapMatch

local function CopyResearchList(parent, key, list, fields, limit)
    local readable, status = AccessibleTable(list)
    parent.status[key] = readable and "readable" or status
    if not readable then return end
    parent[key .. "Count"], parent[key] = #list, {}
    for index = 1, math.min(#list, limit) do parent[key][index] = CopyRow(list[index], fields) end
end

-- Only existing copied scalar values enter the comparison.
local function EqualSnapshot(first, second)
    if type(first) ~= type(second) then return false end
    if type(first) ~= "table" then return first == second end
    for key, value in pairs(first) do if not EqualSnapshot(value, second[key]) then return false end end
    for key in pairs(second) do if first[key] == nil then return false end end
    return true
end

local function ResearchScore(row, trace)
    local pvp = C_PvP
    Call(row, "scoreCount", GetNumBattlefieldScores)
    local snapshot = { status = { scoreCount = row.status.scoreCount }, count = row.scoreCount, roster = {} }
    local count = row.scoreCount
    if type(count) == "number" and count >= 0 and count == math.floor(count) then
        for index = 1, math.min(100, count) do
            local score = { status = {} }
            snapshot.roster[index] = score
            local raw = ReadResult(score, "row", pvp and pvp.GetScoreInfo, index)
            if raw then
                for _, key in ipairs(scoreFields) do Capture(score, key, raw[key]) end
                for _, key in ipairs(matchTotalFields) do Capture(score, key, raw[key]) end
                CopyResearchList(score, "stats", raw.stats, statFields, 32)
            end
        end
    end
    local columns = ReadResult(snapshot, "columnsAPI", pvp and pvp.GetMatchPVPStatColumns)
    if columns then CopyResearchList(snapshot, "columns", columns, statColumnFields, 32) end
    if researchRosterMatch == trace and EqualSnapshot(snapshot, researchRoster) then
        row.scoreSnapshotRef = researchRosterIndex
    else
        row.scoreSnapshot = snapshot
        researchRosterMatch, researchRoster, researchRosterIndex = trace, snapshot, #trace.rows + 1
    end
end

local function ResearchState(row)
    local pvp = C_PvP
    Call(row, "matchState", pvp and pvp.GetActiveMatchState)
    Call(row, "matchWinner", pvp and pvp.GetActiveMatchWinner)
    Call(row, "matchDuration", pvp and pvp.GetActiveMatchDuration)
    Call(row, "matchBracket", pvp and pvp.GetActiveMatchBracket)
    Call(row, "matchFactional", pvp and pvp.IsMatchFactional)
    Call(row, "combatLogRestricted", C_CombatLog and C_CombatLog.IsCombatLogRestricted)
    Capture(row, "legacyCombatLogReader", type(CombatLogGetCurrentEventInfo) == "function")
    local wallet = ReadResult(row, "honorWallet", C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, addon.characterHonorCurrencyID)
    if wallet then Capture(row, "honor", wallet.quantity) end
    Call(row, "lifetimeHK", GetPVPLifetimeStats)
end

local function ResearchDeathRecaps(parent, meter, trace, completed)
    if researchRecapMatch ~= trace then researchRecaps, researchRecapMatch = {}, trace end
    local deaths = meter and meter.Deaths
    if not deaths or not deaths.sources then return end
    local recaps = {}
    parent.deathRecaps = recaps
    for _, source in ipairs(deaths.sources) do
        local id = source.deathRecapID
        if type(id) == "number" and id > 0 and #recaps < 8 then
            local key = tostring(completed) .. ":" .. id
            if not researchRecaps[key] then
                researchRecaps[key] = true
                local recap = { id = id, sourceIndex = source.sourceIndex, status = {} }
                local api = C_DeathRecap
                Call(recap, "hasEvents", api and api.HasRecapEvents, id)
                local events = ReadResult(recap, "eventsAPI", api and api.GetRecapEvents, id)
                if events then CopyResearchList(recap, "events", events, recapFields, 32) end
                recaps[#recaps + 1] = recap
            end
        end
    end
end

local function ResearchSnapshot(phase, meter, archives, lifecycle)
    local trace = addon.BattlegroundResearchCurrent and addon.BattlegroundResearchCurrent()
    if not trace then return end
    local row = NewRow("BG_RESEARCH_SNAPSHOT")
    if row.instanceMapID ~= trace.map then
        if not lifecycle then return end
        row.observedInstanceMapID, row.instanceMapID = row.instanceMapID, trace.map
        row.phase = phase
        addon.AppendBattlegroundResearch(row, true)
        return
    end
    row.phase = phase
    Sample(row)
    ResearchState(row)
    ResearchScore(row, trace)
    row.pet = Unit("pet")
    local priority = {}
    for guid in pairs(bgMatch and bgMatch.priority or {}) do priority[guid] = true end
    if row.player.guid then priority[row.player.guid] = 2 end
    if row.pet.guid then priority[row.pet.guid] = 2 end
    if meter then
        row.current = BattlegroundMeter(researchCategories, nil, priority, true)
        row.status.current = row.current and "sampled" or "unavailable"
        ResearchDeathRecaps(row, row.current, trace, trace.complete == true)
    end
    if meter or archives then
        local api = C_DamageMeter
        local sessions = ReadResult(row, "sessionCatalog", api and api.GetAvailableCombatSessions)
        if sessions then CopyResearchList(row, "sessions", sessions, { "sessionID", "name", "durationSeconds" }, 80) end
        if archives and not trace.archivesCaptured and row.sessions then
            row.archives, trace.archivesCaptured = {}, true
            local first = math.max(1, #row.sessions - 7)
            row.omittedArchiveDetails = first - 1
            for index = first, #row.sessions do
                local id = row.sessions[index].sessionID
                if type(id) == "number" then
                    local function ReadArchive()
                        if addon.BattlegroundResearchCurrent() ~= trace or addon.BattlegroundMapID() ~= row.instanceMapID then return end
                        local entry = { id = id, uptime = GetTime(), meter = BattlegroundMeter(researchCategories, id, priority, true) }
                        ResearchDeathRecaps(entry, entry.meter, trace, true)
                        row.archives[#row.archives + 1] = entry
                    end
                    if C_Timer and C_Timer.After then C_Timer.After((index - first) * 0.2, ReadArchive) else ReadArchive() end
                end
            end
        end
    end
    addon.AppendBattlegroundResearch(row, true)
    return row
end

local function StartResearch(map, reload)
    if not addon.EnterBattlegroundResearch or not db then return end
    local trace = addon.EnterBattlegroundResearch(map, reload, db.session, GetServerTime())
    if not trace then return end
    local row = ResearchSnapshot(reload and "reload" or "entry", true, false)
    if row then
        row.registration = diagnosticRegistration
        row.build = diagnosticBuild
        row.preview = addon.PreviewRevision()
    end
end

local function EndResearch(reason, suspend)
    if not addon.BattlegroundResearchCurrent then return end
    if addon.BattlegroundResearchCurrent() then
        ResearchSnapshot(reason, false, false, true)
    end
    if suspend then addon.SuspendBattlegroundResearch() else addon.StopBattlegroundResearch(reason) end
end

local researchUnitAt, researchUnitTrace
local function ResearchUnit(unit, reason)
    local trace = addon.BattlegroundResearchCurrent and addon.BattlegroundResearchCurrent()
    if not trace then return end
    if researchUnitTrace ~= trace then researchUnitAt, researchUnitTrace = {}, trace end
    local now = GetTime()
    local force = reason == "target" or reason == "nameplate-added" or reason == "nameplate-removed" or reason == "combat-start"
    if not force and researchUnitAt[unit] and now - researchUnitAt[unit] < 0.25 then return end
    researchUnitAt[unit] = now
    local row = NewRow("BG_RESEARCH_UNIT")
    row.unit, row.reason, row.observed = unit, reason, Unit(unit)
    local sample = row.observed
    Call(sample, "dead", UnitIsDeadOrGhost, unit)
    Call(sample, "ghost", UnitIsGhost, unit)
    Call(sample, "feign", UnitIsFeignDeath, unit)
    Call(sample, "combat", UnitAffectingCombat, unit)
    Call(sample, "health", UnitHealth, unit)
    Call(sample, "maxHealth", UnitHealthMax, unit)
    Call(sample, "targetGUID", UnitGUID, unit .. "target")
    Call(sample, "race", UnitRace, unit)
    Call(sample, "sex", UnitSex, unit)
    local parts = {}
    for _, key in ipairs({ "guid", "name", "surname", "class", "opponent", "faction", "dead", "ghost", "feign", "combat", "targetGUID" }) do
        parts[#parts + 1] = tostring(sample[key] == nil and sample.status[key] or sample[key])
    end
    addon.BattlegroundResearchSample(row, "unit:" .. unit .. ":" .. reason, table.concat(parts, "\000"), 0.25)
end

local function ScopedMeterUpdate(window, signals, ended)
    return signals and signals.firstUptime and signals.uptime and ended
        and signals.firstUptime >= window.startedUptime and signals.uptime <= ended + 0.5
end

-- Only recover a duration-mismatched damage pair around an already confirmed
-- enemy. A nearby previous window or mixed Current slot invalidates it.
local function CorroboratedMeterPair(window, row, duration, selector, meterType, types, enemies, faction)
    if not enemies or not next(enemies) or not row.uptime or not window.startedUptime
        or type(duration) ~= "number" or duration <= 0 then return end
    if selector == 0 and (window.previousPending
        or (window.previousEnd and row.uptime - duration <= window.previousEnd + 0.5)) then return end
    if meterType ~= types.DamageTaken and meterType ~= types.DamageDone and meterType ~= types.EnemyDamageTaken then return end
    local updates, prefix = window.meterUpdates, selector .. ":"
    local signal = updates[prefix .. meterType]
    if not ScopedMeterUpdate(window, signal, row.uptime) then return end
    local peer
    for _, other in ipairs({ "DamageTaken", "DamageDone", "EnemyDamageTaken" }) do
        local kind = types[other]
        if kind and kind ~= meterType and ScopedMeterUpdate(window, updates[prefix .. kind], row.uptime) then
            peer = true
            break
        end
    end
    if not peer then return end
    return function(actor, target)
        local enemy, ally = actor, target
        if actor.player.faction == faction then enemy, ally = target, actor end
        local hostile = window.contacts[enemy.guid]
        local friendly = window.contacts[ally.guid]
        return enemies[enemy.guid] and hostile.firstSeen <= signal.uptime and friendly.firstSeen <= signal.uptime
            and hostile.lastSeen >= signal.firstUptime and friendly.lastSeen >= signal.firstUptime
    end
end

local function CaptureMeter(row, window, evidence, finalAttempt, enemies, faction, early, probe)
    local api = C_DamageMeter
    local types = Enum and Enum.DamageMeterType
    local current = Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current
    if not api or not types then
        row.status.meter = "unavailable"
        return
    end
    local sessionIDs = SessionIDs(row, api)
    if current ~= nil then Call(row, "meterCurrentDuration", api.GetSessionDurationSeconds, current) end
    local candidates = {}
    if window.baseline and sessionIDs then
        for candidate in pairs(sessionIDs) do
            if not window.baseline[candidate] then candidates[#candidates + 1] = candidate end
        end
    end
    table.sort(candidates)
    local id = #candidates == 1 and candidates[1] or nil
    row.newMeterSessionIDs = candidates
    row.meterSessionID = id
    row.meter, row.meterEvidence = nil, nil
    row.meterSelection = id and "new-archived" or "current-fallback"
    if evidence and window.previousPending then
        row.status.meterWindow = "previous-window-pending"
        evidence = nil
    end
    if #candidates > 1 or (window.archive and window.archive ~= id) then
        row.status.meter = "session-changed-or-ambiguous"
        return
    end
    window.archive = id
    local currentCount = window.currentUpdates.count or 0
    if not id and window.currentAtProbe and currentCount ~= window.currentAtProbe then
        row.status.meter = "current-changed"
        return
    end
    window.currentAtProbe = currentCount

    local selector = id or current
    local getter, sourceGetter = api.GetCombatSessionFromType, api.GetCombatSessionSourceFromType
    if id then getter, sourceGetter = api.GetCombatSessionFromID, api.GetCombatSessionSourceFromID end

    local scan, retry = {}, false
    local canQualify = evidence and window.baseline and sessionIDs
    if evidence and not window.baseline then row.status.meterWindow = "baseline-unreadable" end
    if evidence and not sessionIDs and finalAttempt then row.status.meterWindow = "session-list-unreadable" end
    local duration = row.uptime and window.startedUptime and row.uptime - window.startedUptime
    row.meter, row.meterEvidence = {}, {}
    for _, name in ipairs(meterCategories) do
        local meterType = types[name]
        local result = { status = {} }
        row.meter[name] = result
        if type(meterType) ~= "number" or selector == nil then
            result.status.session = "unavailable"
        else
            local session = ReadResult(result, "session", getter, selector, meterType)
            local sources
            if session then
                Capture(result, "duration", session.durationSeconds)
                Capture(result, "totalAmount", session.totalAmount)
                local readable, reason = AccessibleTable(session.combatSources)
                result.status.sources = readable and "readable" or reason
                if readable then sources = session.combatSources end
            end
            local status, accept
            if canQualify and name ~= "Deaths" then
                if not sources then
                    status = "sources-unreadable"
                    retry = retry or Retryable(result.status.sources or result.status.session)
                elseif not window.meterUpdates[(id or 0) .. ":" .. meterType] then
                    status, retry = "no-matching-update", true
                elseif not id and window.previousEnd and row.uptime and type(result.duration) == "number"
                    and row.uptime - result.duration <= window.previousEnd then
                    status = "current-overlaps-previous-window"
                elseif not duration or type(result.duration) ~= "number" or result.duration <= 0
                    or math.abs(result.duration - duration) > 2 then
                    accept = CorroboratedMeterPair(window, row, result.duration, id or 0, meterType, types, enemies, faction)
                    status = accept and "eligible-corroborated" or "duration-mismatch"
                    retry = retry or type(result.duration) ~= "number"
                else
                    status = "eligible"
                end
                row.meterEvidence[name] = status
            end
            if sources then scan[#scan + 1] = { name, meterType, result, sources, status == "eligible" or accept ~= nil, accept } end
        end
    end
    -- Wait once for late category updates or restricted tables before fetching
    -- source details. If details themselves are restricted, retry at most once.
    if evidence and not finalAttempt and not early and (retry or not sessionIDs) then return true end
    local linked = {}
    for _, entry in ipairs(scan) do
        local name, meterType, result, sources, eligible, accept = unpack(entry)
        local retrySource, actors = MeterSources(result, sources, function(source, guid, creature)
            return ReadResult(source, "detail", sourceGetter, selector, meterType, guid, creature)
        end, eligible and evidence, name, nil, accept, eligible and probe, window.bgPriority)
        retry = retry or retrySource
        if eligible then linked[name] = actors end
    end
    local sourceTotals, outgoing
    if canQualify then
        local done, taken, received = types.DamageDone, types.EnemyDamageTaken, types.DamageTaken
        local prefix = (id or 0) .. ":"
        if done and taken then
            local context = window.context
            local victims = addon.MeterSegmentVictims(context.record and context.record.battle, context.segment)
            sourceTotals, outgoing = addon.MatchMeterSourceTotals(evidence, row, victims, window.startedUptime, window.previousEnd,
                window.meterUpdates[prefix .. done], window.meterUpdates[prefix .. taken],
                { previous = window.previousMeter, receivedUpdate = received and window.meterUpdates[prefix .. received],
                    auraTargets = addon.MeterSegmentAuraTargets(context.record and context.record.battle, context.segment, context.self) })
            evidence:ApplySourceTotalLinks(sourceTotals)
        end
    end
    row.status.meter = "sampled"
    return evidence and not finalAttempt and retry, linked, sourceTotals, outgoing
end

local handlers = {}

local function RememberOwner(window, pet, owner)
    if type(pet) ~= "string" or not pet:match("^Pet%-.+") then return end
    local owners = window.petOwners[pet]
    if not owners then
        owners = {}
        window.petOwners[pet] = owners
        window.petCount = window.petCount + 1
        if window.petCount <= 32 then window.petSamples[pet] = owners end
    end
    owners[owner] = true
end

local function ReadIdentity(fn, ...)
    if type(fn) ~= "function" then return nil, "unavailable" end
    local ok, value = pcall(fn, ...)
    if not ok then return nil, "error" end
    return Value(value)
end

local function ReadPetOwner(unit, pet, probe)
    local before, beforeStatus = ReadIdentity(UnitGUID, unit)
    probe.petBefore = before and (before == pet and "matched" or "mismatch") or beforeStatus
    if before ~= pet then return end
    local owner, status = ReadIdentity(UnitOwnerGUID, unit)
    probe.ownerGUID = status
    local after, afterStatus = ReadIdentity(UnitGUID, unit)
    probe.petAfter = after and (after == pet and "matched" or "mismatch") or afterStatus
    if after ~= pet then return end
    if type(owner) == "string" and owner:match("^Player%-.+") then return owner end
    if owner then probe.ownerGUID = "non-player-or-invalid" end
end

local function CheckOwner(ownerUnit, owner, petUnit, pet)
    local owners = combat.petOwners[pet]
    if (owners and owners[owner]) or type(UnitIsOwnerOrControllerOfUnit) ~= "function" then return end
    if ReadIdentity(UnitGUID, ownerUnit) ~= owner or ReadIdentity(UnitGUID, petUnit) ~= pet then return end
    combat.petChecks = combat.petChecks + 1
    local ok, controls = pcall(UnitIsOwnerOrControllerOfUnit, ownerUnit, petUnit)
    if not ok then
        Count(combat.petSignals, "error")
    else
        local verdict, status = Value(controls)
        Count(combat.petSignals, status)
        if verdict == true and ReadIdentity(UnitGUID, ownerUnit) == owner and ReadIdentity(UnitGUID, petUnit) == pet then
            RememberOwner(combat, pet, owner)
        end
    end
end

local function ObserveEarly(unit)
    if not addon.RecordingPvPOrigin or addon.RecordingPvPOrigin() ~= "world"
        or Value(InCombatLockdown and InCombatLockdown()) ~= false
        or ReadIdentity(UnitIsPVP, unit) ~= true then return end
    local now = Value(GetTime())
    if not now then return end
    local guid = ReadIdentity(UnitGUID, unit)
    if type(guid) ~= "string" or not guid:match("^Player%-.+") then return end
    for index = #earlyContacts, 1, -1 do
        local prior = earlyContacts[index]
        if now - prior.uptime >= 0.2 then break end
        if prior.guid == guid then return end
    end
    local sample = Unit(unit)
    if sample.guid ~= guid then return end
    Call(sample, "targetGUID", UnitGUID, unit .. "target")
    Call(sample, "inCombat", UnitAffectingCombat, unit)
    Call(sample, "dead", UnitIsDeadOrGhost, unit)
    Call(sample, "feign", UnitIsFeignDeath, unit)
    Call(sample, "pvp", UnitIsPVP, unit)
    Capture(sample, "race", Call(sample, "raceName", UnitRace, unit))
    Call(sample, "sex", UnitSex, unit)
    if ReadIdentity(UnitGUID, unit) ~= guid then return end
    sample.uptime = now
    if #earlyContacts == 32 then table.remove(earlyContacts, 1) end
    earlyContacts[#earlyContacts + 1] = sample
end

local function Observe(unit, reason, expectedGUID, observer, observerGUID)
    if type(unit) ~= "string" then return end
    if not expectedGUID then ResearchUnit(unit, reason) end
    if not combat then
        if reason ~= "nameplate-removed" and reason ~= "pet" then ObserveEarly(unit) end
        return
    end
    local isPlayer = ReadIdentity(UnitIsPlayer, unit)
    local guid, status = ReadIdentity(UnitGUID, unit)
    if expectedGUID and (guid ~= expectedGUID or isPlayer ~= true) then return end
    local oldPlayer, oldPet = combat.playerTokens[unit], combat.petTokens[unit]
    combat.playerTokens[unit], combat.petTokens[unit] = nil, nil
    if isPlayer == false then
        if type(guid) == "string" and guid:match("^Pet%-.+") then
            combat.petTokens[unit] = guid
            if oldPet ~= guid then
                local probe = {}
                local owner = ReadPetOwner(unit, guid, probe)
                if owner then RememberOwner(combat, guid, owner) end
                Count(combat.petSignals, "unit-owner-" .. (probe.ownerGUID or probe.petBefore))
                for ownerUnit, owner in pairs(combat.playerTokens) do CheckOwner(ownerUnit, owner, unit, guid) end
            end
        end
        return
    end
    if type(guid) ~= "string" or not guid:match("^Player%-.+") then
        if isPlayer or status == "secret" then
            local key = reason .. ":" .. status
            combat.unresolved[key] = (combat.unresolved[key] or 0) + 1
        end
        return
    end
    combat.playerTokens[unit] = guid
    if oldPlayer ~= guid then
        for petUnit, pet in pairs(combat.petTokens) do CheckOwner(unit, guid, petUnit, pet) end
    end
    local contact = combat.contacts[guid]
    if not contact then
        contact = {}
        combat.contacts[guid] = contact
        combat.contactCount = combat.contactCount + 1
        if combat.contactCount <= 32 then
            contact.changes, contact.signals = {}, {}
            combat.contactSamples[guid] = contact
        end
    end

    if contact.signals then Count(contact.signals, reason) end
    local now = Value(GetTime())
    if not now then return end
    contact.firstSeen = contact.firstSeen or now
    contact.lastSeen = now
    -- Flags can fire repeatedly. Keep meaningful changes and the latest sample.
    if reason == "flags" and now and contact.lastSample
        and now - contact.lastSample < 0.2 then return end
    contact.lastSample = now
    local unitState = Unit(unit)
    if unitState.guid ~= guid then return end
    if unitState.level then contact.level = unitState.level end
    unitState.uptime, unitState.token, unitState.reason = now, unit, reason
    Call(unitState, "targetGUID", UnitGUID, unit .. "target")
    local pet = PetToken(unit)
    if pet then
        Call(unitState, "petGUID", UnitGUID, pet)
        RememberOwner(combat, unitState.petGUID, guid)
    end
    Call(unitState, "inCombat", UnitAffectingCombat, unit)
    Call(unitState, "dead", UnitIsDeadOrGhost, unit)
    Call(unitState, "feign", UnitIsFeignDeath, unit)
    Call(unitState, "pvp", UnitIsPVP, unit)
    Capture(unitState, "race", Call(unitState, "raceName", UnitRace, unit))
    Call(unitState, "sex", UnitSex, unit)

    if Value(UnitGUID(unit)) ~= guid or (observer and (ReadIdentity(UnitGUID, observer) ~= observerGUID
        or ReadIdentity(UnitGUID, observer .. "target") ~= guid)) then return end
    if type(unitState.dead) == "boolean" and (not unitState.dead or unitState.feign == false) then
        local life = contact.life or {}
        if not life[#life] or life[#life].dead ~= unitState.dead then
            life[#life + 1] = { dead = unitState.dead, uptime = now, time = Value(GetServerTime()), source = reason }
            contact.life = life
        end
    end
    local previous = contact.latest
    contact.initial = contact.initial or unitState
    contact.latest = unitState
    if combat.primary and not combat.areaChanged and (not previous or previous.dead ~= unitState.dead
        or previous.inCombat ~= unitState.inCombat or previous.feign ~= unitState.feign
        or previous.status.dead ~= unitState.status.dead or previous.status.inCombat ~= unitState.status.inCombat
        or previous.status.feign ~= unitState.status.feign) then
        addon.ObserveCombatState(combat.primary, unitState)
    end
    if contact.changes and previous and (previous.targetGUID ~= unitState.targetGUID or previous.petGUID ~= unitState.petGUID
        or previous.dead ~= unitState.dead or previous.inCombat ~= unitState.inCombat
        or previous.pvp ~= unitState.pvp or previous.name ~= unitState.name
        or previous.status.targetGUID ~= unitState.status.targetGUID) then
        if #contact.changes < 8 then
            contact.changes[#contact.changes + 1] = previous
        else
            contact.changeOverflow = (contact.changeOverflow or 0) + 1
        end
    end
    local target = unitState.targetGUID
    if not expectedGUID and combat.startInstanceType == "none" and not combat.areaChanged
        and reason ~= "nameplate-removed" and unitState.opponent == true and unitState.dead == false
        and unitState.inCombat == true and type(target) == "string" and target:match("^Player%-.+")
        and target ~= combat.startRow.player.guid and target ~= guid then
        local known = combat.contacts[target]
        if known and known.latest and now - known.latest.uptime < 0.25 then return end
        local attempts = combat.focusReads
        if attempts[target] and now - attempts[target] < 0.25 then return end
        if not addon.WorldInterventionWindow or not addon.WorldInterventionWindow(guid, addon.EncounterContext(), combat.startedUptime) then return end
        if not attempts[target] then
            if combat.focusReadCount == 16 then return end
            combat.focusReadCount = combat.focusReadCount + 1
        end
        attempts[target] = now
        local token = addon.WorldPlayerToken(target, unit .. "target")
        if token and ReadIdentity(UnitGUID, unit) == guid and ReadIdentity(UnitGUID, unit .. "target") == target then
            Observe(token, "opponent-target", target, unit, guid)
        end
    end
end

local function ObserveGroup(row, reason)
    local prefix = row.inRaid and "raid" or "party"
    local count = (row.inRaid and row.groupSize or row.subgroupSize)
    if type(count) ~= "number" then return end
    for index = 1, count do Observe(prefix .. index, reason) end
end

local function ObserveCurrent(row, reason)
    Observe("player", reason)
    ObserveGroup(row, reason)
    Observe("target", reason)
    Observe("mouseover", reason)
    for token in pairs(plateTokens) do Observe(token, reason) end
end

function handlers.PLAYER_REGEN_DISABLED()
    passive = nil
    local previous = settling and { start = settling.startRow, finish = settling.endRow,
        window = settling.worldWindow, previousEnd = settling.previousEnd }
    local previousPending = settling ~= nil
    settling = nil
    combatSequence = combatSequence + 1
    local row = Add("COMBAT_START")
    Sample(row)
    CopyGroup(row)
    local world = addon.WorldCombatWindow and addon.WorldCombatWindow(row.uptime)
    local place = world and world.began == world.localStart and world.place
        or (addon.RecordingPvPOrigin() and addon.EncounterContext())
    if place and place.zone == row.zone then
        row.mapID, row.x, row.y = place.mapID, place.x, place.y
    end
    local baseline = C_DamageMeter and SessionIDs(row, C_DamageMeter)
    local prior = lastMeterSnapshot
    lastMeterSnapshot = nil
    combat = {
        baseline = baseline, contacts = {}, contactSamples = {}, unresolved = {}, previousPending = previousPending,
        startedAt = row.time, startedUptime = row.uptime, startInstanceType = row.instanceType, previousEnd = lastCombatEnd,
        startInstanceMapID = row.instanceMapID,
        previousMeter = prior and row.mapID and prior.mapID == row.mapID and prior.row or nil,
        earlyContacts = earlyContacts,
        auraUpdates = {}, auraSignals = {}, currentUpdates = {},
        petOwners = {}, petSamples = {}, petCount = 0, petChecks = 0, petSignals = {},
        playerTokens = {}, petTokens = {}, contactCount = 0, focusReads = {}, focusReadCount = 0,
        meterUpdates = {}, meterUpdateCount = 0,
        groupChanges = {}, groupChangeCount = 0, restrictedKills = 0,
        startRow = row, superseded = previous,
    }
    if row.instanceType == "pvp" then
        row.pet = Unit("pet")
        local priority = {}
        if row.player.guid then priority[row.player.guid] = true end
        if row.pet.guid then priority[row.pet.guid] = true end
        combat.bgPriority = priority
        row.bgMeterBaseline = BattlegroundMeter({ "DamageDone", "DamageTaken", "EnemyDamageTaken" }, nil, priority)
        if bgMatch then bgMatch.archiveBaseline = bgMatch.archiveBaseline or baseline end
    end
    earlyContacts = {}
    if addon.NewCombatDiagnostics and addon.RecordingPvPOrigin() then
        combat.primary = addon.NewCombatDiagnostics(row.uptime, row.time, diagnosticBuild, diagnosticRegistration)
        if world then addon.BindCombatDiagnostics(world, combat.primary) end
    end
    ObserveCurrent(row, "combat-start")
    ResearchSnapshot("window-start", true, false)
end

local function CombatRestricted(row)
    if Value(InCombatLockdown and InCombatLockdown()) ~= false then return true end
    local api = C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState
    local combatType = Enum and Enum.AddOnRestrictionType and Enum.AddOnRestrictionType.Combat
    local inactive = Enum and Enum.AddOnRestrictionState and Enum.AddOnRestrictionState.Inactive
    if type(api) ~= "function" or combatType == nil or inactive == nil then return false end
    Call(row, "meterCombatRestriction", api, combatType)
    return row.meterCombatRestriction ~= inactive
end

local function BeginPassiveMeter(window, row, finished, evidence, reached)
    if not addon.WorldCanObserveMeter(window) then return end
    local ids = {}
    for entry in pairs(reached) do ids[entry.guid] = true end
    local categories = {}
    local types = Enum.DamageMeterType
    for name, totals in pairs(evidence.damage) do
        local pairsInBattle = {}
        for key, pair in pairs(totals) do
            if ids[pair.actorID] and ids[pair.targetID] then pairsInBattle[key] = pair end
        end
        if next(pairsInBattle) then
            categories[types[name]] = { name = name, totals = pairsInBattle, duration = row.meter[name].duration }
        end
    end
    if next(categories) then
        passive = { window = window, session = row.meterSessionID or 0, contacts = finished.contacts,
            owners = finished.petOwners, faction = row.player.faction, categories = categories }
        addon.WorldMeterObservation(window, "baseline-ready")
    else
        addon.WorldMeterObservation(window, "no-comparable-baseline")
    end
end

local function ReadPassiveMeter(watch, dirty)
    if passive ~= watch or combat or settling or not addon.WorldCanObserveMeter(watch.window) then return end
    local row = Add("POST_COMBAT_METER_UPDATE")
    Call(row, "playerDead", UnitIsDeadOrGhost, "player")
    Call(row, "playerGhost", UnitIsGhost, "player")
    row.meterSessionID = watch.session
    row.categories = {}
    local function Observe(status, signal, category, increase)
        if watch.window.combatDiagnostic then
            addon.RecordCombatMeterFollowup(watch.window.combatDiagnostic, row, signal, category, increase)
        end
        addon.WorldMeterObservation(watch.window, status, signal and signal.actorID, signal and signal.targetID)
    end
    if CombatRestricted(row) then
        row.status.meter = "restricted"
        Observe("restricted")
        return
    end

    local api = C_DamageMeter
    if not api then return end
    local getter, sourceGetter, selector = api.GetCombatSessionFromID, api.GetCombatSessionSourceFromID, watch.session
    if selector == 0 then
        getter, sourceGetter = api.GetCombatSessionFromType, api.GetCombatSessionSourceFromType
        selector = Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current
        if selector == nil then return end
    else
        local ids = SessionIDs(row, api)
        if not ids or not ids[selector] then
            row.status.meter = "archive-unavailable"
            Observe("archive-unavailable")
            passive = nil
            return
        end
    end

    local signal, signalCategory, signalIncrease
    local verdict = "unchanged"
    for kind in pairs(dirty) do
        local baseline = watch.categories[kind]
        local result = { status = {} }
        local session = ReadResult(result, "session", getter, selector, kind)
        if not session then
            result.status.delta = result.status.session
        else
            local duration = Value(session.durationSeconds)
            local sources = session.combatSources
            local readable, reason = AccessibleTable(sources)
            if type(duration) ~= "number" or duration < baseline.duration then
                result.status.delta = "duration-unverified"
            elseif not readable then
                result.status.delta = reason
            else
                local evidence = addon.NewMeterParticipantEvidence(watch.contacts, watch.owners, watch.faction)
                MeterSources(result, sources, function(source, guid, creature)
                    return ReadResult(source, "detail", sourceGetter, selector, kind, guid, creature)
                end, evidence, baseline.name, 0)
                local totals = evidence.damage[baseline.name] or {}
                local trustworthy, changed, increase = true, nil, nil
                for key, previous in pairs(baseline.totals) do
                    local current = totals[key]
                    if not current or current.amount < previous.amount then
                        trustworthy = false
                        break
                    elseif current.amount > previous.amount then
                        changed = current
                        increase = current.amount - previous.amount
                    end
                end
                if trustworthy then
                    baseline.duration = duration
                    for key in pairs(baseline.totals) do baseline.totals[key] = totals[key] end
                    if changed then signal, signalCategory, signalIncrease = changed, baseline.name, increase end
                    result.status.delta = changed and "linked-increase" or "unchanged"
                else
                    result.status.delta = "baseline-not-comparable"
                end
            end
        end
        row.categories[baseline.name] = result.status.delta
        if result.status.delta ~= "unchanged" then verdict = result.status.delta end
    end
    row.status.meter = signal and "linked-increase" or verdict
    Observe(row.status.meter, signal, signalCategory, signalIncrease)
end

local function QueuePassiveMeter(kind, id)
    local watch = passive
    if not watch or id ~= watch.session or not watch.categories[kind] or not C_Timer or not C_Timer.After
        or not addon.WorldCanObserveMeter(watch.window) then return end
    if watch.dirty then
        watch.dirty[kind] = true
        return
    end
    watch.dirty = { [kind] = true }
    local now = GetTime()
    local delay = math.max(0.4, (watch.nextRead or now) - now)
    C_Timer.After(delay, function()
        local dirty = watch.dirty
        watch.dirty = nil
        watch.nextRead = GetTime() + 1
        ReadPassiveMeter(watch, dirty)
    end)
end

function handlers.PLAYER_REGEN_ENABLED()
    if not combat then return end
    local row = Add("COMBAT_END")
    ResearchSnapshot("window-end", false, false)
    Sample(row)
    if row.instanceType == "pvp" then row.pet = Unit("pet") end
    CopyGroup(row)
    ObserveCurrent(row, "combat-end")
    local finished = combat
    finished.endRow = row
    lastCombatEnd = row.uptime
    if addon.WorldCombatWindow then
        finished.worldWindow = addon.WorldCombatWindow(finished.startedUptime)
        addon.SnapshotWorldContacts(finished.worldWindow, finished.contacts,
            not finished.areaChanged and finished.earlyContacts or false)
    end
    if finished.primary then
        if not finished.areaChanged then addon.EndCombatDiagnostics(finished.primary, "combat-end") end
        addon.BindCombatDiagnostics(finished.worldWindow, finished.primary)
    end
    combat, settling = nil, finished
    row.pvpReasons = finished.reasons
    row.contacts, row.unresolvedContacts = {}, finished.unresolved
    for guid, contact in pairs(finished.contactSamples) do
        row.contacts[guid] = { firstSeen = contact.firstSeen, lastSeen = contact.lastSeen, latest = contact.latest, initial = contact.initial,
            changes = contact.changes, changeOverflow = contact.changeOverflow, signals = contact.signals }
    end
    row.contactCount, row.contactOverflow = finished.contactCount, math.max(0, finished.contactCount - 32)
    row.groupChanges, row.groupChangeCount = finished.groupChanges, finished.groupChangeCount
    row.meterCurrentUpdates = finished.currentUpdates
    row.auraUpdates, row.auraSignals = finished.auraUpdates, finished.auraSignals
    row.petOwners, row.petChecks, row.petSignals = finished.petSamples, finished.petChecks, finished.petSignals
    row.petOwnerCount = finished.petCount
    row.restrictedPartyKills = finished.restrictedKills
    local rows = db.rows
    local function AttachReport()
        row.pvpReasons = finished.reasons
        if finished.primary then
            finished.primary.window.meterStatus = row.status.meter
            finished.primary.window.meterWindow = row.status.meterWindow
            finished.primary.window.meterInterruption = row.status.meterInterruption
        end
        if finished.worldWindow and addon.ReportMeterSnapshot then
            finished.worldWindow.segment.reportMeter = addon.ReportMeterSnapshot(row)
        end
    end
    AttachReport()
    local function ReadMeter(finalAttempt)
        if rows ~= db.rows then return end
        local sameWindow = settling == finished
        row.meterUpdateCount = finished.meterUpdateCount
        row.meterReset, row.areaChanged = finished.meterReset, finished.areaChanged
        if not sameWindow or finished.areaChanged or finished.meterReset then
            if sameWindow then settling = nil end
            row.status.meter = "interrupted"
            row.status.meterInterruption = finished.areaChanged and "area-changed"
                or finished.meterReset and "meter-reset" or "superseded"
            AttachReport()
            return
        end
        row.meterAttempts = (row.meterAttempts or 0) + 1
        if CombatRestricted(row) then
            row.meterRestrictionWaits = (row.meterRestrictionWaits or 0) + 1
            if not finalAttempt then
                C_Timer.After(1, function() ReadMeter(true) end)
            else
                settling = nil
                row.status.meter = "combat-restricted"
                AttachReport()
            end
            return
        end

        local context, anchors, faction, enemies
        if addon.WorldMeterContext and row.instanceType == finished.startInstanceType then
            context, anchors, faction, enemies = addon.WorldMeterContext(finished.worldWindow, row)
        end
        if finished.context and context ~= finished.context then
            settling = nil
            row.status.meter = "journal-context-changed"
            AttachReport()
            return
        end
        finished.context = context
        if finished.bgPriority and context and context.record then
            for guid in pairs(anchors) do
                if guid:match("^Player%-.+") then
                    finished.bgPriority[guid] = true
                    if bgMatch then
                        bgMatch.priority = bgMatch.priority or {}
                        bgMatch.priority[guid] = true
                    end
                end
            end
        end
        if not context and not row.status.meterWindow then row.status.meterWindow = "no-eligible-world-record" end
        local evidence = context and addon.NewMeterParticipantEvidence(finished.contacts, finished.petOwners, faction, context.self)
        local early = context and not context.record
        local probe = finished.primary and evidence and addon.NewCombatMeterProbe()
        local retry, linked, sourceTotals, outgoing = CaptureMeter(row, finished, evidence, finalAttempt, enemies, faction, early, probe)
        local additions, reached, links
        if evidence and linked and (next(linked) or (sourceTotals and #sourceTotals > 0)) then
            additions, reached = evidence:Connected(anchors)
            links = evidence:HostileLinks(reached)
        end
        -- Commit usable evidence before the next combat can replace Current.
        -- A read with incomplete details still gets the existing bounded retry.
        if retry and (not early or not links or #links == 0) then
            C_Timer.After(1, function() ReadMeter(true) end)
            return
        end
        settling = nil
        -- A superseded or interrupted attempt leaves only the existing status summary.
        if probe then addon.CommitCombatMeterProbe(finished.primary, probe, row.meterSessionID, row.meterSelection) end

        row.meterUpdates = {}
        local types = Enum and Enum.DamageMeterType
        for _, name in ipairs(meterCategories) do
            local kind = types and types[name]
            if type(kind) == "number" then
                local current = "0:" .. kind
                local archived = (row.meterSessionID or 0) .. ":" .. kind
                row.meterUpdates[current], row.meterUpdates[archived] = finished.meterUpdates[current], finished.meterUpdates[archived]
            end
        end
        if additions then
            for name, actors in pairs(linked) do
                local counts = row.meter[name].resolution
                for actor in pairs(actors) do
                    Count(counts, reached[actor] and "source-connected" or "source-disconnected")
                end
            end
            addon.ApplyWorldMeterEvidence(context, additions, faction, row, links, finished.contacts, probe,
                evidence:ContributionLinks(reached), evidence.localNpcDamage, sourceTotals, outgoing)
            addon.SnapshotWorldContacts(context, finished.contacts, finished.earlyContacts)
            BeginPassiveMeter(context, row, finished, evidence, reached)
        end
        if context then
            local hadRecord = context.record ~= nil
            addon.ResolveStagedWorldKills(context, finished.contacts)
            if not hadRecord and context.record then
                addon.SnapshotWorldContacts(context, finished.contacts, finished.earlyContacts)
            end
            if not context.record and not row.status.meterWindow then row.status.meterWindow = "no-linked-pvp" end
        end
        AttachReport()
        if row.status.meter == "sampled" and finished.startRow.mapID then
            lastMeterSnapshot = { row = row, mapID = finished.startRow.mapID }
        end
        ResearchSnapshot("window-settled", true, false)
        local predecessor = finished.superseded
        if predecessor and not finished.hadPartyKill and (not context or not context.record) and addon.ReconcileSupersededMeter then
            addon.ReconcileSupersededMeter(predecessor.window, predecessor.start, predecessor.finish,
                finished.startRow, row, predecessor.previousEnd)
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.5, function() ReadMeter(false) end) else ReadMeter(true) end
end

function handlers.PLAYER_TARGET_CHANGED() Observe("target", "target") end
function handlers.UPDATE_MOUSEOVER_UNIT() Observe("mouseover", "mouseover") end

function handlers.NAME_PLATE_UNIT_ADDED(unit)
    unit = Value(unit)
    if type(unit) ~= "string" then return end
    plateTokens[unit] = true
    Observe(unit, "nameplate-added")
end

function handlers.NAME_PLATE_UNIT_REMOVED(unit)
    unit = Value(unit)
    if type(unit) ~= "string" then return end
    Observe(unit, "nameplate-removed")
    plateTokens[unit] = nil
    if combat then combat.playerTokens[unit], combat.petTokens[unit] = nil, nil end
end

local function IsTracked(unit)
    return type(unit) == "string" and (plateTokens[unit] or unit == "target" or unit == "mouseover"
        or unit == "player" or unit:match("^party%d+$") or unit:match("^raid%d+$"))
end

local function DiagnosticUnit(unit)
    if not combat or not combat.primary or combat.areaChanged then return end
    unit = Value(unit)
    if IsTracked(unit) then return combat.primary, unit end
end

if addon.CombatCastDiagnosticsEvents then
    function handlers.UNIT_COMBAT(unit, effect, flag, amount, school)
        local capture, token = DiagnosticUnit(unit)
        if capture then addon.ObserveCombatFeedback(capture, token, effect, flag, amount, school) end
        if addon.BattlegroundResearchCurrent and addon.BattlegroundResearchCurrent() and IsTracked(Value(unit)) then
            local row = NewRow("BG_RESEARCH_UNIT_COMBAT")
            Capture(row, "unit", unit)
            Capture(row, "effect", effect)
            Capture(row, "flag", flag)
            Capture(row, "amount", amount)
            Capture(row, "school", school)
            local key = "combat:" .. row.unit .. ":" .. tostring(row.effect)
            local stamp = tostring(row.amount or row.status.amount) .. ":" .. tostring(row.flag) .. ":" .. tostring(row.school)
            addon.BattlegroundResearchSample(row, key, stamp, 0.2)
        end
    end
    for name in addon.CombatCastDiagnosticsEvents() do
        local event = name
        handlers[event] = function(unit, castGUID, spellID, interruptedBy)
            local capture, token = DiagnosticUnit(unit)
            if capture then addon.ObserveCombatCast(capture, event, token, castGUID, spellID, interruptedBy) end
            token = Value(unit)
            if addon.BattlegroundResearchCurrent and addon.BattlegroundResearchCurrent()
                and (token == "player" or token == "pet" or IsTracked(token)) then
                local row = NewRow("BG_RESEARCH_CAST")
                row.event, row.unit = event, token
                Capture(row, "castGUID", castGUID)
                Capture(row, "spellID", spellID)
                Capture(row, "interruptedBy", interruptedBy)
                local stamp = tostring(row.castGUID or row.status.castGUID) .. ":" .. tostring(row.spellID or row.status.spellID)
                addon.BattlegroundResearchSample(row, "cast:" .. token .. ":" .. event, stamp, 0.2)
            end
        end
    end
end

local auraFields = { "auraInstanceID", "spellId", "sourceUnit", "isHelpful", "isHarmful" }

function handlers.UNIT_AURA(unit, update)
    local capture, token = DiagnosticUnit(unit)
    if capture then addon.ObserveCombatAuras(capture, token, update) end
    unit = Value(unit)
    if not combat or combat.startInstanceType ~= "none" or not IsTracked(unit) then return end
    local stats = combat.auraSignals
    stats.count = (stats.count or 0) + 1
    local readable, reason = AccessibleTable(update)
    if not readable then
        stats[reason] = (stats[reason] or 0) + 1
        return
    end
    if Value(update.isFullUpdate) == true then
        stats.full = (stats.full or 0) + 1
        return
    end
    local auras = update.addedAuras
    readable, reason = AccessibleTable(auras)
    if not readable then
        stats["added:" .. reason] = (stats["added:" .. reason] or 0) + 1
        return
    end
    local observedTarget
    local rows = combat.auraUpdates
    local count = math.min(#auras, 20 - #rows)
    stats.omitted = (stats.omitted or 0) + (#auras - count)
    for index = 1, count do
        local aura = CopyRow(auras[index], auraFields)
        aura.uptime = Value(GetTime())
        aura.token = unit
        Call(aura, "targetGUID", UnitGUID, unit)
        if aura.isHarmful == true and not observedTarget then
            observedTarget = true
            Observe(unit, "aura-target")
        end
        if type(aura.sourceUnit) == "string" then
            if aura.isHarmful == true and IsTracked(aura.sourceUnit) and aura.sourceUnit ~= unit then
                Observe(aura.sourceUnit, "harmful-aura")
            end
            Call(aura, "sourceGUID", UnitGUID, aura.sourceUnit)
            if type(aura.sourceGUID) == "string" and aura.sourceGUID:match("^Pet%-.+") then Observe(aura.sourceUnit, "aura-source") end
        end
        rows[#rows + 1] = aura
    end
end

function handlers.UNIT_FLAGS(unit)
    unit = Value(unit)
    if IsTracked(unit) then Observe(unit, "flags") end
end

function handlers.UNIT_TARGET(unit)
    unit = Value(unit)
    if IsTracked(unit) then Observe(unit, "unit-target") end
end

function handlers.UNIT_PET(unit)
    unit = Value(unit)
    if combat and IsTracked(unit) then Observe(unit, "pet") end
end

function handlers.GROUP_ROSTER_UPDATE()
    if not combat then return end
    combat.groupChangeCount = combat.groupChangeCount + 1
    local row = { status = {}, uptime = Value(GetTime()) }
    CopyGroup(row)
    ObserveGroup(row, "group")
    if #combat.groupChanges < 6 then combat.groupChanges[#combat.groupChanges + 1] = row end
end

local function ResearchMeterSignal(event, kind, id)
    local trace = addon.BattlegroundResearchCurrent and addon.BattlegroundResearchCurrent()
    if not trace then return end
    local row = NewRow("BG_RESEARCH_METER_SIGNAL")
    row.event = event
    Capture(row, "meterType", kind)
    Capture(row, "meterSessionID", id)
    local key = event .. ":" .. tostring(row.meterType) .. ":" .. tostring(row.meterSessionID)
    addon.BattlegroundResearchSample(row, key, tostring(row.uptime), 1)
end

function handlers.DAMAGE_METER_COMBAT_SESSION_UPDATED(meterType, sessionID)
    ResearchMeterSignal("session-updated", meterType, sessionID)
    local window = combat or settling
    if window then window.meterUpdateCount = window.meterUpdateCount + 1 end
    local id, kind = Value(sessionID), Value(meterType)
    if type(id) ~= "number" or type(kind) ~= "number" then return end
    if not window then
        QueuePassiveMeter(kind, id)
        return
    end
    local key = id .. ":" .. kind
    local signal = window.meterUpdates[key]
    if not signal then
        signal = { sessionID = id, meterType = kind, count = 0 }
        window.meterUpdates[key] = signal
    end
    signal.count = signal.count + 1
    signal.uptime = Value(GetTime())
    signal.firstUptime = signal.firstUptime or signal.uptime
end

function handlers.DAMAGE_METER_CURRENT_SESSION_UPDATED()
    ResearchMeterSignal("current-updated")
    if passive and passive.session == 0 then
        addon.WorldMeterObservation(passive.window, "current-changed")
        passive = nil
    end
    local window = combat or settling
    if not window then return end
    local signal = window.currentUpdates
    signal.count = (signal.count or 0) + 1
    signal.uptime = Value(GetTime())
    signal.firstUptime = signal.firstUptime or signal.uptime
end

function handlers.DAMAGE_METER_RESET()
    lastMeterSnapshot = nil
    ResearchMeterSignal("reset")
    if passive then
        addon.WorldMeterObservation(passive.window, "reset")
        passive = nil
    end
    local window = combat or settling
    if window then window.meterReset = true else Add("DAMAGE_METER_RESET") end
end

local function AreaChanged(event)
    passive, lastCombatEnd, lastMeterSnapshot = nil, nil, nil
    earlyContacts = {}
    if combat and combat.primary and not combat.areaChanged then addon.EndCombatDiagnostics(combat.primary, "area-changed") end
    local window = combat or settling
    if window then window.areaChanged = true end
    if combat then Sample(Add(event)) end
end

local function CompatibleCombatScope(window)
    local _, instanceType = IsInInstance()
    if window.startInstanceType ~= Value(instanceType) then return false end
    local map = window.startInstanceMapID and addon.BattlegroundMapID()
    return not map or window.startInstanceMapID == map
end

function handlers.ZONE_CHANGED_NEW_AREA()
    earlyContacts = {}
    local window = combat or settling
    if (window and not CompatibleCombatScope(window))
        or (passive and not addon.WorldCanObserveMeter(passive.window)) then
        AreaChanged("ZONE_CHANGED_NEW_AREA")
    end
end
function handlers.PLAYER_LEAVING_WORLD()
    EndResearch("before-leave", true)
    AreaChanged("PLAYER_LEAVING_WORLD")
    bgMatch, bgDuring = nil, nil
end

local function LifeState(event)
    local row = Add(event)
    Sample(row)
    Call(row.player, "dead", UnitIsDeadOrGhost, "player")
    Call(row.player, "ghost", UnitIsGhost, "player")
    row.meterObservation = passive and "baseline-ready" or "no-comparable-baseline"
    if passive then row.meterSessionID = passive.session end
    if combat then Observe("player", event) end
    return row
end

function handlers.PLAYER_ALIVE() LifeState("PLAYER_ALIVE") end
function handlers.PLAYER_UNGHOST() LifeState("PLAYER_UNGHOST") end

function handlers.PLAYER_DEAD()
    deathSequence = deathSequence + 1
    local sequence = deathSequence
    local row = LifeState("PLAYER_DEAD")
    row.deathSequence = sequence
    Recap(sequence, 0)
    if C_Timer and C_Timer.After then
        for _, delay in ipairs({ 0.3, 1, 2 }) do
            C_Timer.After(delay, function() Recap(sequence, delay) end)
        end
    end
end

function handlers.PARTY_KILL(attacker, victim)
    local guid = Value(victim)
    if type(guid) == "string" and (guid:match("^Creature%-") or guid:match("^Vehicle%-")
        or guid:match("^Pet%-")) then
        return
    end
    if combat then combat.hadPartyKill = true end
    if combat and combat.primary and not combat.areaChanged then addon.ObserveCombatPartyKill(combat.primary, attacker, victim) end
    if combat and not guid and not Value(attacker) then
        combat.restrictedKills = combat.restrictedKills + 1
        if combat.restrictedKills > 8 then return end
    end
    local row = Add("PARTY_KILL")
    Capture(row, "attacker", attacker)
    Capture(row, "victim", victim)
    Sample(row)
    row.pet = Unit("pet")
    CopyGroup(row)
end

function handlers.PLAYER_PVP_KILLS_CHANGED(unit)
    local row = Add("PLAYER_PVP_KILLS_CHANGED")
    Capture(row, "unit", unit)
    Sample(row)
end

function handlers.CHAT_MSG_COMBAT_HONOR_GAIN(message, sender, _, _, _, _, _, _, _, _, lineID, chatGUID)
    local row = Add("CHAT_MSG_COMBAT_HONOR_GAIN")
    Capture(row, "message", message)
    Capture(row, "lineID", lineID)
    Capture(row, "chatSender", sender)
    Capture(row, "chatGUID", chatGUID)
    Sample(row)
end

function handlers.PLAYER_ENTERING_WORLD(_, reloading)
    if addon.BattlegroundResearchStatus and addon.BattlegroundResearchStatus() ~= "off"
        and addon.BattlegroundResearchStatus() ~= "saved" then
        StartResearch(addon.BattlegroundMapID(), Value(reloading) == true)
    end
    local row = BattlegroundRoster("enter")
    if row and bgMatch and C_DamageMeter then bgMatch.archiveBaseline = SessionIDs(row, C_DamageMeter) end
end

function handlers.PVP_MATCH_ACTIVE()
    if bgMatch and bgMatch.complete then bgMatch = nil end
    bgDuring = nil
    local row = BattlegroundRoster("active")
    if row and bgMatch and C_DamageMeter then
        bgMatch.archiveBaseline = bgMatch.archiveBaseline or SessionIDs(row, C_DamageMeter)
    end
    ResearchSnapshot("active", true, false)
end

function handlers.UPDATE_BATTLEFIELD_SCORE()
    if bgMatch and not bgMatch.complete and not bgDuring and addon.IsBattlegroundMatchActive()
        and (not bgMatch.scoreRetryAt or GetTime() >= bgMatch.scoreRetryAt) then
        local row = BattlegroundRoster("during")
        bgDuring = row and row.scoreCount and row.scoreCount > 0
        bgMatch.scoreRetryAt = GetTime() + 10
        ResearchSnapshot("score-update", false, false)
    end
end

function handlers.PVP_MATCH_COMPLETE(winner, duration)
    local row = Add("PVP_MATCH_COMPLETE")
    Sample(row)
    if row.instanceType ~= "pvp" or not bgMatch then return end
    Capture(row, "winner", winner)
    Capture(row, "matchDuration", duration)
    bgMatch.complete = true
    local trace = addon.BattlegroundResearchCurrent and addon.BattlegroundResearchCurrent()
    if trace then
        trace.complete = true
        ResearchSnapshot("complete", true, false)
        if C_Timer and C_Timer.After then
            for _, delay in ipairs({ 2, 5 }) do
                local seconds = delay
                C_Timer.After(seconds, function()
                    if addon.BattlegroundResearchCurrent() == trace then
                        ResearchSnapshot("complete+" .. seconds, true, seconds == 5)
                    end
                end)
            end
        end
    end
    local match, rows, journal = bgMatch, db.rows, addon.db
    local immediate = BattlegroundRoster("complete")
    row.finalScore = immediate and immediate.matchTotals
    if not (C_Timer and C_Timer.After) then return end
    C_Timer.After(2, function()
        if rows ~= db.rows or journal ~= addon.db or match ~= bgMatch
            or addon.BattlegroundMapID() ~= row.instanceMapID or not addon.IsBattlegroundTrackingEnabled() then return end
        local delayed = BattlegroundRoster("complete-delayed")
        row.finalScore = delayed and delayed.matchTotals or row.finalScore
        local api = C_DamageMeter
        if api and match.archiveBaseline then
            local now = SessionIDs(row, api)
            local ids = {}
            for id in pairs(now or {}) do if not match.archiveBaseline[id] then ids[#ids + 1] = id end end
            table.sort(ids)
            row.archiveCount, row.archives = #ids, {}
            local priority = match.priority or {}
            if row.player.guid then priority[row.player.guid] = true end
            local pet = Unit("pet")
            if pet.guid then priority[pet.guid] = true end
            for index = math.max(1, #ids - 7), #ids do
                local id = ids[index]
                row.archives[#row.archives + 1] = { id = id, meter = BattlegroundMeter(meterCategories, id, priority) }
            end
        end
    end)
end

function handlers.PVP_MATCH_STATE_CHANGED()
    ResearchSnapshot("match-state", false, false)
end

function handlers.PVP_MATCH_INACTIVE()
    ResearchSnapshot("match-inactive", false, false)
end

function handlers.PLAYER_LOGOUT()
    EndResearch("logout", true)
end

local function CurrentContactWindow()
    local window = combat or settling
    if not window or window.areaChanged or not CompatibleCombatScope(window) then return end
    if combat ~= window and (not lastCombatEnd or GetTime() - lastCombatEnd > 2.5) then return end
    return window
end

function addon.ReadCombatContact(guid)
    local window = CurrentContactWindow()
    if window then
        local contact = window.contacts[guid]
        return contact and contact.latest, window.startedUptime
    end
end

function addon.ActiveCombatContacts()
    local window = CurrentContactWindow()
    local result = {}
    for guid, contact in pairs(window and window.contacts or {}) do
        if contact.latest and contact.latest.guid == guid then
            result[guid] = contact.level
        end
    end
    return result
end

function addon.CombatRecapPetOwner(worldWindow, pet, probe)
    if not addon.WorldCanResolveRecapPet(worldWindow) then
        probe.decision = "scope-unavailable"
        return
    end
    local window = CurrentContactWindow()
    if window and (window.worldWindow or addon.WorldCombatWindow(window.startedUptime)) ~= worldWindow then window = nil end
    local scoped = window and addon.UniqueCombatPetOwner(window.petOwners[pet])
    local token, tokenStatus = ReadIdentity(UnitTokenFromGUID, pet)
    probe.petToken = tokenStatus
    probe.tokenSource = type(token) == "string" and token ~= "" and "guid-lookup" or nil
    if not probe.tokenSource and window then
        for unit, observed in pairs(window.petTokens) do
            if observed == pet and ReadIdentity(UnitGUID, unit) == pet then
                token, probe.tokenSource = unit, "window-observation"
                break
            end
        end
    end
    local direct
    if type(token) == "string" and token ~= "" then
        direct = ReadPetOwner(token, pet, probe)
    end
    if window and direct then RememberOwner(window, pet, direct) end
    if scoped == false or (scoped and direct and scoped ~= direct) then
        probe.decision = "ambiguous-owner"
        return
    end
    local owner = direct or scoped
    if not owner then
        probe.decision = "unresolved-owner"
        return
    end
    local contact = window and window.contacts[owner]
    local player = contact and contact.latest
    if not player and direct then
        local ownerToken, status = ReadIdentity(UnitTokenFromGUID, owner)
        probe.ownerToken = status
        if type(ownerToken) == "string" and ownerToken ~= "" then
            player = Unit(ownerToken)
            if ReadIdentity(UnitGUID, ownerToken) ~= owner then player = nil end
        end
    end
    if player and player.guid == owner and player.isPlayer == true and player.opponent == true then
        probe.decision = direct and "unit-owner-guid" or "scoped-observation"
        return owner, player
    end
    probe.decision = "unverified-opponent"
end

function addon.NotePvPDiagnostic(reason)
    if not db then return end
    local window = CurrentContactWindow()
    if window then
        window.reasons = window.reasons or {}
        Count(window.reasons, reason)
    else
        local row = Add("PVP_DECISION")
        row.reason = reason
    end
end

function addon.ObserveHonorCurrencyUpdate(id, quantity, change, gainSource, destroyReason)
    if not db then return end
    local row = Add("HONOR_CURRENCY_UPDATE")
    row.currencyID = id
    Capture(row, "quantity", quantity)
    Capture(row, "quantityChange", change)
    Capture(row, "quantityGainSource", gainSource)
    Capture(row, "destroyReason", destroyReason)
end

function addon.ObserveHonorQuest(questID, status, amount)
    if not db then return end
    local row = Add("HONOR_QUEST_TURNED_IN")
    row.questID, row.status.rewards, row.honor = questID, status, amount
end

function addon.CancelDiagnosticCombat()
    combat, settling, passive, lastCombatEnd, lastMeterSnapshot = nil, nil, nil, nil, nil
    earlyContacts = {}
    deathSequence = deathSequence + 1
    bgMatch, bgDuring = nil, nil
end

local function CaptureNativeStatistics()
    -- Keep only the latest explicit snapshot in the bounded local log.
    for index = #db.rows, 1, -1 do
        if db.rows[index].kind == "NATIVE_STATISTICS" then table.remove(db.rows, index) end
    end
    local snapshot = Add("NATIVE_STATISTICS")
    Call(snapshot, "locale", GetLocale)
    local ok, source = pcall(GetStatisticsCategoryList)
    local accessible, status = AccessibleTable(source)
    snapshot.status.catalog = ok and (accessible and "readable" or status)
        or (GetStatisticsCategoryList and "error" or "unavailable")
    if not ok or not accessible then return end

    local ordered = {}
    for key, id in pairs(source) do
        key, id = Value(key), Value(id)
        if type(key) == "number" and type(id) == "number" then ordered[#ordered + 1] = { key = key, id = id } end
    end
    table.sort(ordered, function(a, b) return a.key < b.key end)
    snapshot.categories = {}
    local seen = {}
    for _, entry in ipairs(ordered) do
        local id = entry.id
        if not seen[id] then
            seen[id] = true
            local category = { id = id, status = {}, statistics = {} }
            snapshot.categories[#snapshot.categories + 1] = category
            local parent = Call(category, "name", GetCategoryInfo, id)
            Capture(category, "parentID", parent)
            Call(category, "count", GetCategoryNumAchievements, id)
            if type(category.count) == "number" and category.count >= 0 and category.count < math.huge then
                for index = 1, category.count do
                    local stat = { index = index, status = {} }
                    local skip, statID = Call(stat, "quantity", GetStatistic, id, index)
                    Capture(stat, "skip", skip)
                    Capture(stat, "id", statID)
                    if type(stat.id) == "number" and type(GetAchievementInfo) == "function" then
                        Call(stat, "name", function() return select(2, GetAchievementInfo(stat.id)) end)
                    end
                    category.statistics[index] = stat
                end
            end
        end
    end
end

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, ...)
    if event ~= "ADDON_LOADED" then
        if addon.IsBattlegroundTrackingEnabled and not addon.IsBattlegroundTrackingEnabled() then
            local _, instanceType = IsInInstance()
            if Value(instanceType) == "pvp" then return end
        end
        handlers[event](...)
        return
    end
    if ... ~= addonName then
        return
    end
    self:UnregisterEvent(event)

    if NamesInRedDebugDB == nil then
        NamesInRedDebugDB = { version = 1, session = 0, dropped = 0, rows = {} }
    end
    local saved = NamesInRedDebugDB
    if type(saved) ~= "table" or saved.version ~= 1 or type(saved.rows) ~= "table"
        or type(saved.session) ~= "number" or type(saved.dropped) ~= "number" then
        return
    end
    db = saved
    db.session = db.session + 1
    local row = Add("SESSION")
    local _, build, _, interface = GetBuildInfo()
    Capture(row, "build", build)
    Capture(row, "interface", interface)
    Call(row, "locale", GetLocale)
    Call(row, "addonVersion", C_AddOns and C_AddOns.GetAddOnMetadata, addonName, "Version")
    Sample(row)
    row.registration = {}
    for name in pairs(handlers) do
        local ok, registered = pcall(self.RegisterEvent, self, name)
        row.registration[name] = ok and registered ~= false and "registered" or "unavailable"
    end

    SLASH_NAMESINREDDEBUG1 = "/nirdebug"
    diagnosticRegistration, diagnosticBuild = row.registration, row.build
    SlashCmdList.NAMESINREDDEBUG = function(message)
        local normalized = message:lower()
        local command, argument = normalized:match("^%s*(%S+)%s*(.-)%s*$")
        if command == "bgresearch" and addon.BattlegroundResearchStatus then
            if argument == "on" then
                addon.ArmBattlegroundResearch()
                if not addon.BattlegroundResearchCurrent() and addon.IsBattlegroundTrackingEnabled() then
                    StartResearch(addon.BattlegroundMapID(), false)
                end
            elseif argument == "off" then
                EndResearch("manual-stop", false)
            elseif argument ~= "" and argument ~= "status" then
                print(addon.title, "/nirdebug bgresearch on | off | status")
                return
            end
            print(addon.title, L.debugBGResearch, addon.BattlegroundResearchStatus())
            return
        end
        if command == "bgdemo" and addon.SetBattlegroundDemo then
            if argument == "" or argument == "off" then
                addon.SetBattlegroundDemo(argument ~= "off")
            else
                print(addon.title, "/nirdebug bgdemo | bgdemo off")
            end
            return
        end
        if command == "overviewfaction" then
            if argument == "reset" or debugFactions[argument] then
                addon.SetOverviewDebugValue(command, debugFactions[argument])
            else
                print(addon.title, "/nirdebug overviewfaction alliance | horde | reset")
            end
            return
        end
        local limit = command == "rank" and 14 or command == "rankprogress" and 100 or command == "reputation" and 5
        if limit then
            local value = argument:match("^%d+$") and tonumber(argument)
            if argument ~= "reset" and (not value or value > limit) then
                print(addon.title, ("/nirdebug %s 0-%d | reset"):format(command, limit))
            elseif command == "reputation" then
                addon.SetBattlegroundReputationDebug(value)
            else
                addon.SetOverviewDebugValue(command, value)
            end
            return
        end
        if command == "seed" and (argument == "gallery" or argument:match("^gallery%s")) then
            if not addon.db or not addon.BuildGallerySeed then return end
            local choice = argument:match("^gallery%s+(%a+)$")
            if choice == "off" then
                if not addon.gallery then return end
                addon.gallery = nil
            elseif argument == "gallery" or debugFactions[choice] then
                local anchor = addon.gallery and addon.gallery.anchor or GetServerTime()
                addon.gallery = addon.BuildGallerySeed(anchor, debugFactions[choice])
            else
                print(addon.title, "/nirdebug seed gallery [alliance | horde | off]")
                return
            end
            if addon.RefreshGalleryBook then addon.RefreshGalleryBook() end
            return
        end
        local faction = normalized:match("^faction%s+(%a+)%s*$")
        local demoFaction = faction and debugFactions[faction]
        local seed = message == "seed" or demoFaction ~= nil or faction == "auto"
        if seed or message == "clear-seed" then
            if not addon.db then return end
            if addon.gallery then
                addon.gallery = nil
                if addon.RefreshGalleryBook then addon.RefreshGalleryBook() end
            end
            local update = addon[seed and "AddDebugSeeds" or "ClearDebugSeeds"]
            if type(update) ~= "function" then return end
            local count = update(seed and GetServerTime() or nil, demoFaction)
            if addon.RefreshBook then addon.RefreshBook(seed) end
            print(addon.title, (seed and L.debugSeedsAdded or L.debugSeedsRemoved):format(count))
            return
        end
        if message == "sample" then
            Sample(Add("MANUAL_SAMPLE"))
        elseif message == "stats" then
            CaptureNativeStatistics()
        end
        print(addon.title, L.debugStatus:format(#db.rows, db.dropped, db.session))
    end
end)
