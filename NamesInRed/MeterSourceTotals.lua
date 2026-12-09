local _, addon = ...

local Number = addon.SkirmishDeathEvidence.IsNumber

local function ReadableFields(row, ...)
    if type(row) ~= "table" or type(row.status) ~= "table" then return false end
    for index = 1, select("#", ...) do
        if row.status[select(index, ...)] ~= "readable" then return false end
    end
    return true
end

local function Positive(amount)
    return Number(amount) and amount > 0
end

local function CompleteSources(category)
    return ReadableFields(category, "session", "sources", "duration", "totalAmount")
        and Positive(category.duration) and Positive(category.totalAmount)
        and type(category.sources) == "table" and category.sourceCount == #category.sources
end

local function PlayerTotal(source)
    return ReadableFields(source, "row", "sourceGUID", "totalAmount") and Positive(source.totalAmount)
        and type(source.sourceGUID) == "string" and source.sourceGUID:match("^Player%-.+")
end

local function DamageSourceTotals(done)
    if not CompleteSources(done) then return end
    local totals, sum = {}, 0
    for _, source in ipairs(done.sources) do
        if not PlayerTotal(source) or totals[source.sourceGUID] then return end
        totals[source.sourceGUID] = source.totalAmount
        sum = sum + source.totalAmount
    end
    if sum == done.totalAmount then return totals end
end

local function NoSpellAttackers(evidence, source, outgoing)
    if not PlayerTotal(source) or not ReadableFields(source, "spells")
        or type(source.spells) ~= "table" or #source.spells ~= source.spellCount then return end
    local amounts, sum = {}, 0
    for _, spell in ipairs(source.spells) do
        local detail = spell.target
        if not ReadableFields(spell, "row", "spellID", "totalAmount", "creatureName")
            or spell.spellID ~= 0 or spell.creatureName ~= "" or not Positive(spell.totalAmount)
            or spell.targetCount ~= 1 or spell.detailStatus ~= "readable"
            or not ReadableFields(detail, "row", "unitName", "unitClassFilename", "amount", "isMob", "isPet")
            or detail.unitClassFilename ~= "" or detail.amount ~= 0 or detail.isMob ~= false or detail.isPet ~= false then return end
        local attacker = evidence.fullNames[detail.unitName]
        local id = attacker and attacker.guid
        if not id or attacker.player.faction ~= evidence.faction or not outgoing[id] or amounts[id] then return end
        amounts[id] = spell.totalAmount
        sum = sum + spell.totalAmount
    end
    if sum == source.totalAmount then return amounts end
end

-- Only explicit NPC rows can account for the remainder of a mixed read.
-- A secret or unclassified endpoint cannot be treated as an NPC.
local function TargetTotals(taken)
    if not CompleteSources(taken) then return end
    local players, creatures, sum = {}, {}, 0
    for _, source in ipairs(taken.sources) do
        if not ReadableFields(source, "row", "totalAmount") or not Positive(source.totalAmount) then return end
        local rows, id = players, source.sourceGUID
        if not PlayerTotal(source) then
            if source.status.sourceGUID ~= "absent" or not ReadableFields(source, "sourceCreatureID")
                or not Positive(source.sourceCreatureID) then return end
            rows, id = creatures, source.sourceCreatureID
        end
        if rows[id] then return end
        rows[id] = source
        sum = sum + source.totalAmount
    end
    if sum == taken.totalAmount then return players, creatures end
end

-- Reconcile name-only contributions against GUID-keyed source totals.
-- When Current overlaps a proven NPC-only baseline, the unchanged NPC
-- rows must explain all of the old totals and all player damage must be new.
local function MatchedDamageTotals(evidence, done, taken, previous, finish)
    local outgoing = DamageSourceTotals(done)
    local players, creatures = TargetTotals(taken)
    if not outgoing or not players or done.duration ~= taken.duration
        or done.totalAmount ~= taken.totalAmount then return end
    local mixed = next(creatures) ~= nil
    if previous then
        local priorDone, priorTaken = previous.meter.DamageDone, previous.meter.EnemyDamageTaken
        local baseline = DamageSourceTotals(priorDone)
        local oldPlayers, oldCreatures = TargetTotals(priorTaken)
        if not baseline or not oldPlayers or next(oldPlayers) or not mixed
            or priorDone.duration ~= priorTaken.duration or priorDone.totalAmount ~= priorTaken.totalAmount
            or math.abs((previous.uptime - priorDone.duration) - (finish - done.duration)) > 1 then return end
        for id, amount in pairs(baseline) do
            if not outgoing[id] or outgoing[id] < amount then return end
            outgoing[id] = outgoing[id] - amount
        end
        for id, source in pairs(creatures) do
            if not oldCreatures[id] or oldCreatures[id].totalAmount ~= source.totalAmount then return end
        end
        for id in pairs(oldCreatures) do if not creatures[id] then return end end
    end
    local byVictim, namedDamage = {}, {}
    for id, source in pairs(players) do
        local amounts = NoSpellAttackers(evidence, source, outgoing)
        if not amounts then return end
        for attacker, amount in pairs(amounts) do
            namedDamage[attacker] = (namedDamage[attacker] or 0) + amount
        end
        byVictim[id] = amounts
    end
    for id, amount in pairs(outgoing) do
        local named = namedDamage[id] or 0
        if named > amount or ((previous or not mixed) and named ~= amount) then return end
    end
    return byVictim, mixed
end

local function PairedUpdate(signal, selector, start, finish)
    return type(signal) == "table" and signal.sessionID == selector
        and Number(signal.firstUptime) and Number(signal.uptime)
        and signal.firstUptime >= start and signal.firstUptime <= finish and signal.uptime >= signal.firstUptime
        and signal.uptime <= finish + 1.5
end

local function SeenDuring(contact, first, last)
    return Number(contact.firstSeen) and Number(contact.lastSeen) and contact.firstSeen <= last and contact.lastSeen >= first
end

local function CombatAtStart(contact, start, targetID, verified)
    local function Matches(unit)
        return unit and unit.uptime == start and unit.inCombat == true and unit.dead == false
            and (not targetID or unit.targetGUID == targetID)
            and (not verified or (contact.latest and unit.guid == contact.latest.guid and unit.isPlayer == true
                and ReadableFields(unit, "guid", "isPlayer", "inCombat", "dead")
                and (not targetID or ReadableFields(unit, "targetGUID"))))
    end
    if Matches(contact.initial) or Matches(contact.latest) then return true end
    for _, unit in ipairs(contact.changes or {}) do
        if Matches(unit) then return true end
    end
end

