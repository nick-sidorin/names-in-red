local _, addon = ...
local Ledger, Number = addon.Ledger, addon.SkirmishDeathEvidence.IsNumber

local function Index(diagnostics, battles)
    if type(diagnostics) ~= "table" or diagnostics.version ~= 1 or type(diagnostics.rows) ~= "table" then return end
    local sessions = {}
    for _, row in ipairs(diagnostics.rows) do
        if type(row) == "table" and Number(row.session) and Number(row.combatSequence)
            and (row.kind == "COMBAT_START" or row.kind == "COMBAT_END" or row.kind == "RECAP"
                or row.kind == "PLAYER_DEAD" or row.kind == "PLAYER_ALIVE" or row.kind == "PLAYER_UNGHOST") then
            local session = sessions[row.session] or {}
            sessions[row.session] = session
            local window = session[row.combatSequence] or { recaps = {}, life = {} }
            session[row.combatSequence] = window
            if row.kind == "RECAP" then
                window.recaps[#window.recaps + 1] = row
            elseif row.kind == "PLAYER_DEAD" or row.kind == "PLAYER_ALIVE" or row.kind == "PLAYER_UNGHOST" then
                window.life[#window.life + 1] = row
            else
                window[row.kind] = window[row.kind] == nil and row or false
            end
        end
    end
    if not next(sessions) then return end
    for id, battle in pairs(battles) do
        local observation = type(battle) == "table" and battle.observation
        local segments = type(observation) == "table" and observation.segments
        for _, segment in ipairs(type(segments) == "table" and segments or {}) do
            local report = type(segment) == "table" and segment.reportMeter
            local session = report and sessions[report.session]
            local window = session and session[report.combatSequence]
            if window then
                window.owner = window.owner == nil and id or false
            end
        end
    end
    return sessions
end

local function Roster(battle)
    local sides, enemies, me = {}, {}, nil
    for _, side in ipairs({ "allies", "enemies" }) do
        if type(battle[side]) ~= "table" then return end
        for _, unit in ipairs(battle[side]) do
            local id = type(unit) == "table" and unit.id
            if type(id) ~= "string" or not id:match("^Player%-.+") or sides[id] then return end
            sides[id] = side
            if side == "enemies" and unit.rivalID == id then enemies[id] = true end
            if unit.isSelf then
                if me or side ~= "allies" then return end
                me = id
            end
        end
    end
    return me, enemies, sides
end

local function MatchRecord(id, battle, window)
    if type(id) ~= "string" or not id:match("^world:%d+$") or not window or window.owner ~= id
        or type(battle) ~= "table" or battle.manual or battle.outcome or not Number(battle.time)
        or battle.origin ~= "world" or type(battle.captureRevision) ~= "string" or type(battle.events) ~= "table" then return end
    local observation = battle.observation
    if type(observation) ~= "table" or type(observation.segments) ~= "table" or #observation.segments ~= 1
        or type(observation.assessment) ~= "table" or type(observation.participation) ~= "table"
        or observation.participation.state ~= "finalized" then return end
    local segment = observation.segments[1]
    local me, enemies, sides = Roster(battle)
    if not me or not next(enemies) or type(segment) ~= "table" or segment.offset ~= 0
        or segment.endReason ~= "local-combat-ended" then return end
    local start, finish, report = window.COMBAT_START, window.COMBAT_END, segment.reportMeter
    if not start or not finish or not report or not Number(start.uptime) or not Number(finish.uptime)
        or not Number(segment.duration) or start.uptime >= finish.uptime
        or not start.player or start.player.guid ~= me or not finish.player or finish.player.guid ~= me
        or start.instanceType ~= "none" or finish.instanceType ~= "none" or start.zone ~= battle.zone or finish.zone ~= battle.zone
        or (start.mapID and start.mapID ~= battle.mapID) or (finish.mapID and finish.mapID ~= battle.mapID)
        or start.time ~= battle.startedAt or start.time ~= segment.startedAt or finish.time ~= segment.endedAt
        or report.time ~= finish.time or report.uptime ~= finish.uptime
        or finish.areaChanged or finish.meterReset or report.areaChanged or report.meterReset or not finish.status
        or report.meterSelection ~= finish.meterSelection or report.meterSessionID ~= finish.meterSessionID
        or type(finish.contacts) ~= "table" then return end

    local preRoll = segment.duration - (finish.uptime - start.uptime)
    if segment.startReason == "local-combat" and math.abs(preRoll) <= 0.05 then
        preRoll = 0
    elseif segment.startReason ~= "harmful-aura" or segment.confirmedBy ~= "harmful-aura"
        or segment.localCombatAt ~= start.time or preRoll < 0 or preRoll > 0.25 then return end
    local sampled = report.status == "sampled" and finish.status.meter == "sampled"
    if not sampled and (report.status ~= "interrupted" or finish.status.meter ~= "interrupted"
        or finish.status.meterInterruption ~= "superseded") then return end
    return { id = id, battle = battle, segment = segment, start = start, finish = finish,
        me = me, enemies = enemies, sides = sides, preRoll = preRoll, sampled = sampled }
end

local function Contact(row, id, field, at, reason)
    local contact = row.contacts[id]
    local unit = contact and contact[field]
    if unit and unit.guid == id and unit.isPlayer == true and unit.uptime == at and unit.reason == reason
        and unit.status and unit.status.dead == "readable" and unit.status.guid == "readable" then return unit end
end

local function MatchedRecap(window, record, event, enemy)
    local stamp = record.start.uptime - record.preRoll + event.offset
    for _, row in ipairs(window.recaps) do
        if row.status and row.status.events == "readable" and row.instanceType == "none" and row.zone == record.battle.zone
            and Number(row.uptime) and row.uptime >= stamp - 0.05 and row.uptime - stamp <= addon.SkirmishDeathEvidence.lateWindowGrace then
            local hit = row.events and row.events[1]
            if hit and hit.status and hit.status.row == "readable" and hit.status.sourceGUID == "readable"
                and hit.status.timestamp == "readable" and hit.status.overkill == "readable" and hit.sourceGUID == enemy
                and hit.timestamp == event.recapTimestamp and Number(hit.overkill) and hit.overkill >= 0
                and Ledger.IsDeathRecapDamage(hit.event) then return true end
        end
    end
end

local function CanShift(timeline, events)
    local previous = -math.huge
    for _, item in ipairs(timeline or {}) do
        if type(item) ~= "table" or not Number(item.offset) or item.offset < previous
            or events and item.segmentIndex ~= 1 then return end
        previous = item.offset
    end
    return true
end

local function ContactTargets(unit, id)
    return unit and unit.targetGUID == id and unit.status.targetGUID == "readable"
end

local function GapContact(first, second, enemy, self, localEntry, event, gap, priorShape)
    local me = first.me
    local exit = Contact(first.finish, enemy, "latest", first.finish.uptime, "combat-end")
    local entry = Contact(second.finish, enemy, "initial", second.start.uptime, "combat-start")
    if not ContactTargets(exit, me) or exit.opponent ~= true or exit.status.inCombat ~= "readable"
        or not ContactTargets(entry, me) or entry.opponent ~= true or entry.dead ~= false then return end
    local pursuing = exit.inCombat == false
    local wasActive = entry.inCombat == true and entry.status.inCombat == "readable"
    local mutual = ContactTargets(localEntry, enemy) and localEntry.dead == false and localEntry.inCombat == true
        and localEntry.status.inCombat == "readable" and type(entry.inCombat) == "boolean"
        and entry.status.inCombat == "readable"
    local legacyContact = priorShape and (not pursuing or wasActive)
    local canUseMutual = mutual and Number(first.battle.mapID)
        and first.start.mapID == first.battle.mapID and second.start.mapID == first.battle.mapID
    if not legacyContact and not canUseMutual then return end
    if pursuing and (not localEntry or localEntry.dead ~= false) then return end
    if not pursuing and (first.battle.personalOutcome.outcome ~= "unknown"
        or not addon.FitsWorldCombatGap(gap, event.offset)) then return end

    local closing = { [me] = { dead = self.dead, combat = self.inCombat },
        [enemy] = { dead = exit.dead, combat = exit.inCombat, targetID = exit.targetGUID } }
    return addon.OpenWorldGapPair(first.battle, closing, me, enemy, pursuing), canUseMutual and not legacyContact
end

local function ProvenGap(first, second, laterWindow)
    local a, b = first.battle, second.battle
    local gap = second.start.uptime - first.finish.uptime
    local boundary, outcome = a.observation.participation, a.personalOutcome
    if first.me ~= second.me or a.captureRevision ~= b.captureRevision or a.zone ~= b.zone
        or a.mapID ~= b.mapID or not Number(a.sequence) or b.sequence ~= a.sequence + 1
        or first.segment.observationStopped or not outcome
        or (outcome.outcome ~= "unknown" and not (outcome.outcome == "draw" and outcome.reason == "observed-disengagement"))
        or boundary.boundary ~= "quiet-timeout" or not Number(boundary.closedAt)
        or boundary.closedAt <= b.startedAt or first.segment.localNpcPressure or first.segment.localNpcDamage
        or not addon.FitsWorldCombatGap(gap) or gap < second.preRoll
        or not CanShift(a.events, true) or not CanShift(b.events, true)
        or not CanShift(a.observation.life) or not CanShift(b.observation.life) then return end
    for id, side in pairs(first.sides) do
        if second.sides[id] and second.sides[id] ~= side then return end
    end
    -- The local character must still be in the same life across the gap.
    local nextStart = second.start.uptime - first.start.uptime + first.preRoll - second.preRoll
    for _, life in ipairs(a.observation.life or {}) do
        if life.state ~= "alive" or life.offset > nextStart then return end
    end

    local me = first.me
    local self = Contact(first.finish, me, "latest", first.finish.uptime, "combat-end")
    local localEntry = Contact(second.finish, me, "initial", second.start.uptime, "combat-start")
    if not self or self.dead ~= false or self.inCombat ~= false or self.status.inCombat ~= "readable" then return end

    local priorShape = #a.allies == 1 and #a.enemies == 1 and #b.allies == 1 and #b.enemies == 1
        and #a.events == 0 and #(a.observation.life or {}) == 0 and #b.events == 1
        and first.preRoll == 0 and second.preRoll == 0 and first.sampled and second.sampled
    for index, event in ipairs(b.events) do
        local enemy = event.actorID
        local inWindow = event.offset >= 0 and event.offset <= second.segment.duration + addon.SkirmishDeathEvidence.lateWindowGrace
        local recap = inWindow and event.targetID == me and addon.SkirmishDeathEvidence.EventRecap(b, event, index)
        if recap and Number(recap.recapTimestamp) and recap.recapTimestamp > boundary.closedAt then
            if recap.nonPvPFinisher then
                for _, episode in ipairs(addon.AnalyzeSkirmishLives(b).episodes) do
                    if episode.event == event then enemy = episode.nonPvPContributor end
                end
            end
            if first.enemies[enemy] and second.enemies[enemy] and addon.SegmentLocalHostility(first.segment, me, enemy) then
                local continued, mutual = GapContact(first, second, enemy, self, localEntry, event, gap, priorShape)
                if continued then
                    local secondHostility = addon.SegmentLocalHostility(second.segment, me, enemy)
                    if recap.nonPvPFinisher and secondHostility then return gap end
                    if (mutual or secondHostility) and event.kind == "kill" and event.source == "death-recap"
                        and not second.segment.localNpcPressure and not second.segment.localNpcDamage
                        and MatchedRecap(laterWindow, second, event, enemy) then return gap end
                end
            end
        end
    end
end

-- Aura-only segments have no native combat sequence or uptime. Match the
-- immediate journal successor to its owned native window, with the same
-- recorded position and both sides still focused on the same living pair.
local function ProvenAuraPrelude(a, second, session)
    local b, start, me = second.battle, second.start, second.me
    if type(a) ~= "table" or a.manual or a.outcome or a.captureRevision ~= b.captureRevision
        or not Number(a.sequence) or b.sequence ~= a.sequence + 1 or a.zone ~= b.zone
        or not Number(a.mapID) or a.mapID ~= b.mapID or start.mapID ~= a.mapID
        or not addon.ValidMapPosition(a.mapID, a.x, a.y) or a.x ~= start.x or a.y ~= start.y
        or not Number(a.startedAt) or not a.personalOutcome or a.personalOutcome.outcome ~= "unknown" then return end
    local observation = a.observation
    local segment = observation and observation.segments and observation.segments[1]
    local boundary = observation and observation.participation
    local localID, enemies = Roster(a)
    local enemy = enemies and next(enemies)
    if localID ~= me or not enemy or not second.enemies[enemy] or not segment
        or not boundary or boundary.state ~= "finalized" or boundary.boundary ~= "quiet-timeout"
        or not Number(boundary.closedAt) or boundary.closedAt <= b.startedAt
        or segment.reportMeter or segment.offset ~= 0 or segment.startedAt ~= a.startedAt or not Number(segment.endedAt)
        or segment.endedAt < a.startedAt or segment.endedAt >= b.startedAt
        or not addon.WorldAuraPrelude(a, segment, me, enemy)
        or not addon.SegmentLocalHostility(second.segment, me, enemy)
        or not CanShift(b.events, true) or not CanShift(b.observation.life) then return end
    local shift = b.startedAt - a.startedAt - second.preRoll
    local gap = shift - segment.duration
    if not addon.FitsWorldCombatGap(gap) or not addon.FitsWorldCombatGap(b.startedAt - segment.endedAt) then return end
    for _, window in pairs(session) do
        if window.COMBAT_START ~= start then
            local prior, finish = window.COMBAT_START, window.COMBAT_END
            if (prior and Number(prior.time) and prior.time >= a.startedAt and prior.time <= start.time)
                or (finish and Number(finish.time) and finish.time >= a.startedAt and finish.time <= start.time)
                or (prior and finish and Number(prior.time) and Number(finish.time)
                    and prior.time < a.startedAt and finish.time > start.time) then return end
        end
    end
    local sample = observation.assessment and observation.assessment.first
    if not sample or not Number(sample.offset) or sample.offset < segment.duration or sample.offset >= shift
        or not Number(sample.at) or sample.at < segment.endedAt or sample.at > start.time
        or type(sample.units) ~= "table" then return end
    local opponent = sample.units[enemy]
    local focus = opponent and opponent.targetID
    if second.sides[focus] ~= "allies" then return end
    local entry = {}
    for _, id in ipairs({ me, enemy, focus }) do
        local unit = Contact(second.finish, id, "initial", start.uptime, "combat-start")
        if not unit or unit.opponent ~= (id == enemy) or unit.status.opponent ~= "readable"
            or unit.status.inCombat ~= "readable" or unit.status.targetGUID ~= "readable" then return end
        entry[id] = { dead = unit.dead, combat = unit.inCombat, targetID = unit.targetGUID }
    end
    if addon.WorldAuraFocus(sample.units, entry, me, enemy) then
        return { battle = a, segment = segment }, gap, shift
    end
end

-- Allow the half-second aura-only window and timer jitter.
local terminalGrace = 0.55

local function TerminalRecap(window, signal, event)
    if not Number(signal.deathSequence) then return end
    local matched
    for _, row in ipairs(window.recaps) do
        if row.deathSequence == signal.deathSequence and row.zone == signal.zone and row.instanceType == "none"
            and Number(row.uptime) and row.uptime >= signal.uptime
            and row.uptime - signal.uptime <= addon.SkirmishDeathEvidence.lateWindowGrace
            and row.status and row.status.events == "readable" then
            local hit = row.events and row.events[1]
            local status = hit and hit.status
            if status and status.row == "readable" and status.sourceGUID == "readable"
                and status.timestamp == "readable" and status.overkill == "readable"
                and Number(hit.overkill) and hit.overkill >= 0 and Ledger.IsDeathRecapDamage(hit.event) then
                if hit.sourceGUID ~= event.actorID or hit.timestamp ~= event.recapTimestamp then return end
                matched = true
            end
        end
    end
    return matched
end

-- A standalone aura fragment has no meter ownership of its own.
local function TerminalFragment(first, fragment)
    local battle, me = first.battle, first.me
    if not Number(battle.mapID) or first.start.mapID ~= battle.mapID
        or not battle.personalOutcome or battle.personalOutcome.outcome ~= "loss"
        or #battle.events ~= 1 or type(fragment) ~= "table" or fragment.origin ~= "world"
        or not Number(battle.sequence) or fragment.sequence ~= battle.sequence + 1
        or fragment.manual or fragment.outcome or fragment.captureRevision ~= battle.captureRevision
        or fragment.zone ~= battle.zone or fragment.mapID ~= battle.mapID
        or fragment.startedAt ~= first.finish.time
        or fragment.rewards or fragment.unassignedRewards or fragment.combatDiagnostics
        or not fragment.personalOutcome or fragment.personalOutcome.outcome ~= "unknown" then return end

    local lethal = battle.events[1]
    local enemy = lethal.actorID
    local self, enemies = Roster(fragment)
    if lethal.kind ~= "kill" or lethal.source ~= "death-recap" or lethal.targetID ~= me
        or lethal.segmentIndex ~= 1 or not Number(lethal.recapTimestamp) or not Number(lethal.offset)
        or math.abs(lethal.offset - first.segment.duration) > 0.05
        or not first.enemies[enemy] or self ~= me or not enemies[enemy]
        or #fragment.allies ~= 1 or #fragment.enemies ~= 1 then return end

    local observation = fragment.observation
    local segments = observation and observation.segments
    local segment = segments and segments[1]
    if not segment or #segments ~= 1 or segment.offset ~= 0 or segment.startedAt ~= fragment.startedAt
        or segment.localCombatAt or segment.reportMeter or segment.meter or segment.combatAggregates
        or segment.contributionLinks or segment.observationStopped or segment.localNpcDamage or segment.localNpcPressure
        or segment.startReason ~= "harmful-aura" or segment.confirmedBy ~= "harmful-aura"
        or segment.endReason ~= "local-observation-ended" or not Number(segment.endedAt)
        or segment.endedAt < segment.startedAt or segment.endedAt > segment.startedAt + 1
        or not Number(segment.duration) or segment.duration <= 0 or segment.duration > terminalGrace then return end
    local action = segment.actions and segment.actions[1]
    local duplicate = fragment.events and fragment.events[1]
    local life = observation.life or {}
    local originalLife = battle.observation.life or {}
    local originalDeath, death, release = originalLife[#originalLife], life[1], life[2]
    if not action or #segment.actions ~= 1 or action.kind ~= "harmful-aura" or action.actorID ~= me
        or action.targetID ~= enemy or action.first ~= 0 or action.last ~= 0 or action.count ~= 1
        or not duplicate or #fragment.events ~= 1 or duplicate.kind ~= "death" or duplicate.source ~= "player-dead"
        or duplicate.actorID or duplicate.recapTimestamp or duplicate.pvpLinked or duplicate.observedDead ~= true
        or duplicate.targetID ~= me or duplicate.segmentIndex ~= 1
        or not Number(duplicate.offset) or duplicate.offset <= 0 or duplicate.offset > segment.duration
        or not originalDeath or originalDeath.state ~= "dead" or originalDeath.source ~= "player-dead"
        or originalDeath.offset ~= lethal.offset or not death or death.state ~= "dead"
        or death.source ~= "player-dead" or death.at ~= duplicate.time or death.offset ~= duplicate.offset
        or #life > 2 or release and (release.state ~= "ghost" or release.source ~= "released-spirit"
            or not Number(release.offset) or release.offset <= death.offset) then return end
    return lethal, originalDeath, duplicate, action, release
end

local function MatchTerminalSignals(window, first, lethal, original, duplicate, release)
    local start, finish = first.start.uptime, first.finish.uptime
    local earlier, later, ghost, returnAt
    for _, row in ipairs(window.life) do
        local unit = row.player
        if row.zone == first.battle.zone and row.instanceType == "none" and Number(row.uptime) then
            local self = unit and unit.guid == first.me and unit.status and unit.status.guid == "readable"
            if row.kind == "PLAYER_DEAD" then
                if self and unit.dead == true and unit.status.dead == "readable" then
                    if row.time == original.at and math.abs(row.uptime - finish) <= 0.05 then
                        if earlier then return end
                        earlier = row
                    elseif row.time == duplicate.time and row.uptime > finish and row.uptime - finish <= terminalGrace then
                        if later then return end
                        later = row
                    end
                end
            elseif row.uptime > finish then
                if self and release and row.kind == "PLAYER_ALIVE" and unit.ghost == true
                    and unit.status.ghost == "readable" and row.time == release.at then
                    if ghost then return end
                    ghost = row
                else
                    returnAt = math.min(returnAt or math.huge, row.uptime)
                end
            end
        end
    end
    if not earlier or not later or not Number(earlier.deathSequence) or later.deathSequence ~= earlier.deathSequence + 1
        or returnAt and returnAt <= later.uptime
        or not TerminalRecap(window, earlier, lethal) or not TerminalRecap(window, later, lethal) then return end
    local auraAt = later.uptime - duplicate.offset
    if auraAt < finish - 0.05 or auraAt - finish > terminalGrace then return end
    if release and (not ghost or returnAt and returnAt <= ghost.uptime
        or math.abs(auraAt + release.offset - ghost.uptime) > 0.05) then return end
    return auraAt - start + first.preRoll
end

local function RestoreTerminalFragment(battles, first, window, session)
    local sequence = first.battle.sequence
    if not Number(sequence) then return end
    local id = "world:" .. (sequence + 1)
    local lethal, original, duplicate, action, release = TerminalFragment(first, battles[id])
    if not lethal then return end
    local offset = MatchTerminalSignals(window, first, lethal, original, duplicate, release)
    if not offset then return end
    for _, candidate in pairs(session) do
        local start = candidate.COMBAT_START
        if start == false or start and Number(start.uptime) and start.uptime >= first.finish.uptime
            and start.uptime <= first.start.uptime - first.preRoll + offset + duplicate.offset then return end
    end
    action.first, action.last = offset, offset
    local actions = first.segment.actions or {}
    actions[#actions + 1] = action
    first.segment.actions = actions
    if release then
        local life = first.battle.observation.life
        release.offset = release.offset + offset
        life[#life + 1] = release
    end
    battles[id] = nil
end

local function Append(a, b)
    for _, item in ipairs(b or {}) do a[#a + 1] = item end
end

local function MergeDiagnostics(before, after)
    if not before then return after end
    if not after then return before end
    local count = (before.windowsDropped or 0) + #before.windows
    for _, window in ipairs(after.windows) do window.index = count + window.index end
    Append(before.windows, after.windows)
    Append(before.recaps, after.recaps)
    before.windowsDropped = (before.windowsDropped or 0) + (after.windowsDropped or 0)
    before.recapsDropped = (before.recapsDropped or 0) + (after.recapsDropped or 0)
    return before
end

local function ShiftEnding(state, shift)
    for _, field in ipairs({ "first", "last", "lateFirst", "lateLast", "lastAction" }) do
        local sample = state[field]
        if sample and Number(sample.offset) then sample.offset = sample.offset + shift end
    end
    for _, field in ipairs({ "returnedAt", "lifeChangedAt", "lastMeterActivity" }) do
        if Number(state[field]) then state[field] = state[field] + shift end
    end
    for actor, offset in pairs(state.offense or {}) do
        if Number(offset) then state.offense[actor] = offset + shift end
    end
    for _, pressure in pairs(state.pressure or {}) do
        if Number(pressure.offset) then pressure.offset = pressure.offset + shift end
    end
end

local function MergeRoster(before, after)
    local known = {}
    for _, unit in ipairs(before) do known[unit.id] = unit end
    for _, unit in ipairs(after) do
        local original = known[unit.id]
        if original then
            for key, value in pairs(unit) do
                if original[key] == nil then original[key] = value end
            end
        else
            before[#before + 1] = unit
        end
    end
end

local function MergeEvents(a, b, shift)
    local events, recaps = {}, {}
    local firstIndex, secondIndex = 1, 1
    while firstIndex <= #a.events or secondIndex <= #b.events do
        local before, after = a.events[firstIndex], b.events[secondIndex]
        local event, proof
        if before and (not after or before.offset <= after.offset + shift) then
            event = before
            proof = a.recoveredDeathRecaps and a.recoveredDeathRecaps[firstIndex]
            firstIndex = firstIndex + 1
        else
            event = after
            proof = b.recoveredDeathRecaps and b.recoveredDeathRecaps[secondIndex]
            event.offset, event.segmentIndex = event.offset + shift, 2
            if proof then proof.offset = proof.offset + shift end
            secondIndex = secondIndex + 1
        end
        events[#events + 1] = event
        recaps[#events] = proof
    end
    a.events, a.recoveredDeathRecaps = events, next(recaps) and recaps or nil
end

local function Merge(battles, first, second, gap, auraShift)
    local a, b = first.battle, second.battle
    local previous, observation = a.observation, b.observation
    local shift = auraShift or second.start.uptime - first.start.uptime + first.preRoll - second.preRoll
    a.recoveredContinuation = { id = second.id, gap = gap, assessment = previous.assessment, participation = previous.participation,
        coverage = previous.coverage, playerState = previous.playerState, visibilityGap = previous.visibilityGap }
    second.segment.offset = shift
    second.segment.continuation = auraShift and "recovered-aura-prelude" or "recovered-combat-gap"
    for id, offset in pairs(second.segment.localDeathWitnesses or {}) do second.segment.localDeathWitnesses[id] = offset + shift end
    table.insert(observation.segments, 1, first.segment)
    local life = previous.life or {}
    for _, state in ipairs(observation.life or {}) do state.offset = state.offset + shift end
    Append(life, observation.life)
    observation.life = life
    observation.visibilityGap = previous.visibilityGap or observation.visibilityGap
    ShiftEnding(observation.assessment, shift)
    ShiftEnding(observation.participation, shift)
    MergeEvents(a, b, shift)
    a.observation, a.resolution = observation, b.resolution
    a.time, a.personalOutcome = math.max(a.time, b.time), nil
    MergeRoster(a.allies, b.allies)
    MergeRoster(a.enemies, b.enemies)
    if b.rewards then
        a.rewards = a.rewards or {}
        for id, reward in pairs(b.rewards) do Ledger.AddRewards(a.rewards, id, reward.honorableKills or 0, reward.honor or 0) end
    end
    local unassigned = b.unassignedRewards
    if unassigned then Ledger.AddRewards(a, "unassignedRewards", unassigned.honorableKills or 0, unassigned.honor or 0) end
    a.combatDiagnostics = MergeDiagnostics(a.combatDiagnostics, b.combatDiagnostics)
    battles[second.id] = nil
end

-- Repair proven terminal artifacts, native combat gaps, and independently observed aura preludes.
function addon.RestoreSplitSkirmishes(battles, diagnostics)
    local sessions = Index(diagnostics, battles)
    for _, session in pairs(sessions or {}) do
        for _, window in pairs(session) do
            local first = window.owner and MatchRecord(window.owner, battles[window.owner], window)
            if first then RestoreTerminalFragment(battles, first, window, session) end
        end
    end
    for _, session in pairs(sessions or {}) do
        for sequence, window in pairs(session) do
            local later = session[sequence + 1]
            if window.owner and later and later.owner and window.owner ~= later.owner then
                local first = MatchRecord(window.owner, battles[window.owner], window)
                local second = MatchRecord(later.owner, battles[later.owner], later)
                local gap = first and second and ProvenGap(first, second, later)
                if gap then Merge(battles, first, second, gap) end
            end
        end
    end
    for _, session in pairs(sessions or {}) do
        for _, window in pairs(session) do
            local second = window.owner and MatchRecord(window.owner, battles[window.owner], window)
            local sequence = second and second.battle.sequence
            if Number(sequence) then
                local first, gap, shift = ProvenAuraPrelude(battles["world:" .. (sequence - 1)], second, session)
                if first then Merge(battles, first, second, gap, shift) end
            end
        end
    end
end
