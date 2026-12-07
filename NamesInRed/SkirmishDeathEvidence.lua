local _, addon = ...
local DeathEvidence = { timedActionAge = 12, lateWindowGrace = 2.5 }
addon.SkirmishDeathEvidence = DeathEvidence

local meterHostile = { DamageDone = true, DamageTaken = true, EnemyDamageTaken = true, Interrupts = true, Dispels = true }
local meterDamage = { DamageDone = true, DamageTaken = true, EnemyDamageTaken = true }
local lateEvent = DeathEvidence.lateWindowGrace

function DeathEvidence.IsNumber(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
end

function DeathEvidence.Opponents(sides, a, b)
    return sides[a] and sides[b] and sides[a] ~= sides[b]
end

function DeathEvidence.IsHostileMeterLink(link)
    return meterHostile[link.category] and link.petEndpoint ~= "target"
end

function DeathEvidence.IsCreatureSource(id)
    return type(id) == "string" and id:match("^Creature%-.+") ~= nil
end

function DeathEvidence.IsLocalDeathSignal(source)
    return source == "player-dead" or source == "PLAYER_DEAD"
end

local Number = DeathEvidence.IsNumber

function DeathEvidence.SegmentStart(battle, segment)
    if Number(segment.offset) then return segment.offset end
    if Number(segment.startedAt) and Number(battle.startedAt) then
        local start = segment.startedAt - battle.startedAt
        if Number(start) then return start end
    end
end

-- COMBATLOG_OBJECT_REACTION_HOSTILE, CONTROL_PLAYER and TYPE_PET.
-- Require the exact reaction/control/type values on a readable Pet GUID.
function DeathEvidence.IsHostilePet(id, flags)
    return type(id) == "string" and id:match("^Pet%-.+") ~= nil and Number(flags)
        and flags >= 0 and flags <= 0xFFFFFFFF and flags == math.floor(flags) and bit
        and bit.band(flags, 0xFFF0) == 0x1140
end

function DeathEvidence.PetFinisher(row)
    local read = addon.Readable
    local id, flags = read(row.sourceGUID), read(row.sourceFlags)
    local effect, amount, overkill = read(row.event), read(row.amount), read(row.overkill)
    if not DeathEvidence.IsHostilePet(id, flags) or not addon.Ledger.IsDeathRecapDamage(effect)
        or not Number(amount) or amount <= 0 or not Number(overkill) or overkill < 0 then return end
    local hp, stamp = read(row.currentHP), read(row.timestamp)
    if not Number(stamp) or stamp <= 0 then return end
    return { sourceID = id, sourceName = addon.ManualName(read(row.sourceName)),
        flags = flags, effect = effect, amount = amount, overkill = overkill, timestamp = stamp,
        currentHP = Number(hp) and hp or nil }
end

function DeathEvidence.EventRecap(battle, event, index)
    if Number(event.recapTimestamp) then return event end
    local recovered = battle.recoveredDeathRecaps and battle.recoveredDeathRecaps[index]
    if recovered and recovered.targetID == event.targetID and recovered.time == event.time
        and recovered.offset == event.offset then return recovered end
end

local function MeterLinks(segment)
    if segment.contributionLinks then return segment.contributionLinks end
    -- Older accepted samples carry amounts and a separate qualification
    -- summary. Use exact category scope only when both survived.
    local report, meter = segment.reportMeter, segment.meter
    local accepted = {}
    if not report or not meter or not meter.selection or report.status ~= "sampled" or report.areaChanged or report.meterReset
        or report.meterSelection ~= meter.selection or report.meterSessionID ~= meter.sessionID then return accepted end
    for _, link in ipairs(segment.combatAggregates or {}) do
        local category = report.categories and report.categories[link.category]
        if category and category.evidence == "eligible" and Number(link.amount) and link.amount > 0 then
            accepted[#accepted + 1] = link
        end
    end
    return accepted
end

function DeathEvidence.Segments(battle)
    local segments = {}
    for index, segment in ipairs(battle.observation and battle.observation.segments or {}) do
        local start = DeathEvidence.SegmentStart(battle, segment)
        local phase = { index = index, start = start, evidence = segment, links = MeterLinks(segment) }
        if Number(start) and Number(segment.duration) and segment.duration >= 0 then
            phase.finish = start + segment.duration
        end
        segments[index] = phase
    end
    return segments
end

local function DeathWindow(segments, episode, deathAt)
    if not Number(deathAt) then return nil, "no-death-offset" end
    local function Fits(phase)
        return phase.finish and phase.start <= deathAt
            and deathAt - phase.finish <= lateEvent
    end
    local index = (episode.kill or episode.event).segmentIndex
    if index then
        local phase = segments[index]
        if phase and Fits(phase) then return phase end
        return nil, "bound-window-mismatch"
    end
    local matched
    for _, phase in ipairs(segments) do
        if Fits(phase) then
            if matched then return nil, "ambiguous-death-window" end
            matched = phase
        end
    end
    if matched then return matched end
    return nil, "no-death-window"
end

function DeathEvidence.LegacyDeathWindow(segments, event)
    return DeathWindow(segments, { event = event }, event.offset)
end

function DeathEvidence.SingleLife(life, id, phase, victimEpisode)
    local state = life[id]
    if not state then return true end
    for _, episode in ipairs(state.episodes or {}) do
        local died, revived = episode.first.offset, episode.revival and episode.revival.offset
        if not Number(died) or (episode.revival and not Number(revived)) then return false end
        if episode == victimEpisode then
            if revived and revived <= phase.finish then return false end
            if episode.after and (not Number(episode.after.offset) or episode.after.offset >= phase.start) then return false end
        elseif died <= phase.finish and (not revived or revived >= phase.start) then
            return false
        end
    end
    return true
end

-- The local character's death at exit can end a single life. Damage from
-- that life can still corroborate a close, observed post-exit corpse.
local function LastLocalLife(life, actor, phase, victim)
    local localLife = life[actor]
    local death = localLife and localLife.episode and localLife.episode.kill
    local event = victim.event
    local contact = phase.evidence.contacts and phase.evidence.contacts[victim.targetID]
    return death and #localLife.episodes == 1 and death.segmentIndex == phase.index and Number(death.offset)
        and math.abs(death.offset - phase.finish) <= 0.05
        and phase.evidence.endReason == "local-combat-ended" and event.observedDead == true
        and Number(event.offset) and event.offset > phase.finish and event.offset - phase.finish <= lateEvent
        and contact and contact.signal == "combat-end" and contact.dead == false
        and contact.deadStatus == "readable" and contact.inCombat == true
        and Number(contact.last) and math.abs(phase.start + contact.last - phase.finish) <= 0.05
end

-- A positive directed link is usable only on a unique death window and
-- one life of each endpoint. The returned proof remains an aggregate.
function DeathEvidence.MeterForEpisode(segments, sides, life, episode, me)
    local phase, reason = DeathWindow(segments, episode, episode.first.offset)
    if not phase then return nil, nil, reason end
    if not DeathEvidence.SingleLife(life, episode.targetID, phase, episode) then
        return nil, nil, "multiple-target-lives-in-window", phase.index
    end
    local attacks = {}
    for _, link in ipairs(phase.links) do
        local actor = link.actorID
        if link.targetID == episode.targetID and not link.corroborated
            and DeathEvidence.IsHostileMeterLink(link) and DeathEvidence.Opponents(sides, actor, link.targetID)
            and (not attacks[actor] or (meterDamage[link.category] and not meterDamage[attacks[actor].category]))
            and (DeathEvidence.SingleLife(life, actor, phase)
                or (actor == me and meterDamage[link.category] and LastLocalLife(life, actor, phase, episode))) then
            attacks[actor] = link
        end
    end
    return phase, attacks
end

function DeathEvidence.NonPvPContributor(episode, sides, segments)
    local recap = episode.recap
    local phase = episode.meterPhase or DeathEvidence.LegacyDeathWindow(segments, episode.event)
    local pressure = recap and recap.recapPressure
    if not pressure or not phase or not Number(pressure.time)
        or not DeathEvidence.Opponents(sides, pressure.actorID, episode.targetID)
        or phase.evidence.endReason ~= "local-combat-ended" or episode.event.offset - phase.finish > 0.1
        or not Number(phase.evidence.startedAt) or pressure.time < phase.evidence.startedAt
        or (episode.after and (not Number(episode.after.time) or math.floor(pressure.time) <= episode.after.time)) then return end
    local link = episode.meterAttacks and episode.meterAttacks[pressure.actorID]
    if link and meterDamage[link.category] then return pressure.actorID end
    local function DuringLife(relative)
        if not Number(relative) then return end
        local offset = phase.start + relative
        return offset <= episode.event.offset and episode.event.offset - offset <= DeathEvidence.timedActionAge
            and (not episode.after or (Number(episode.after.offset) and offset > episode.after.offset))
    end
    for _, action in ipairs(phase.evidence.actions or {}) do
        if action.actorID == pressure.actorID and action.targetID == episode.targetID
            and action.petEndpoint ~= "target" and action.targetIsPlayer == true then
            if DuringLife(action.first) or DuringLife(action.last) then return pressure.actorID end
            for _, relative in ipairs(action.intermediateOffsets or {}) do
                if DuringLife(relative) then return pressure.actorID end
            end
        end
    end
end

-- A local death needs more than an aggregate in the same fight. Require
-- the end of that local window and a corroborating read of the same life.
function DeathEvidence.ConfirmLocalMeterDeath(observation, episode)
    local event, phase = episode.event, episode.meterPhase
    if not phase then return nil, episode.meterRejection end
    if phase.evidence.endReason ~= "local-combat-ended" or not Number(event.offset)
        or math.abs(phase.finish - event.offset) > lateEvent then return nil, "away-from-combat-end" end
    local signaled = DeathEvidence.IsLocalDeathSignal(event.source)
    for _, row in ipairs(observation.life or {}) do
        if row.state == "dead" and row.source == "player-dead" and Number(row.offset)
            and math.abs(row.offset - event.offset) <= 0.5
            and (not episode.after or (Number(episode.after.offset) and row.offset > episode.after.offset)) then
            signaled = true
        end
    end
    if not signaled then return nil, "no-local-death-signal" end
    local segment = phase.evidence
    local incoming = segment.reportMeter and segment.reportMeter.categories
    incoming = incoming and incoming.DamageTaken
    if segment.localNpcPressure or segment.localNpcDamage == true or (segment.localNpcDamage == nil and incoming and incoming.counts
        and (incoming.counts["target-not-player"] or 0) > 0) then return nil, "mixed-incoming-damage" end
    local damage = {}
    for actor, link in pairs(episode.meterAttacks) do
        if meterDamage[link.category] and type(actor) == "string" and actor:match("^Player%-.+") then damage[actor] = true end
    end
    if not next(damage) then return nil, "no-qualified-incoming-damage" end
    local function InLife(offset)
        return Number(offset) and offset >= event.offset and offset - event.offset <= lateEvent
            and (not episode.revival or (Number(episode.revival.offset) and offset < episode.revival.offset))
    end
    for actor, offset in pairs(segment.localDeathWitnesses or {}) do
        if damage[actor] and InLife(offset) then return event, "terminal-incoming-damage" end
    end
    for _, source in ipairs({ observation.participation or {}, observation.assessment or {} }) do
        for _, key in ipairs({ "first", "last", "lateFirst", "lateLast" }) do
            local sample = source[key]
            local units = sample and sample.units
            local localUnit = units and units[episode.targetID]
            if localUnit and localUnit.dead == true and InLife(sample.offset) then
                for actor in pairs(damage) do
                    local rival = units[actor]
                    if rival and rival.dead == false and rival.combat == true then
                        return event, "terminal-incoming-damage"
                    end
                end
            end
        end
    end
    return nil, "no-corroborating-terminal-read"
end