local function ReverseDamage(evidence, taken, duration, friendly, opponent)
    if not CompleteSources(taken) or taken.duration ~= duration then return end
    for _, source in ipairs(taken.sources) do
        if source.sourceGUID == friendly.guid and PlayerTotal(source) and ReadableFields(source, "spells") then
            for _, spell in ipairs(source.spells or {}) do
                local detail = spell.target
                if ReadableFields(spell, "row") and spell.detailStatus == "readable" and spell.targetCount == 1
                    and ReadableFields(detail, "row", "unitName", "unitClassFilename", "amount", "isMob", "isPet")
                    and detail.isMob == false and detail.isPet == false and Positive(detail.amount)
                    and type(detail.unitName) == "string" and type(detail.unitClassFilename) == "string"
                    and evidence.names[detail.unitName .. "\0" .. detail.unitClassFilename] == opponent then return true end
            end
        end
    end
end

local function NPCDamageTakenOnly(category)
    if not CompleteSources(category) then return end
    local total = 0
    for _, source in ipairs(category.sources) do
        if not PlayerTotal(source) or not ReadableFields(source, "spells") or type(source.spells) ~= "table"
            or #source.spells ~= source.spellCount then return end
        local sum = 0
        for _, spell in ipairs(source.spells) do
            local detail = spell.target
            if not ReadableFields(spell, "row", "totalAmount") or not Positive(spell.totalAmount)
                or spell.detailStatus ~= "readable" or spell.targetCount ~= 1
                or not ReadableFields(detail, "row", "isMob", "isPet", "amount")
                or detail.isMob ~= true or detail.isPet ~= false or detail.amount ~= spell.totalAmount then return end
            sum = sum + spell.totalAmount
        end
        if sum ~= source.totalAmount then return end
        total = total + sum
    end
    return total == category.totalAmount
end

local function SameOpenWorldRead(row, anchor)
    return row and row.session == anchor.session and row.instanceType == "none" and row.zone == anchor.zone
        and anchor.player and row.player and row.player.guid == anchor.player.guid and row.player.faction == anchor.player.faction
        and Number(row.uptime) and not row.areaChanged and not row.meterReset
end

local function OverlapBaseline(row, previous, start, previousEnd, receivedUpdate)
    if not SameOpenWorldRead(previous, row) or previous.kind ~= "COMBAT_END"
        or not Number(row.combatSequence) or previous.combatSequence ~= row.combatSequence - 1
        or previous.uptime ~= previousEnd or previous.uptime >= start
        or previous.meterSelection ~= "current-fallback" or previous.meterSessionID
        or not ReadableFields(previous, "availableSessions") or previous.status.meter ~= "sampled"
        or type(previous.newMeterSessionIDs) ~= "table" or #previous.newMeterSessionIDs ~= 0
        or type(row.newMeterSessionIDs) ~= "table" or #row.newMeterSessionIDs ~= 0
        or type(previous.meter) ~= "table" or type(previous.meterEvidence) ~= "table"
        or previous.meterEvidence.DamageDone ~= "eligible" or previous.meterEvidence.EnemyDamageTaken ~= "eligible"
        or previous.meterEvidence.DamageTaken ~= "eligible" or not NPCDamageTakenOnly(previous.meter.DamageTaken)
        or row.meterEvidence.DamageTaken ~= "current-overlaps-previous-window"
        or not PairedUpdate(receivedUpdate, 0, start, row.uptime) then return end
    return previous
end

-- Shared or delayed meter sessions need their existing independent target
-- anchor. A normally scoped window can qualify from its outgoing pair alone.
function addon.MeterSegmentVictims(battle, segment)
    local result = {}
    if not battle then return result end
    local enemies, allies = {}, {}
    for _, player in ipairs(battle.allies) do if player.id then allies[player.id] = true end end
    for _, player in ipairs(battle.enemies) do if player.id then enemies[player.id] = true end end
    local phases = addon.SkirmishDeathEvidence.Segments(battle)
    for _, event in ipairs(battle.events) do
        if event.kind == "kill" and allies[event.actorID] and enemies[event.targetID] then
            local phase = addon.SkirmishDeathEvidence.LegacyDeathWindow(phases, event)
            if phase and phase.evidence == segment then result[event.targetID] = true end
        end
    end
    return result
end

function addon.MeterSegmentAuraTargets(battle, segment, localID)
    local targets = {}
    if not battle then return targets end
    for _, action in ipairs(segment.actions or {}) do
        local victim = action.actorID == localID and action.targetID or action.targetID == localID and action.actorID
        if victim and action.kind == "harmful-aura" and not action.petEndpoint and addon.SegmentLocalHostility(segment, localID, victim) then
            targets[victim] = true
        end
    end
    return targets
end

local function ObservedCorpse(contact, id, first, finish, allowOverflow)
    local initial, latest = contact.initial, contact.latest
    if not initial or initial.guid ~= id or initial.dead ~= false or not Number(initial.uptime)
        or not ReadableFields(initial, "guid", "dead") or initial.uptime > first
        or not latest or latest.guid ~= id or latest.dead ~= true or (contact.changeOverflow and not allowOverflow) then return end
    local function Confirmed(unit)
        return unit.guid == id and unit.isPlayer == true and unit.opponent == true and unit.dead == true and unit.feign == false
            and ReadableFields(unit, "guid", "dead", "feign", "opponent")
            and Number(unit.uptime) and unit.uptime >= first and unit.uptime <= finish
    end
    local corpse = Confirmed(latest) and latest or nil
    for _, unit in ipairs(contact.changes or {}) do
        if Confirmed(unit) and (not corpse or unit.uptime < corpse.uptime) then corpse = unit end
    end
    if not corpse then return end
    for _, unit in ipairs(contact.changes or {}) do
        if unit.dead == false and Number(unit.uptime) and unit.uptime > corpse.uptime then return end
    end
    return corpse
end

local function TargetedAlly(evidence, enemy, corpse, finish)
    local initial = enemy.initial
    local id = initial.targetGUID
    if id == evidence.localID or id ~= corpse.targetGUID or initial.inCombat ~= true
        or not ReadableFields(initial, "targetGUID", "inCombat")
        or not ReadableFields(corpse, "targetGUID") then return end
    for _, unit in ipairs(enemy.changes or {}) do
        if unit.targetGUID and unit.targetGUID ~= id and Number(unit.uptime) and unit.uptime <= corpse.uptime then return end
    end
    local ally = evidence.player[id]
    local seen = ally and evidence.contacts[id].initial
    if seen and ally.player.faction == evidence.faction and seen.faction == evidence.faction and seen.guid == id
        and seen.isPlayer == true and seen.opponent == false and seen.dead == false and seen.inCombat == true
        and seen.pvp == true and ReadableFields(seen, "guid", "isPlayer", "opponent", "faction", "inCombat", "dead", "pvp")
        and (seen.status.targetGUID == "absent" or (ReadableFields(seen, "targetGUID") and seen.targetGUID == corpse.guid))
        and Number(seen.uptime)
        and seen.uptime <= finish and math.abs(seen.uptime - corpse.uptime) <= addon.SkirmishDeathEvidence.lateWindowGrace then
        return ally, seen.uptime
    end
end

local function ObserveOutgoingWindow(evidence, links, row, start, first, onlyVictim, overlap)
    local exits, victims = {}, {}
    local me = evidence.localID
    local localUnit = evidence.contacts[me] and evidence.contacts[me].latest
    local survived = localUnit and localUnit.guid == me and localUnit.reason == "combat-end"
        and localUnit.dead == false and localUnit.inCombat == false
        and ReadableFields(localUnit, "guid", "dead", "inCombat")
        and Number(localUnit.uptime) and math.abs(localUnit.uptime - row.uptime) <= 0.05
    for _, link in ipairs(links) do
        if link.attacker.guid == me then victims[#victims + 1] = link.victim.guid end
    end
    for _, id in ipairs(victims) do
        local contact = evidence.contacts[id]
        local corpse = ObservedCorpse(contact, id, first, row.uptime, overlap)
        if corpse then
            local item = { opponentID = id, deathOffset = corpse.uptime - start, source = corpse.reason }
            if #victims == 1 and row.instanceType == "none" and not evidence.localNpcDamage then
                local ally, seen = TargetedAlly(evidence, contact, corpse, row.uptime)
                if ally then
                    item.ally, item.allyOffset = ally, seen - start
                    item.targetOffset = contact.initial.uptime - start
                end
            end
            exits[#exits + 1] = item
        end
    end
    if #exits > 0 then
        return { corpses = exits, localSurvivor = survived or nil,
            rewardCorpse = #exits == 1 and exits[1].opponentID == onlyVictim and exits[1] or nil }
    end
end

function addon.MatchMeterSourceTotals(evidence, row, victims, start, previousEnd, doneUpdate, takenUpdate, context)
    if not Number(start) or not Number(row.uptime) or row.uptime <= start or row.meterReset
        or row.areaChanged or not ReadableFields(row, "availableSessions") then return end
    context = context or {}
    local selector = row.meterSessionID or 0
    if not PairedUpdate(doneUpdate, selector, start, row.uptime) or not PairedUpdate(takenUpdate, selector, start, row.uptime) then return end
    local first = math.max(doneUpdate.firstUptime, takenUpdate.firstUptime)
    local last = math.min(doneUpdate.uptime, takenUpdate.uptime, row.uptime)
    if first > last then return end
    local done, taken = row.meter.DamageDone, row.meter.EnemyDamageTaken
    if not CompleteSources(taken) then return end
    local length = row.uptime - start
    local status = row.meterEvidence
    local overlaps = selector == 0 and Number(previousEnd) and row.uptime - taken.duration <= previousEnd + 0.5
    local overlap
    if overlaps then
        if row.meterSelection ~= "current-fallback" or status.DamageDone ~= "current-overlaps-previous-window"
            or status.EnemyDamageTaken ~= "current-overlaps-previous-window"
            or taken.duration <= length + 2 then return end
        overlap = OverlapBaseline(row, context.previous, start, previousEnd, context.receivedUpdate)
        if not overlap then return end
    elseif taken.duration < length - 2 then return end
    local byVictim, mixed = MatchedDamageTotals(evidence, done, taken, overlap, row.uptime)
    if not byVictim then return end
    local late = math.max(doneUpdate.uptime, takenUpdate.uptime) > row.uptime + 0.5
    local long = not overlap and taken.duration > length + 2
    if overlap and late then return end
    if not overlap then
        if late then
            if not long or (selector == 0 and not Number(previousEnd))
                or status.DamageDone ~= "duration-mismatch" or status.EnemyDamageTaken ~= "duration-mismatch" then return end
        else
            local expected = long and "eligible-corroborated" or "eligible"
            if status.DamageDone ~= expected or status.EnemyDamageTaken ~= expected then return end
        end
    end
    local links = {}
    for victimID, amounts in pairs(byVictim) do
        local localLink
        local anchored = long and mixed and not late and row.instanceType == "none"
            and context.auraTargets and context.auraTargets[victimID] and evidence.contacts[victimID]
            and CombatAtStart(evidence.contacts[victimID], start, nil, true)
            and evidence.contacts[evidence.localID] and CombatAtStart(evidence.contacts[evidence.localID], start, victimID, true)
        local victim = (not context.auraLead or anchored) and (not long or victims[victimID] or anchored) and evidence.player[victimID]
        if victim and victim.player.opponent == true and victim.player.pvp ~= false
            and victim.player.faction ~= evidence.faction and amounts[evidence.localID]
            and SeenDuring(evidence.contacts[victimID], first, last) then
            local incoming
            if overlap then
                for id in pairs(amounts) do
                    if ReverseDamage(evidence, row.meter.DamageTaken, taken.duration, evidence.player[id], victim) then
                        incoming = true
                    end
                end
            end
            for id, amount in pairs(amounts) do
                local attacker = evidence.player[id]
                local join = not late or id == evidence.localID or
                    (CombatAtStart(evidence.contacts[id], start) and CombatAtStart(evidence.contacts[victimID], start, id)
                        and ReverseDamage(evidence, row.meter.DamageTaken, taken.duration, attacker, victim))
                if join and (not overlap or incoming)
                    and (not anchored or CombatAtStart(evidence.contacts[id], start, victimID, true))
                    and SeenDuring(evidence.contacts[id], first, last) then
                    links[#links + 1] = { attacker = attacker, victim = victim, amount = amount }
                    if id == evidence.localID then localLink = true end
                end
            end
        end
        if overlap and not localLink then return end
    end
    table.sort(links, function(a, b)
        if a.victim.guid == b.victim.guid then return a.attacker.guid < b.attacker.guid end
        return a.victim.guid < b.victim.guid
    end)
    local onlyVictim = next(byVictim)
    if onlyVictim and next(byVictim, onlyVictim) then onlyVictim = nil end
    local outgoing = not long and ObserveOutgoingWindow(evidence, links, row, start, first, onlyVictim, overlap)
    return links, outgoing or nil, overlap ~= nil
end

local function NearCorpse(deathAt, hkAt, honorAt)
    return Number(hkAt) and Number(honorAt)
        and math.max(hkAt, honorAt, deathAt) - math.min(hkAt, honorAt, deathAt) <= 2
end

-- The native batch and the directed pair each cover this exact window. Use
-- the shared life analysis before assigning the batch to its unique corpse.
function addon.OutgoingRewardOpponent(battle, segment, corpse, hkAt, honorAt)
    if not corpse or #battle.enemies ~= 1 or battle.enemies[1].id ~= corpse.opponentID
        or not NearCorpse(corpse.deathOffset, hkAt, honorAt) or not Number(segment.duration)
        or hkAt < 0 or honorAt < 0 then return end
    local start = addon.SkirmishDeathEvidence.SegmentStart(battle, segment)
    local match
    for _, episode in ipairs(addon.AnalyzeSkirmishLives(battle).episodes) do
        if episode.targetID == corpse.opponentID then
            local offset = episode.first.offset
            if Number(offset) and offset >= start and offset <= start + segment.duration then
                if match or not episode.pvpDeath or not episode.meterPhase or episode.meterPhase.evidence ~= segment
                    or math.abs(offset - (start + corpse.deathOffset)) > 0.05 then return end
                match = true
            end
        end
    end
    return match and corpse.opponentID or nil
end

function addon.RecordOutgoingWindowContext(battle, segment, index, context, faction)
    if not context then return end
    segment.outgoingLocalSurvivor = context.localSurvivor
    local offset = addon.SkirmishDeathEvidence.SegmentStart(battle, segment)
    for _, item in ipairs(context.corpses) do
        local deathAt = offset + item.deathOffset
        local found, insertAt
        for i, event in ipairs(battle.events) do
            if event.targetID == item.opponentID and addon.Ledger.IndicatesDeath(event)
                and Number(event.offset) and event.offset >= offset and event.offset <= offset + segment.duration then
                found = true
                break
            end
            if not insertAt and Number(event.offset) and event.offset > deathAt then insertAt = i end
        end
        if not found then
            table.insert(battle.events, insertAt or #battle.events + 1, { kind = "death", source = item.source,
                targetID = item.opponentID, offset = deathAt, segmentIndex = index, observedDead = true })
        end
        if item.ally and not segment.engagedAlly then
            addon.RecordWorldMeterParticipant(battle, item.ally, faction)
            segment.engagedAlly = { allyID = item.ally.guid, opponentID = item.opponentID,
                targetOffset = item.targetOffset, corpseOffset = item.deathOffset, allyOffset = item.allyOffset }
        end
    end
end

-- The amount and its basis live beside any strict detail rows. Recovery
-- projects the same append-only proof without a dependency on the debug log.
function addon.RecordMeterSourceTotals(segment, links, existingLinks)
    if not links or #links == 0 then return end
    local hostile = segment.meter.hostileLinks or {}
    local contributions = segment.contributionLinks or existingLinks or {}
    local aggregates = segment.combatAggregates or {}
    local changed
    for _, link in ipairs(links) do
        local a, b = link.attacker.guid, link.victim.guid
        local recorded, paired
        for _, row in ipairs(contributions) do
            if row.category == "EnemyDamageTaken" and row.actorID == a and row.targetID == b and not row.petEndpoint then
                recorded = row
                break
            end
        end
        if not recorded then
            recorded = { category = "EnemyDamageTaken", actorID = a, targetID = b, amountBasis = "source-total-matched" }
            contributions[#contributions + 1] = recorded
            changed = true
        end
        for _, row in ipairs(hostile) do
            if row.allyID == a and row.opponentID == b then paired = true; break end
        end
        if not paired then
            hostile[#hostile + 1] = { allyID = a, opponentID = b }
            changed = true
        end
        if recorded.amountBasis == "source-total-matched" then
            local present
            for _, row in ipairs(aggregates) do
                if row.category == recorded.category and row.actorID == a and row.targetID == b and row.amountBasis == recorded.amountBasis then
                    present = true
                    break
                end
            end
            if not present then
                aggregates[#aggregates + 1] = { category = recorded.category, actorID = a, targetID = b,
                    amount = link.amount, amountBasis = recorded.amountBasis }
                changed = true
            end
        end
    end
    if changed then
        segment.meter.hostileLinks, segment.contributionLinks, segment.combatAggregates = hostile, contributions, aggregates
    end
    return changed
end

-- Native Forever DamageMeterType values used by diagnostic rows that predate
-- this projection. The live path uses the client enum when subscribing.
local savedDamageDone, savedDamageTaken, savedEnemyTaken = 0, 2, 10

function addon.IndexMeterSourceTotalWindows(diagnostics, skirmishes)
    if type(diagnostics) ~= "table" or diagnostics.version ~= 1 or type(diagnostics.rows) ~= "table" then return end
    local windows, previous = {}, {}
    for _, row in ipairs(diagnostics.rows) do
        if type(row) == "table" and Number(row.session) and Number(row.combatSequence) then
            local session = windows[row.session] or {}
            windows[row.session] = session
            local window = session[row.combatSequence] or { rewards = {} }
            session[row.combatSequence] = window
            if row.kind == "COMBAT_START" then
                window.start = window.start == nil and row or false
                window.previous = previous[row.session]
            elseif row.kind == "COMBAT_END" then
                window.finish = window.finish == nil and row or false
                previous[row.session] = row
            elseif row.kind == "CHAT_MSG_COMBAT_HONOR_GAIN" or row.kind == "PLAYER_PVP_KILLS_CHANGED"
                or row.kind == "HONOR_CURRENCY_UPDATE" then
                window.rewards[#window.rewards + 1] = row
            elseif row.kind == "PARTY_KILL" then
                window.hadKill = true
            elseif row.kind == "ZONE_CHANGED_NEW_AREA" or row.kind == "PLAYER_LEAVING_WORLD" or row.kind == "DAMAGE_METER_RESET" then
                previous[row.session] = nil
            end
        end
    end
    if not next(windows) then return end
    for _, battle in pairs(skirmishes) do
        if type(battle) == "table" and not battle.manual then
            for _, segment in ipairs(battle.observation and battle.observation.segments or {}) do
                local report = segment.reportMeter
                local session = report and windows[report.session]
                local window = session and session[report.combatSequence]
                if window then window.owner = window.owner == nil and segment or false end
            end
        end
    end
    return windows
end

local function StillObservedDead(contact, id, first, last)
    local function Corpse(sample)
        return sample and sample.guid == id and Number(sample.uptime) and sample.uptime >= first and sample.uptime <= last
            and sample.isPlayer == true and sample.opponent == true and sample.dead == true and sample.feign == false
            and ReadableFields(sample, "guid", "isPlayer", "opponent", "dead", "feign")
    end
    if not contact or contact.changeOverflow or not Corpse(contact.initial) or not Corpse(contact.latest) then return end
    for _, sample in ipairs(contact.changes or {}) do if not Corpse(sample) then return end end
    return true
end

-- Read just one dead player's row from Current. The successor's NPC rows
-- may be incomplete or span several targets. They cannot establish PvP.
function addon.RestoreSupersededMeter(battle, segment, start, finish, nextStart, row, previousEnd)
    local report = segment.reportMeter
    local me, rival = battle.allies[1], battle.enemies[1]
    if segment.meter or not report or report.status ~= "interrupted" or segment.endReason ~= "local-combat-ended"
        or not me or not me.isSelf or #battle.enemies ~= 1 or not start or not finish or not nextStart or not row
        or not start.player or start.player.guid ~= me.id or not Number(previousEnd)
        or (start.player.faction ~= "Alliance" and start.player.faction ~= "Horde")
        or not SameOpenWorldRead(start, start) or not SameOpenWorldRead(finish, start)
        or not SameOpenWorldRead(nextStart, start) or not SameOpenWorldRead(row, start)
        or start.zone ~= battle.zone or not Number(start.combatSequence)
        or start.combatSequence ~= finish.combatSequence or nextStart.combatSequence ~= start.combatSequence + 1
        or row.combatSequence ~= nextStart.combatSequence or report.session ~= finish.session
        or report.combatSequence ~= finish.combatSequence or report.uptime ~= finish.uptime or report.time ~= finish.time
        or start.time ~= (segment.localCombatAt or segment.startedAt) or finish.time ~= segment.endedAt
        or not finish.status or finish.status.meter ~= "interrupted" or finish.status.meterInterruption ~= "superseded"
        or not row.status or row.status.meter ~= "sampled" or row.status.meterWindow ~= "previous-window-pending"
        or row.meterSelection ~= "current-fallback" or row.meterSessionID
        or not ReadableFields(start, "availableSessions") or not ReadableFields(nextStart, "availableSessions")
        or not ReadableFields(row, "availableSessions") or type(row.newMeterSessionIDs) ~= "table"
        or #row.newMeterSessionIDs ~= 0 or row.uptime <= nextStart.uptime or nextStart.uptime < finish.uptime
        or type(finish.contacts) ~= "table" or type(row.contacts) ~= "table" then return end
    local phase
    for _, span in ipairs(addon.SkirmishDeathEvidence.Segments(battle)) do
        if span.evidence == segment then phase = span; break end
    end
    if not phase or not phase.finish then return end
    local localStartDelta = segment.duration - (finish.uptime - start.uptime)
    -- An aura can open the journal segment just before the native combat
    -- event. Its local-combat stamp still has to match the owning row.
    if math.abs(localStartDelta) > 0.05
        and (segment.startReason ~= "harmful-aura" or not segment.localCombatAt
            or localStartDelta < 0 or localStartDelta > 0.5) then return end
    local death = addon.Ledger.LatestParticipantLife(battle, rival.id)
    if not death or death.kind ~= "kill" or death.actorID ~= me.id or death.segmentIndex ~= phase.index
        or not Number(death.offset) or death.offset < phase.start + localStartDelta or death.offset > phase.finish then return end
    local evidence = addon.NewMeterParticipantEvidence(finish.contacts, {}, start.player.faction, me.id)
    local victim, contact = evidence.player[rival.id], finish.contacts[rival.id]
    local corpse = victim and victim.player.faction ~= evidence.faction
        and ReadableFields(victim.player, "isPlayer", "opponent", "faction", "name", "surname", "class")
        and ObservedCorpse(contact, rival.id, finish.uptime - (phase.finish - death.offset), finish.uptime)
    if not corpse or not StillObservedDead(row.contacts[rival.id], rival.id, nextStart.uptime, row.uptime) then return end
    local done, taken
    if row.meter then done, taken = row.meter.DamageDone, row.meter.EnemyDamageTaken end
    local totals = DamageSourceTotals(done)
    if not totals or not CompleteSources(taken) or taken.duration ~= done.duration
        or math.abs(row.uptime - taken.duration - start.uptime) > 2 or row.uptime - taken.duration <= previousEnd + 2
        or not row.meterUpdates or not PairedUpdate(row.meterUpdates["0:" .. savedDamageDone], 0, nextStart.uptime, row.uptime)
        or not PairedUpdate(row.meterUpdates["0:" .. savedEnemyTaken], 0, nextStart.uptime, row.uptime) then return end
    local selected
    for _, source in ipairs(taken.sources) do
        if not ReadableFields(source, "row", "name") then return end
        if source.sourceGUID == rival.id then
            if selected or source.name ~= victim.name or source.classFilename ~= victim.player.class
                or not ReadableFields(source, "classFilename") then return end
            selected = source
        elseif source.name == victim.name or (source.status.sourceGUID ~= "readable"
            and not ReadableFields(source, "sourceCreatureID")) then return end
    end
    local amounts = selected and NoSpellAttackers(evidence, selected, totals)
    if not amounts or not amounts[me.id] or selected.totalAmount > taken.totalAmount then return end
    local links = {}
    for id, amount in pairs(amounts) do
        local attacker = evidence.player[id]
        if not attacker or amount > totals[id] or attacker.player.opponent ~= false
            or not ReadableFields(attacker.player, "guid", "isPlayer", "opponent", "faction", "name", "surname")
            or not SeenDuring(evidence.contacts[id], start.uptime, corpse.uptime) then return end
        links[#links + 1] = { attacker = attacker, victim = victim, amount = amount }
    end
    table.sort(links, function(a, b) return a.attacker.guid < b.attacker.guid end)
    segment.meter = { scope = "aggregate", selection = "superseded-victim" }
    addon.RecordMeterSourceTotals(segment, links, phase.links)
    local present = {}
    for _, ally in ipairs(battle.allies) do
        if ally.id then present[ally.id] = true end
    end
    for _, link in ipairs(links) do
        if not present[link.attacker.guid] then addon.RecordWorldMeterParticipant(battle, link.attacker, evidence.faction) end
    end
    return true
end

function addon.RestoreInterventionRoster(battle, windows)
    if battle.origin == "battleground" or battle.manual then return end
    local localPlayer = battle.allies[1]
    if not localPlayer or not localPlayer.isSelf then return end
    local changed
    for index, segment in ipairs(battle.observation and battle.observation.segments or {}) do
        local report = segment.reportMeter
        local session = report and windows[report.session]
        local window = session and session[report.combatSequence]
        local start, finish
        if window and window.owner == segment then start, finish = window.start, window.finish end
        if start and finish and not finish.areaChanged and type(finish.contacts) == "table"
            and start.instanceType == "none" and finish.instanceType == "none"
            and start.zone == battle.zone and finish.zone == start.zone
            and (not start.mapID or start.mapID == battle.mapID)
            and start.player and finish.player and start.player.guid == localPlayer.id
            and finish.player.guid == localPlayer.id and start.player.faction == finish.player.faction
            and Number(start.uptime) and Number(finish.uptime) and Number(segment.duration)
            and finish.uptime > start.uptime
            and start.time == (segment.localCombatAt or segment.startedAt) and finish.time == segment.endedAt
            and report.uptime == finish.uptime and report.time == finish.time then
            local lead = segment.duration - (finish.uptime - start.uptime)
            local auraLead = lead > 0.05 and lead <= 0.5 and segment.startReason == "harmful-aura"
                and segment.confirmedBy == "harmful-aura" and segment.localCombatAt == start.time
                and start.mapID == battle.mapID and Number(start.mapID)
            if math.abs(lead) <= 0.05 or auraLead then
                changed = addon.RecordInterventionRoster(battle, segment, index,
                    finish.contacts, nil, start.uptime, finish.uptime, auraLead and lead or nil) or changed
            end
        end
    end
    return changed
end

local function RecoveredWindow(window, battles, me)
    local start, finish = window.start, window.finish
    if window.owner ~= nil or not start or not finish or not Number(start.time) or not Number(finish.time)
        or not Number(start.uptime) or not Number(finish.uptime) or start.uptime >= finish.uptime
        or math.abs((finish.time - start.time) - (finish.uptime - start.uptime)) > 1
        or not start.player or start.player.guid ~= me or not finish.player or finish.player.guid ~= me
        or start.player.faction ~= finish.player.faction
        or start.instanceType ~= "none" or finish.instanceType ~= "none" or type(start.zone) ~= "string" or start.zone ~= finish.zone
        or not finish.status or finish.status.meter ~= "sampled" or finish.status.meterWindow ~= "no-linked-pvp"
        or not ReadableFields(start, "availableSessions") or type(finish.contacts) ~= "table"
        or type(finish.meterUpdates) ~= "table" or type(finish.meter) ~= "table" or type(finish.meterEvidence) ~= "table"
        or finish.areaChanged or finish.meterReset then return end
    local status = finish.meterEvidence.DamageDone
    if status ~= finish.meterEvidence.EnemyDamageTaken
        or (status ~= "eligible" and status ~= "current-overlaps-previous-window") then return end
    local ids = finish.newMeterSessionIDs
    local selector = finish.meterSessionID
    if type(ids) ~= "table" or not ((finish.meterSelection == "current-fallback" and selector == nil and #ids == 0)
        or (finish.meterSelection == "new-archived" and Number(selector) and #ids == 1 and ids[1] == selector)) then return end
    -- Some legacy records lack a report link. Their overlap is still enough
    -- to make the claimed orphan ambiguous.
    for _, battle in pairs(battles) do
        if type(battle) == "table" and not battle.manual and battle.origin ~= "battleground"
            and Number(battle.startedAt) and Number(battle.time) then
            local last = battle.time
            for _, segment in ipairs(battle.observation and battle.observation.segments or {}) do
                if Number(segment.endedAt) then last = math.max(last, segment.endedAt) end
            end
            if battle.startedAt <= finish.time and last >= start.time then return end
        end
    end
    local previous = window.previous
    local before = previous and previous.uptime
    return start, finish, before, previous
end

local function HistoricalRewards(pool, window, start, finish, context)
    local signals = finish.pvpReasons
    if not pool or pool.honorableKills ~= 1 or not Positive(pool.honor) or not signals
        or signals["reward-unassigned-skirmish"] ~= 1 or window.hadKill or finish.restrictedPartyKills ~= 0
        or not context or #context.corpses ~= 1 or not addon.HonorFromChat
        or not ReadableFields(start, "sessionHK") or not ReadableFields(finish, "sessionHK")
        or not Number(start.sessionHK) or finish.sessionHK ~= start.sessionHK + 1 then return end
    local hkAt, honorAt, amount, lineID
    for _, row in ipairs(window.rewards) do
        if row.kind ~= "HONOR_CURRENCY_UPDATE" then
            if not Number(row.uptime) or row.uptime < start.uptime or row.uptime > finish.uptime
                or row.zone ~= start.zone or row.instanceType ~= start.instanceType
                or not row.player or row.player.guid ~= start.player.guid then return end
            if row.kind == "PLAYER_PVP_KILLS_CHANGED" then
                if not ReadableFields(row, "sessionHK") or row.unit ~= "player" or row.sessionHK ~= finish.sessionHK
                    or (hkAt and hkAt ~= row.uptime) then return end
                hkAt = row.uptime
            else
                local parsed = addon.HonorFromChat(row.message)
                if not ReadableFields(row, "message", "lineID") or not Positive(row.lineID)
                    or (lineID and (lineID ~= row.lineID or honorAt ~= row.uptime or amount ~= parsed)) then return end
                amount, honorAt, lineID = parsed, row.uptime, row.lineID
            end
        end
    end
    if amount ~= pool.honor then return end
    local deathAt = start.uptime + context.corpses[1].deathOffset
    if NearCorpse(deathAt, hkAt, honorAt) then return amount, hkAt - start.uptime, honorAt - start.uptime end
end

-- Each recovered award needs an unassigned batch decision, an HK increment,
-- a distinct chat line, a matching currency update and one nearby corpse.
-- Keep it at the encounter level, with no killer or rival attribution.
local function HistoricalOverlapRewards(pool, window, start, finish, context)
    local signals = finish.pvpReasons
    local hk = Number(start.sessionHK) and Number(finish.sessionHK) and finish.sessionHK - start.sessionHK
    if not pool or not Positive(hk) or not signals or signals["reward-unassigned-skirmish"] ~= hk
        or signals["reward-unassigned-opponent"] or window.hadKill or finish.restrictedPartyKills ~= 0
        or not context or #context.corpses ~= hk or not addon.HonorFromChat
        or not ReadableFields(start, "sessionHK") or not ReadableFields(finish, "sessionHK") then return end
    local hks, chat, lineIDs, currency = {}, {}, {}, {}
    for _, row in ipairs(window.rewards) do
        if not Number(row.uptime) or row.uptime < start.uptime or row.uptime > finish.uptime then return end
        if row.kind == "HONOR_CURRENCY_UPDATE" then
            if row.currencyID ~= addon.characterHonorCurrencyID or not ReadableFields(row, "quantityChange") or not Positive(row.quantityChange) then return end
            currency[#currency + 1] = row
        else
            if row.zone ~= start.zone or row.instanceType ~= start.instanceType or not row.player
                or row.player.guid ~= start.player.guid or not ReadableFields(row, "sessionHK") then return end
            local index = Number(row.sessionHK) and row.sessionHK - start.sessionHK
            if not index or index < 1 or index > hk or index % 1 ~= 0 then return end
            if row.kind == "PLAYER_PVP_KILLS_CHANGED" then
                if row.unit ~= "player" or (hks[index] and hks[index] ~= row.uptime) then return end
                hks[index] = row.uptime
            else
                if not ReadableFields(row, "message", "lineID") or not Positive(row.lineID)
                    or chat[index] or lineIDs[row.lineID] then return end
                chat[index], lineIDs[row.lineID] = row, true
            end
        end
    end
    if #currency ~= hk then return end
    local amount, used = 0, {}
    for index = 1, hk do
        local row, wallet = chat[index], currency[index]
        local honor = row and addon.HonorFromChat(row.message)
        if not Positive(honor) or honor ~= wallet.quantityChange or not hks[index]
            or math.abs(wallet.uptime - hks[index]) > 2
            or (index > 1 and hks[index] <= hks[index - 1]) then return end
        local match
        for _, corpse in ipairs(context.corpses) do
            if NearCorpse(start.uptime + corpse.deathOffset, hks[index], row.uptime) then
                if match or used[corpse] then return end
                match = corpse
            end
        end
        if not match then return end
        used[match], amount = true, amount + honor
    end
    return hk, amount
end

local function RecoveryKey(start)
    return table.concat({ start.session, start.combatSequence, start.uptime, start.time }, ":")
end

local function BuildRecoveredBattle(db, start, finish, evidence, links, context)
    local segment = { startedAt = start.time, endedAt = finish.time, offset = 0, duration = finish.uptime - start.uptime,
        startReason = "local-combat", endReason = "local-combat-ended", confirmedBy = "meter",
        reportMeter = addon.ReportMeterSnapshot(finish), meter = { scope = "aggregate", selection = finish.meterSelection,
            sessionID = finish.meterSessionID } }
    local battle = { startedAt = start.time, time = finish.time, zone = start.zone, origin = "world",
        allies = {}, enemies = {}, events = {}, observation = { coverage = "local", segments = { segment },
            playerState = context and context.localSurvivor and "alive" or nil,
            participation = { state = "finalized", boundary = "recovered-meter-window" }, assessment = {} } }
    if addon.ValidMapPosition(start.mapID, start.x, start.y) then
        battle.mapID, battle.x, battle.y = start.mapID, start.x, start.y
    end
    addon.RecordWorldMeterParticipant(battle, evidence.player[evidence.localID], evidence.faction)
    battle.allies[1].isSelf = true
    for _, link in ipairs(links) do
        addon.RecordWorldMeterParticipant(battle, link.attacker, evidence.faction)
        addon.RecordWorldMeterParticipant(battle, link.victim, evidence.faction)
        local rival = addon.Ledger.Add(db, link.victim.guid, link.victim.name)
        if rival and not addon.HasFullName(rival.displayName) then rival.displayName = link.victim.name end
    end
    addon.RecordMeterSourceTotals(segment, links)
    addon.RecordOutgoingWindowContext(battle, segment, 1, context, evidence.faction)
    return battle
end

function addon.RestoreMissingOutgoingSkirmishes(db, windows)
    if not windows then return end
    local battles = db.skirmishes or {}
    local candidates, unmatchedWindows = {}, 0
    for _, session in pairs(windows) do
        for _, window in pairs(session) do
            local finish = window.finish
            local reasons = finish and finish.pvpReasons
            if reasons and reasons["reward-unassigned-skirmish"] then unmatchedWindows = unmatchedWindows + 1 end
            local localUnit = window.start and window.start.player
            local me, faction = localUnit and localUnit.guid, localUnit and localUnit.faction
            if type(me) == "string" and me:match("^Player%-.+") and (faction == "Alliance" or faction == "Horde") then
                local start, finish, before, previous = RecoveredWindow(window, battles, me)
                local key = finish and RecoveryKey(start)
                if key and not (db.recoveredMeterWindows and db.recoveredMeterWindows[key]) then
                    local evidence = addon.NewMeterParticipantEvidence(finish.contacts, finish.petOwners or {}, faction, me)
                    local prefix = (finish.meterSessionID or 0) .. ":"
                    local prior = previous and session[previous.combatSequence]
                    local baseline = prior and prior.finish == previous and prior.start and SameOpenWorldRead(prior.start, start)
                        and Number(start.mapID) and prior.start.mapID == start.mapID and previous
                    local links, context, overlap = addon.MatchMeterSourceTotals(evidence, finish, {}, start.uptime, before,
                        finish.meterUpdates[prefix .. savedDamageDone], finish.meterUpdates[prefix .. savedEnemyTaken],
                        { previous = baseline, receivedUpdate = finish.meterUpdates[prefix .. savedDamageTaken] })
                    if links and #links > 0 and evidence.player[me] then
                        candidates[#candidates + 1] = { key = key, start = start, finish = finish, window = window,
                            evidence = evidence, links = links, context = context, overlap = overlap }
                    end
                end
            end
        end
    end
    table.sort(candidates, function(a, b) return a.start.time < b.start.time end)
    for index, item in ipairs(candidates) do
        local previous, following = candidates[index - 1], candidates[index + 1]
        if (not previous or previous.finish.time < item.start.time) and (not following or following.start.time > item.finish.time) then
            local battle = BuildRecoveredBattle(db, item.start, item.finish, item.evidence, item.links, item.context)
            local sequence = db.encounterSequence or 0
            repeat sequence = sequence + 1 until not battles["world:" .. sequence]
            battle.sequence = sequence
            db.encounterSequence, db.skirmishes = sequence, battles
            battles["world:" .. sequence] = battle
            item.window.owner = battle.observation.segments[1]
            db.recoveredMeterWindows = db.recoveredMeterWindows or {}
            db.recoveredMeterWindows[item.key] = true
            -- Only one candidate may claim the whole previously unmatched pool.
            if item.overlap then
                local hk, honor = HistoricalOverlapRewards(db.unassignedRewards, item.window, item.start, item.finish, item.context)
                if hk then addon.Ledger.MoveUnassignedRewards(db, battle, hk, honor) end
            elseif #candidates == 1 and unmatchedWindows == 1 then
                local honor, hkAt, honorAt = HistoricalRewards(db.unassignedRewards, item.window, item.start, item.finish, item.context)
                if honor then
                    local target = addon.OutgoingRewardOpponent(battle, battle.observation.segments[1],
                        item.context.rewardCorpse, hkAt, honorAt)
                    addon.Ledger.MoveUnassignedRewards(db, battle, 1, honor, target)
                end
            end
        end
    end
end

local function MatchLegacyMeterWindow(battle, segment, phase, windows, me)
    local report = segment.reportMeter
    local session = report and report.status == "sampled" and not report.areaChanged and not report.meterReset
        and windows[report.session]
    local window = session and session[report.combatSequence]
    local start, row = window and window.start, window and window.finish
    if not start or not row or window.owner ~= segment or not phase.finish or not Number(start.uptime) or not Number(row.uptime)
        or not ReadableFields(start, "availableSessions") or start.time ~= (segment.localCombatAt or segment.startedAt)
        or row.time ~= segment.endedAt or not Number(report.uptime) or report.uptime ~= row.uptime or report.time ~= row.time
        or not row.player or row.player.guid ~= me or not start.player or start.player.guid ~= me
        or not row.status or row.status.meter ~= "sampled" or row.status.meterWindow == "previous-window-pending"
        or type(row.contacts) ~= "table" or type(row.meter) ~= "table"
        or type(row.meterEvidence) ~= "table" or type(row.meterUpdates) ~= "table"
        or row.meterSelection ~= report.meterSelection or row.meterSessionID ~= report.meterSessionID then return end
    local candidates = row.newMeterSessionIDs
    if type(candidates) ~= "table" or (row.meterSelection == "current-fallback" and (#candidates ~= 0 or row.meterSessionID))
        or (row.meterSelection == "new-archived" and (#candidates ~= 1 or not Number(row.meterSessionID)
            or candidates[1] ~= row.meterSessionID))
        or (row.meterSelection ~= "new-archived" and row.meterSelection ~= "current-fallback") then return end
    local meter = segment.meter
    if meter and (meter.selection ~= row.meterSelection or meter.sessionID ~= row.meterSessionID) then return end
    local instance = battle.origin == "battleground" and "pvp" or "none"
    if row.instanceType ~= instance or start.instanceType ~= instance or start.zone ~= battle.zone or row.zone ~= battle.zone
        or (instance == "pvp" and (not battle.instanceMapID or row.instanceMapID ~= battle.instanceMapID
            or start.instanceMapID ~= battle.instanceMapID)) then return end
    if not Number(segment.duration) then return end
    local lead = segment.duration - (row.uptime - start.uptime)
    if math.abs(lead) > 0.001 and (lead < 0 or lead > 0.5 or instance ~= "none"
        or segment.startReason ~= "harmful-aura" or segment.confirmedBy ~= "harmful-aura"
        or not Number(start.mapID) or start.mapID ~= battle.mapID or segment.localCombatAt ~= start.time) then return end
    local previous = window.previous
    local before = previous and previous.combatSequence == row.combatSequence - 1
        and session[previous.combatSequence].finish == previous and previous.instanceType == instance
        and previous.instanceMapID == row.instanceMapID and previous.zone == row.zone and previous.player
        and previous.player.guid == me and previous.uptime
    local prior = before and session[previous.combatSequence]
    local baseline = prior and prior.start and SameOpenWorldRead(prior.start, start)
        and Number(start.mapID) and prior.start.mapID == start.mapID and previous
    return row, start.uptime, before, window, baseline, math.abs(lead) > 0.001
end

function addon.RestoreMeterSourceTotals(battle, windows, recovered)
    if not windows or battle.manual then return end
    local me
    for _, player in ipairs(battle.allies) do if player.isSelf then me = player.id; break end end
    if not me then return end
    local changed
    for _, phase in ipairs(addon.SkirmishDeathEvidence.Segments(battle)) do
        local segment = phase.evidence
        local report = segment.reportMeter
        local session = report and windows[report.session]
        local window = session and session[report.combatSequence]
        local successor = window and session[report.combatSequence + 1]
        if window and window.owner == segment and successor and successor.owner == nil and not successor.hadKill
            and successor.previous == window.finish and window.previous and window.start
            and window.previous.combatSequence == report.combatSequence - 1
            and session[window.previous.combatSequence].finish == window.previous
            and window.start.player and SameOpenWorldRead(window.previous, window.start)
            and addon.RestoreSupersededMeter(battle, segment, window.start, window.finish,
                successor.start, successor.finish, window.previous.uptime) then changed = true end
        local row, start, previousEnd, window, baseline, auraLead = MatchLegacyMeterWindow(battle, segment, phase, windows, me)
        local faction = row and row.player.faction
        if faction == "Alliance" or faction == "Horde" then
            local evidence = addon.NewMeterParticipantEvidence(row.contacts, row.petOwners or {}, faction, me)
            local prefix = (row.meterSessionID or 0) .. ":"
            local links, context = addon.MatchMeterSourceTotals(evidence, row, addon.MeterSegmentVictims(battle, segment), start, previousEnd,
                row.meterUpdates[prefix .. savedDamageDone], row.meterUpdates[prefix .. savedEnemyTaken],
                { previous = baseline, receivedUpdate = row.meterUpdates[prefix .. savedDamageTaken],
                    auraTargets = addon.MeterSegmentAuraTargets(battle, segment, me), auraLead = auraLead })
            if links and #links > 0 then
                segment.meter = segment.meter or { scope = "aggregate", selection = row.meterSelection, sessionID = row.meterSessionID }
                if addon.RecordMeterSourceTotals(segment, links, phase.links) then
                    local participants = {}
                    for _, unit in ipairs(battle.allies) do participants[unit.id] = true end
                    for _, link in ipairs(links) do
                        local unit = link.attacker
                        if not participants[unit.guid] then
                            addon.RecordWorldMeterParticipant(battle, unit, faction)
                            participants[unit.guid] = true
                        end
                    end
                    changed = true
                end
                -- Older builds already moved this exact award from the journal
                -- onto the recovered battle. Reclassify that bucket in place.
                local participation = battle.observation.participation
                if recovered and recovered[RecoveryKey(window.start)] == true and #battle.observation.segments == 1
                    and row.status.meterWindow == "no-linked-pvp"
                    and participation and participation.boundary == "recovered-meter-window" then
                    local place = window.start
                    if battle.mapID == nil and battle.x == nil and battle.y == nil
                        and addon.ValidMapPosition(place.mapID, place.x, place.y) then
                        battle.mapID, battle.x, battle.y = place.mapID, place.x, place.y
                    end
                    local honor, hkAt, honorAt = HistoricalRewards(battle.unassignedRewards, window, window.start, row, context)
                    if honor then
                        local target = addon.OutgoingRewardOpponent(battle, segment, context.rewardCorpse, hkAt, honorAt)
                        if target then addon.Ledger.MoveUnassignedRewards(battle, battle, 1, honor, target) end
                    end
                end
            end
        end
    end
    return changed
end
