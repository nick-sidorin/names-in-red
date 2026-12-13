local _, addon = ...
local Readable = addon.Readable
local Ledger = addon.Ledger
local open, tail, lastRecord, worldDeath
local spiritHealerInRange
local generation, area = 0, 0
local lateEvent = 2.5
local bridgeAge = 5
local continuationWait = 12
local terminalSignalAge = continuationWait
local lifeSettle = 0.5
local auraWindow = 0.5

local Origin = addon.RecordingPvPOrigin

local function SameScope(a, b)
    local origin = a.origin or "world"
    return origin == (b.origin or "world")
        and (origin == "world" or not a.instanceMapID or not b.instanceMapID or a.instanceMapID == b.instanceMapID)
end

local function PlayerGUID()
    local guid = Readable(UnitGUID("player"))
    if type(guid) == "string" and guid:match("^Player%-.+") then return guid end
end

local function Valid(window)
    return window and window.generation == generation and window.db == addon.db and not window.duel
end

function addon.WorldAllyUnit(guid)
    if type(guid) ~= "string" or not guid:match("^Player%-.+") then return end
    if Readable(UnitGUID("player")) == guid then return "player" end
    local raid = IsInRaid and Readable(IsInRaid()) == true
    local count = raid and GetNumGroupMembers or GetNumSubgroupMembers
    count = count and Readable(count()) or 0
    local prefix = raid and "raid" or "party"
    for index = 1, count do
        local unit = prefix .. index
        if Readable(UnitGUID(unit)) == guid then return unit end
    end
end

function addon.ResetWorldTracking()
    if addon.CancelPendingWorldKills then addon.CancelPendingWorldKills() end
    generation = generation + 1
    open, tail, lastRecord, worldDeath = nil, nil, nil, nil
end

local appearanceFields = { "race", "raceLabel", "sex", "class", "classLabel" }

local function Participant(side, guid, name, level, rivalID, isSelf, appearance)
    local participant
    for _, player in ipairs(side) do
        if player.id == guid then
            participant = player
            break
        end
    end
    if not participant then
        participant = { id = guid, rivalID = rivalID, isSelf = isSelf }
        side[#side + 1] = participant
    end
    participant.name = addon.HasFullName(name) and name or participant.name or name
    participant.level = level or participant.level
    if appearance then
        for _, key in ipairs(appearanceFields) do
            participant[key] = appearance[key] or participant[key]
        end
    end
end

local function NewWindow(place, reason)
    local self = PlayerGUID()
    if not addon.db or not self or type(place.time) ~= "number" or type(place.zone) ~= "string" then return end
    local now = GetTime()
    return {
        db = addon.db, generation = generation, area = area, self = self, place = place, began = now,
        previous = lastRecord and SameScope(lastRecord.battle, place) and lastRecord or nil,
        segment = { startedAt = place.time, startReason = reason }, pairs = {},
    }
end

local function Save(record, window)
    if record.id and (not addon.db.skirmishes or addon.db.skirmishes[record.id] ~= record.battle) then return end
    if not record.id then
        addon.db.encounterSequence = (addon.db.encounterSequence or 0) + 1
        record.battle.sequence = addon.db.encounterSequence
        local prefix = record.battle.origin == "battleground" and "bg:" or "world:"
        record.id = prefix .. record.battle.sequence
    end
    if addon.ReconcileHonorWindow then addon.ReconcileHonorWindow(window or record.lastWindow, record.battle) end
    addon.RecordSkirmish(record.id, record.battle)
    return record.id
end

local function InsertEvent(battle, event)
    local index = #battle.events + 1
    while index > 1 and Ledger.LaterBattleEvent(battle.events[index - 1], event) do index = index - 1 end
    table.insert(battle.events, index, event)
end

local function SpiritReturnBoundary(window, record)
    if not window or window.place.origin ~= "battleground" then return end
    local states = record and record.battle.observation.life or window.life
    local last = states and states[#states]
    if not last or last.state ~= "ghost" then return end
    if spiritHealerInRange then return "battleground-spirit-respawn" end
    local bridge = record and record.bridge
    if not bridge or bridge.seen < record.began + last.offset or GetTime() - bridge.seen > bridgeAge then
        return "battleground-unlinked-return"
    end
end

local function RecordAlive(record, id, stamp, source)
    local player = record.battle.allies[1]
    if player.isSelf and player.id == id and SpiritReturnBoundary(record.lastWindow, record) then return end
    local death = Ledger.LatestParticipantLife(record.battle, id)
    if not Ledger.CanObserveRevival(death, stamp) then return end
    InsertEvent(record.battle, { kind = "revive", targetID = id, time = stamp.time, offset = stamp.offset, source = source })
    if player.isSelf and player.id == id then record.battle.observation.playerState = "alive" end
    return true
end

local function Participation(record)
    return record.battle.observation.participation
end

local function Pending(record)
    return record and Participation(record).state ~= "finalized"
end

-- Ownership can still be contradicted by a repeat recap in this fight.
-- Keep a pet-only claimant out of the roster and ledger until capture closes.
local function StageRecapPetOwner(record, event, owner)
    local pet = event.petFinisher
    if not pet or not Pending(record) then return end
    local claims, stamp = record.recapPetOwners, event.recapTimestamp
    local prior = claims and claims[stamp]
    if prior and owner and prior.guid ~= owner.guid then pet.ownerAmbiguous = true end
    if pet.ownerAmbiguous then
        if claims then claims[stamp] = nil end
    elseif owner then
        claims = claims or {}
        claims[stamp] = prior or owner
        record.recapPetOwners = claims
    end
end

local function AdmitRecapPetOwners(record)
    local claims = record.recapPetOwners
    if not claims or not next(claims) then return end
    for _, event in ipairs(record.battle.events) do
        local owner = claims[event.recapTimestamp]
        local pet = event.petFinisher
        if owner and pet and not pet.ownerAmbiguous then
            pet.ownerID, pet.ownerEvidence = owner.guid, owner.evidence
            Participant(record.battle.enemies, owner.guid, owner.name, owner.appearance.level,
                owner.guid, nil, owner.appearance)
        end
    end
    record.recapPetOwners = nil
end

local function SetParticipationState(record, state)
    local participation = Participation(record)
    if participation.state == state then return end
    participation.state = state
    addon.RefreshPersonalSkirmish(record.battle)
    if record.id and addon.RefreshBook then addon.RefreshBook() end
end

local function ClearParticipationSamples(record)
    local participation = Participation(record)
    participation.first, participation.last, participation.lateFirst, participation.lateLast = nil, nil, nil, nil
end

local function Assessment(record)
    return record.battle.observation.assessment
end

local function RecentHostility(record)
    local state = Assessment(record)
    local action = state.lastAction and state.lastAction.offset
    local meter = state.lastMeterActivity
    return (action or meter) and GetTime() - record.began - math.max(action or 0, meter or 0) <= terminalSignalAge
end

local function ObserveDeath(record, id, stamp, source, segmentIndex)
    local life = Ledger.LatestParticipantLife(record.battle, id, stamp)
    if Ledger.IndicatesDeath(life) then
        life.observedDead = true
        return
    end
    -- A sampled corpse can precede delivery of its attributed kill.
    local latest = Ledger.LatestParticipantLife(record.battle, id)
    if latest and latest.kind == "kill" and latest.offset and latest.offset >= stamp.offset
        and latest.offset - stamp.offset <= lifeSettle then
        latest.observedDead = true
        return
    end
    InsertEvent(record.battle, { kind = "death", targetID = id, time = stamp.time, offset = stamp.offset,
        source = source, segmentIndex = segmentIndex })
    return true
end

local function ApplyLocalRecap(window)
    local recap, event = window.localRecap, window.localDeathEvent
    if not recap or not event or not window.localDeathAt or math.abs(recap.at - window.localDeathAt) > 0.1 then return end
    if event.recapStatus == recap.status and event.nonPvPLethal == recap.cause then return end
    event.recapStatus, event.nonPvPLethal = recap.status, recap.cause
    return true
end

local function AttachNonPvPRecap(record, window, event)
    local proof = window.nonPvPRecap
    if not proof or math.abs(proof.at - (record.began + event.offset)) > 0.1 then return end
    event.nonPvPLethal = proof.finisher.cause
    event.nonPvPFinisher, event.recapPressure = proof.finisher, proof.pressure
    event.recapTimestamp = proof.finisher.timestamp
    event.pvpLinked = nil
    window.nonPvPRecap = nil
    return true
end

function addon.RecordWorldNonPvPRecap(window, at, finisher, pressure)
    if not Valid(window) or not window.localStart or window.area ~= area or not SameScope(window.place, addon.EncounterContext())
        or at < window.began or (window.ended and at - window.ended > 0.1) then return end
    local event = window.localDeathEvent
    if event and event.recapTimestamp == finisher.timestamp then
        local known = event.nonPvPFinisher
        if known and known.sourceID == finisher.sourceID and known.effect == finisher.effect and not event.recapPressure and pressure then
            event.recapPressure = pressure
            if window.record.id then Save(window.record) else window.dirty = true end
        end
        return
    end
    local previous = window.nonPvPRecap
    if previous then
        if previous.finisher.timestamp == finisher.timestamp and previous.finisher.sourceID == finisher.sourceID
            and previous.finisher.effect == finisher.effect then previous.pressure = previous.pressure or pressure end
        return
    end
    window.nonPvPRecap = { at = at, finisher = finisher, pressure = pressure }
    if event and not event.recapTimestamp and AttachNonPvPRecap(window.record, window, event) then
        if window.record.id then Save(window.record) else window.dirty = true end
    end
end

local function RecordLocalCorpse(record, window, stamp)
    ObserveDeath(record, window.self, stamp, "player-dead", window.segmentIndex)
    local event = Ledger.LatestParticipantLife(record.battle, window.self, stamp)
    if event and event.kind == "death" and not event.recapTimestamp then
        window.localDeathEvent = event
        ApplyLocalRecap(window)
        AttachNonPvPRecap(record, window, event)
    end
end

function addon.NoteWorldDeathRecap(window, at, status, cause)
    if not Valid(window) then return end
    -- The two PLAYER_DEAD handlers can run in either order. A retry may
    -- only refine the signal it was originally bound to.
    if window.localDeathAt and math.abs(at - window.localDeathAt) > 0.1 and GetTime() - at > 0.1 then return end
    local previous = window.localRecap
    if previous and math.abs(at - previous.at) <= 0.1 and previous.cause then return end
    window.localRecap = { at = at, status = status, cause = cause }
    if ApplyLocalRecap(window) and window.record and window.record.id then Save(window.record) end
end

local function CorroborateCorpse(record, id, unit, stamp)
    record.possibleCorpses = record.possibleCorpses or {}
    local prior = record.possibleCorpses[id]
    if not unit.possibleCorpse then
        record.possibleCorpses[id] = nil
    elseif not prior or stamp.offset - prior.offset > terminalSignalAge then
        record.possibleCorpses[id] = stamp
    elseif stamp.offset - prior.offset >= lifeSettle then
        return ObserveDeath(record, id, prior, "corroborated-corpse")
    end
end

local function SampleEnding(record, pressure, lifeOnly, readTarget)
    local ids = {}
    for _, side in ipairs({ record.battle.allies, record.battle.enemies }) do
        for _, player in ipairs(side) do ids[player.id] = true end
    end
    return { offset = GetTime() - record.began, at = addon.EncounterContext().time,
        units = addon.ReadWorldOutcomeUnits(ids, pressure, lifeOnly, readTarget) }
end

local function RememberLocalDeathWitnesses(window, sample)
    local at = window.localDeathAt
    local localUnit = sample.units[window.self]
    if not at or GetTime() - at > lateEvent or not localUnit or localUnit.dead ~= true then return end
    local witnesses = window.segment.localDeathWitnesses
    for _, opponent in ipairs(window.record.battle.enemies) do
        local unit = sample.units[opponent.id]
        if unit and unit.dead == false and unit.combat == true then
            witnesses = witnesses or {}
            witnesses[opponent.id] = witnesses[opponent.id] or sample.offset
        end
    end
    window.segment.localDeathWitnesses = witnesses
end

-- Reconcile in capture order. A kill can arrive between the two reads.
local function ReconcileLifeSample(window, sample)
    local record = window.record
    if not Pending(record) then return end
    local stamp = { time = sample.at, offset = sample.offset }
    local changed
    for id, unit in pairs(sample.units) do
        if id ~= window.self then
            if unit.dead == true then
                changed = ObserveDeath(record, id, stamp, "terminal-sample") or changed
            elseif unit.dead == false and RecordAlive(record, id, stamp, "terminal-sample") then
                local participation = Participation(record)
                participation.lifeChangedAt = stamp.offset
                changed = true
            end
            changed = CorroborateCorpse(record, id, unit, stamp) or changed
        end
    end
    if changed then
        if record.id then Save(record) else window.dirty = true end
    end
end

local function Finalize(record, reason, discardUnsaved)
    if not Pending(record) or not Valid(record.lastWindow) then return end
    AdmitRecapPetOwners(record)
    local participation = Participation(record)
    participation.state, participation.boundary = "finalized", reason
    participation.closedAt = addon.EncounterContext().time
    record.settlement, record.continuationCandidate, record.finishQuiet = nil, nil, nil
    if record.id or not discardUnsaved then Save(record) end
end

local function CandidateDeadline(window, previous)
    if not Valid(window) or window.area ~= area or window.previous ~= previous
        or (open ~= window and tail ~= window) or window.pveBoundary then return end
    if window.pursuitContinuation then return (window.ended or math.huge) + lateEvent end
    return math.min(window.began + continuationWait, window.ended or math.huge) + lateEvent
end

function addon.FitsWorldCombatGap(gap, activityOffset)
    return gap >= 0 and gap <= bridgeAge
        and (activityOffset == nil or (activityOffset >= 0 and activityOffset <= continuationWait))
end

local function WatchParticipation(window)
    local record = window.record
    if not Pending(record) or not Valid(window) or not (C_Timer and C_Timer.After) then return end
    local participation = Participation(record)
    if participation.state ~= "awaiting" then return end
    local remaining = math.max(0, record.quietUntil - GetTime())
    local ticket = {}
    record.settlement = ticket
    local function Current()
        return record.settlement == ticket and Pending(record) and Valid(window) and window.area == area
            and lastRecord == record and record.lastWindow == window
    end
    local function Sample()
        if not Current() or (open and open ~= window) or (tail and tail ~= window and tail.previous == record) or not Origin()
            or not SameScope(window.place, addon.EncounterContext()) then return end
        local sample = SampleEnding(record, nil, true, true)
        RememberLocalDeathWitnesses(window, sample)
        ReconcileLifeSample(window, sample)
        return sample
    end
    local function SavePair(first, last, final)
        if not first or not last then return end
        if final then
            participation.lateFirst, participation.lateLast = first, last
        else
            participation.first, participation.last = first, last
        end
    end
    local early, late
    C_Timer.After(0.75, function() early = Sample() end)
    C_Timer.After(2.75, function() SavePair(early, Sample()) end)
    if remaining >= 2 then C_Timer.After(remaining - 2, function() late = Sample() end) end
    local function FinishQuiet()
        if not Current() then return end
        local deadline = CandidateDeadline(record.continuationCandidate, record)
        local now = GetTime()
        if deadline and now < deadline then
            record.finishQuiet = FinishQuiet
            -- A reserved pursuit waits for this window's close and meter read.
            if deadline < math.huge then C_Timer.After(deadline - now, FinishQuiet) end
            return
        end
        if not record.finishQuiet then SavePair(late, Sample(), true) end
        Finalize(record, "quiet-timeout")
    end
    C_Timer.After(remaining, FinishQuiet)
end

local function Await(window, evidenceAt)
    local record = window.record
    if not Pending(record) or not Valid(record.lastWindow) then return end
    SetParticipationState(record, "awaiting")
    if evidenceAt then
        record.quietUntil = math.max(record.quietUntil or 0, evidenceAt + continuationWait)
    end
    WatchParticipation(window)
end

local function WatchEnding(window)
    local record = window.record
    if not record or not window.ended or not (C_Timer and C_Timer.After) then return end
    local state = Assessment(record)
    local ticket = {}
    record.endingTicket = ticket
    local function Sample()
        if record.endingTicket ~= ticket or not Valid(window) or window.area ~= area
            or lastRecord ~= record or record.lastWindow ~= window or open
            or (tail and tail ~= window and tail.previous == record) then return end
        local place = addon.EncounterContext()
        if not Origin() or not SameScope(window.place, place) then return end
        local sample = SampleEnding(record, state.pressure, nil, true)
        RememberLocalDeathWitnesses(window, sample)
        ReconcileLifeSample(window, sample)
        return sample
    end
    local first
    C_Timer.After(0.75, function() first = Sample() end)
    C_Timer.After(2.75, function()
        local last = Sample()
        if record.endingTicket ~= ticket or not Valid(window) or window.area ~= area then return end
        state.first, state.last = first, first and last
        state.checkStatus = first and last and "sampled" or "sampling-unavailable"
        Save(record)
    end)
end

local function InvalidateEnding(record)
    record.endingTicket = nil
    local state = Assessment(record)
    state.first, state.last, state.interrupted = nil, nil, nil
    state.checkStatus = "watching"
end

local function NewActivity(window, actor, target, kind, spell, targetUnit, uptime)
    local record = window.record
    local state = Assessment(record)
    local known = record.battle.resolution and record.battle.resolution.ending == "observed"
    InvalidateEnding(record)
    if kind == "meter" then
        state.lastMeterActivity = GetTime() - record.began
        state.meterStatus = "linked-increase"
        state.meterPair = { actorID = actor, targetID = target }
    else
        local offset = (uptime or GetTime()) - record.began
        addon.NoteWorldOutcomeAction(state, actor, target, offset, kind, spell, targetUnit)
        if Pending(record) then
            local participation = Participation(record)
            ClearParticipationSamples(record)
            local localAction = actor == window.self or target == window.self
            local life = record.battle.observation.playerState
            if localAction and life == "alive" and not (kind == "kill" and target == window.self) then
                participation.returnedAt = offset
            end
            if window.ended or life == "dead" or life == "ghost" then
                Await(window, record.began + offset)
            else
                SetParticipationState(record, "active")
                record.settlement, record.quietUntil = nil, nil
            end
        end
    end
    if known then Save(record) end
    WatchEnding(window)
end

local function QuietPair(state, me, enemy, pursuing)
    local function Quiet(sample)
        local units = sample and sample.units
        local player, opponent = units and units[me], units and units[enemy]
        return player and player.dead == false and player.combat == false
            and opponent and opponent.dead == false and opponent.combat == false
    end
    if not (state and Quiet(state.first) and Quiet(state.last)
        and type(state.first.offset) == "number" and type(state.last.offset) == "number"
        and state.first.offset < state.last.offset) then return end
    return not pursuing or state.first.units[enemy].targetID ~= me or state.last.units[enemy].targetID ~= me
end

local damageCategories = { DamageDone = true, DamageTaken = true, EnemyDamageTaken = true }

local function LocalMeterOpponents(links, me)
    local opponents = {}
    for _, link in ipairs(links or {}) do
        if damageCategories[link.category] and not link.corroborated and link.petEndpoint ~= "target" then
            if link.actorID == me and link.targetID then opponents[link.targetID] = true
            elseif link.targetID == me and link.actorID then opponents[link.actorID] = true end
        end
    end
    return opponents
end

function addon.SegmentLocalHostility(segment, me, enemy)
    for _, action in ipairs(segment.actions or {}) do
        if (action.actorID == me and action.targetID == enemy) or (action.actorID == enemy and action.targetID == me) then
            return true
        end
    end
    return LocalMeterOpponents(segment.contributionLinks, me)[enemy]
end

-- This checks an unresolved, directly observed pair at the exit. Callers
-- separately establish identity at entry and a qualified action in the new window.
function addon.OpenWorldGapPair(battle, close, me, enemy, allowPursuit)
    local player, opponent = close and close[me], close and close[enemy]
    if not player or player.dead ~= false or not opponent or opponent.dead ~= false then return end
    local pursuing = allowPursuit and opponent.combat == false and player.combat == false and opponent.targetID == me
    if opponent.combat ~= true and not pursuing then return end
    if pursuing then
        for _, event in ipairs(battle.events) do
            if (event.targetID == me or event.targetID == enemy)
                and (Ledger.IndicatesDeath(event) or event.kind == "revive") then return end
        end
    end
    local observation = battle.observation
    if QuietPair(observation.participation, me, enemy, pursuing) or QuietPair(observation.assessment, me, enemy, pursuing) then return end
    return not Ledger.IndicatesDeath(Ledger.LatestParticipantLife(battle, me))
        and not Ledger.IndicatesDeath(Ledger.LatestParticipantLife(battle, enemy))
end

-- A mark can precede native combat even after its short observation
-- closes. It needs continuous focus and a fresh directed PvP confirmation.
function addon.WorldAuraPrelude(battle, segment, me, enemy)
    if battle.origin ~= "world" or #battle.observation.segments ~= 1
        or #battle.allies ~= 1 or #battle.enemies ~= 1 or battle.enemies[1].id ~= enemy
        or #battle.events ~= 0 or #(battle.observation.life or {}) ~= 0
        or battle.observation.playerState ~= "alive"
        or segment.startReason ~= "harmful-aura" or segment.confirmedBy ~= "harmful-aura"
        or segment.endReason ~= "local-observation-ended" or segment.localCombatAt or segment.observationStopped
        or type(segment.duration) ~= "number" or segment.duration < 0 or segment.duration > auraWindow + 0.05
        or segment.localNpcDamage or segment.localNpcPressure
        or not addon.SegmentLocalHostility(segment, me, enemy) then return end
    return true
end

function addon.WorldAuraFocus(before, entry, me, enemy)
    local player, opponent = before and before[me], before and before[enemy]
    local localEntry, hostile = entry[me], entry[enemy]
    if player and player.dead == false and player.combat == false and player.targetID == enemy
        and opponent and opponent.dead == false and opponent.combat == true
        and localEntry and localEntry.dead == false and localEntry.combat == true and localEntry.targetID == enemy
        and hostile and hostile.dead == false and hostile.combat == true
        and opponent.targetID == hostile.targetID then
        local focus = entry[hostile.targetID]
        return focus and focus.dead == false and focus.combat == true and focus.targetID == enemy
    end
end

local function ReserveAuraPrelude(window, previous, before)
    local battle, me = previous.battle, window.self
    local enemy = battle.enemies[1] and battle.enemies[1].id
    if before ~= tail or not enemy or not addon.WorldAuraPrelude(battle, before.segment, me, enemy)
        or before.place.zone ~= window.place.zone or not before.place.mapID or before.place.mapID ~= window.place.mapID
        or addon.SafeRead(UnitGUID, "target") ~= enemy or addon.SafeRead(UnitCanAttack, "player", "target") ~= true then return end
    local closing = Assessment(previous).first
    closing = closing and closing.units or before.auraExit
    local focus = closing and closing[enemy] and closing[enemy].targetID
    if type(focus) ~= "string" or not focus:match("^Player%-.+") then return end
    if focus ~= me then
        local token = addon.WorldAllyUnit(focus)
        if not token or addon.SafeRead(UnitFactionGroup, token) ~= addon.PlayerFaction()
            or addon.SafeRead(UnitGUID, token) ~= focus then return end
    end
    local entry = addon.ReadWorldOutcomeUnits({ [me] = true, [enemy] = true, [focus] = true }, nil, true, true)
    if addon.WorldAuraFocus(closing, entry, me, enemy) then
        window.continuationOpponents = { [enemy] = "aura-prelude" }
        window.auraPreludeFocus = focus
        window.pursuitContinuation = true
        previous.continuationCandidate = window
    end
end

local function ReserveContinuation(window)
    local previous = window.previous
    if not Pending(previous) or previous.continuationCandidate
        or not previous.quietUntil or window.began > previous.quietUntil then return end
    local before = previous.lastWindow
    if not Valid(before) or before.area ~= area or before.self ~= window.self or before.segment.observationStopped
        or not before.ended
        or not addon.FitsWorldCombatGap(window.began - before.ended) then return end
    if before.segment.endReason == "local-observation-ended" then
        ReserveAuraPrelude(window, previous, before)
        return
    end
    if before.segment.endReason ~= "local-combat-ended" or not previous.endingContact then return end
    local possible, me = {}, window.self
    if not UnitIsDeadOrGhost or Readable(UnitIsDeadOrGhost("player")) ~= false then return end
    for _, rival in ipairs(previous.battle.enemies) do
        local contact = previous.endingContact[rival.id]
        if contact and contact.targetID == me and addon.OpenWorldGapPair(previous.battle, previous.endingContact, me, rival.id, true)
            and addon.SegmentLocalHostility(before.segment, me, rival.id) then possible[rival.id] = true end
    end
    if not next(possible) then return end
    local candidates = {}
    local target = addon.SafeRead(UnitGUID, "target")
    local hostileTarget = possible[target] and addon.SafeRead(UnitIsPlayer, "target") == true
        and addon.SafeRead(UnitCanAttack, "player", "target") == true
        and addon.SafeRead(UnitGUID, "target") == target
    for id, unit in pairs(addon.ReadWorldOutcomeUnits(possible, nil, true, true)) do
        local pursuit = previous.endingContact[id].combat == false
        -- A readable mutual target permits reserving the window while the
        -- opponent is still out of combat. Confirm still needs new local PvP.
        local mutualTarget = hostileTarget and target == id and unit.combat == false
        if unit.dead == false and unit.targetID == me and (not pursuit or unit.combat == true or mutualTarget) then
            candidates[id] = pursuit and "pursuit" or "combat"
            if pursuit then window.pursuitContinuation = true end
        end
    end
    if next(candidates) then
        window.continuationOpponents = candidates
        previous.continuationCandidate = window
    end
end

local function Confirm(window, opponents, basis, localPairs, evidenceAt)
    if window.record then return window.record end
    local previous = window.previous
    local bridge = previous and previous.bridge
    local record
    local continuing = Pending(previous) and window.area == area and not window.segment.observationStopped
        and Valid(previous.lastWindow) and previous.lastWindow.began <= window.began
        and SameScope(window.place, previous.battle)
    local linked = continuing and bridge and opponents[bridge.opponent]
        and math.abs(window.began - bridge.seen) <= bridgeAge
        and (basis ~= "meter" or bridge.seen <= (window.ended or GetTime()))
    local observedGap
    local deadline = continuing and lastRecord == previous and previous.continuationCandidate == window
        and CandidateDeadline(window, previous)
    if not linked and localPairs and deadline and GetTime() <= deadline then
        local gap = window.began - previous.lastWindow.ended
        for id in pairs(localPairs) do
            local contact = window.continuationOpponents[id]
            local timely = contact == "pursuit" or contact == "aura-prelude" or addon.FitsWorldCombatGap(gap, (evidenceAt or GetTime()) - window.began)
            if contact and timely then linked, observedGap = true, true; break end
        end
    end
    if continuing and not linked and basis == "harmful-aura" and previous.endingContact and previous.lastWindow.ended
        and addon.FitsWorldCombatGap(window.began - previous.lastWindow.ended)
        and previous.battle.observation.playerState == "alive" then
        for id in pairs(opponents) do
            if addon.OpenWorldGapPair(previous.battle, previous.endingContact, window.self, id) then linked = true end
        end
    end
    if linked
        and (not previous.id or (addon.db.skirmishes and addon.db.skirmishes[previous.id] == previous.battle)) then
        record = previous
        InvalidateEnding(record)
        record.bridge, record.endingContact, record.settlement, record.quietUntil = nil, nil, nil, nil
        record.continuationCandidate, record.finishQuiet = nil, nil
        ClearParticipationSamples(record)
        SetParticipationState(record, "active")
        window.segment.continuation = observedGap and "observed-combat-gap" or "observed-hostility"
    else
        if continuing then Finalize(previous, "independent-engagement") end
        local place = window.place
        record = { began = window.began, lastWindow = window, battle = {
            startedAt = place.time, time = place.time, zone = place.zone, mapID = place.mapID, x = place.x, y = place.y,
            origin = place.origin or "world", instanceMapID = place.instanceMapID, rosterComplete = false, allies = {}, enemies = {}, events = {},
            captureRevision = addon.PreviewRevision(),
            observation = { segments = {}, life = {}, coverage = "local", assessment = { checkStatus = "watching" },
                participation = { state = "active" } },
        } }
        Participant(record.battle.allies, window.self, addon.UnitPlayerName("player"), place.playerLevel, nil, true,
            addon.UnitAppearance("player"))
    end
    window.previous = nil
    window.segment.confirmedBy = basis
    local observation = record.battle.observation
    if window.segment.observationStopped then
        observation.assessment.interrupted = window.segment.observationStopped
        observation.visibilityGap = true
    end
    window.segment.offset = window.began - record.began
    window.segmentIndex = #observation.segments + 1
    observation.segments[window.segmentIndex] = window.segment
    for _, event in ipairs(window.life or {}) do
        local offset = event.offset + window.began - record.began
        observation.life[#observation.life + 1] = { at = event.at, offset = offset, state = event.state, source = event.source }
        observation.playerState = event.state
        if event.state == "dead" then
            RecordLocalCorpse(record, window, { time = event.at, offset = offset })
        elseif event.state == "alive" then
            RecordAlive(record, window.self, { time = event.at, offset = offset }, event.source)
        end
    end
    if not observation.playerState and UnitIsDeadOrGhost and Readable(UnitIsDeadOrGhost("player")) == false then
        observation.playerState = "alive"
    end
    record.lastWindow = window
    window.record = record
    if window.combatDiagnostic then addon.AttachCombatDiagnostics(record.battle, window.combatDiagnostic) end
    -- A late meter or recap can confirm an earlier window without replacing a later record.
    if window.area == area and (not lastRecord or lastRecord.began <= record.began) then
        lastRecord = record
        if window.ended then Await(window, window.ended) end
    else
        Participation(record).state = "finalized"
        Participation(record).boundary = window.segment.observationStopped or "superseded-window"
    end
    return record
end

local function Close(window, place, reason)
    if not window or window.ended then return end
    window.ended = GetTime()
    window.segment.endedAt = place.time
    window.segment.duration = window.ended - window.began
    window.segment.endReason = reason
    local previous = window.previous
    if previous and previous.continuationCandidate == window and previous.finishQuiet then
        C_Timer.After(lateEvent, previous.finishQuiet)
    end
    if Pending(window.record) then
        local record = window.record
        if reason == "local-combat-ended" then
            record.endingContact = SampleEnding(record, nil, nil, true).units
            local player = record.endingContact[window.self]
            window.segment.localExitAlive = player and player.dead == false and player.combat == false or nil
        elseif reason == "local-observation-ended" and window.place.origin == "world" then
            window.auraExit = SampleEnding(record, nil, nil, true).units
        end
        local life = record.battle.observation.playerState
        local preserveDeadline = record.quietUntil and (life == "dead" or life == "ghost")
        Await(window, not preserveDeadline and window.ended)
    end
    WatchEnding(window)
    if window.record and (window.dirty or not window.record.id) then
        local function Flush()
            if Valid(window) and window.record and (window.dirty or not window.record.id) then
                Save(window.record)
                window.dirty = nil
            end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0.5, Flush) else Flush() end
    end
end

function addon.WorldCombatWindow(started)
    if type(started) ~= "number" then return end
    -- The meter observer and journal receive the same event on separate frames.
    local function Matches(window)
        return Valid(window) and window.localStart and math.abs(window.localStart - started) <= 0.05
    end
    local first, second = Matches(open), Matches(tail)
    if first and not second then return open end
    if second and not first then return tail end
end

function addon.BindCombatDiagnostics(window, capture)
    if not capture or not Valid(window) or window.area ~= area then return end
    window.combatDiagnostic = capture
    if window.record then addon.AttachCombatDiagnostics(window.record.battle, capture) end
end

function addon.SnapshotWorldContacts(window, contacts, early)
    if not Valid(window) or not window.record then return end
    local snapshots = {}
    local record = window.record
    local battle, changed = record.battle, false
    if early ~= false and window.area == area and addon.RecordInterventionRoster then
        changed = addon.RecordInterventionRoster(battle, window.segment, window.segmentIndex,
            contacts, early, window.localStart, window.ended, window.localStart and window.localStart - window.began)
    end
    for _, side in ipairs({ battle.allies, battle.enemies }) do
        for _, player in ipairs(side) do
            local contact = contacts[player.id]
            local latest = contact and contact.latest
            if latest and latest.guid == player.id and contact.firstSeen and contact.lastSeen then
                if not player.level and contact.level then player.level, changed = contact.level, true end
                for _, sample in ipairs(contact.life or {}) do
                    if sample.uptime >= window.began and sample.uptime <= (window.ended or GetTime()) then
                        local stamp = { offset = sample.uptime - record.began, time = sample.time }
                        local exists = Ledger.LatestParticipantLife(battle, player.id, stamp)
                        if not exists or Ledger.LaterBattleEvent(stamp, exists) then
                            if sample.dead then
                                changed = ObserveDeath(record, player.id, stamp, sample.source) or changed
                            else
                                changed = RecordAlive(record, player.id, stamp, sample.source) or changed
                            end
                        end
                    end
                end
                snapshots[player.id] = {
                    first = contact.firstSeen - window.began, last = contact.lastSeen - window.began,
                    signal = latest.reason, inCombat = latest.inCombat, dead = latest.dead, feign = latest.feign,
                    deadStatus = latest.status and latest.status.dead, feignStatus = latest.status and latest.status.feign,
                }
            end
        end
    end
    window.segment.contacts = snapshots
    if changed then
        if record.id then Save(record) else window.dirty = true end
    end
end

local function Present(side, guid)
    for _, participant in ipairs(side) do
        if participant.id == guid then return true end
    end
end

local function LateWindow(place)
    if Valid(tail) and tail.ended and GetTime() - tail.ended <= lateEvent and SameScope(tail.place, place) then
        return tail
    end
end

-- Unit-token reads and outside-group finishes can only extend an already
-- confirmed world confrontation in this window and scope.
function addon.WorldInterventionWindow(enemy, place, started)
    if not Origin() then return end
    local window = open or LateWindow(place)
    if not Valid(window) or window.area ~= area or not Pending(window.record)
        or window.segment.observationStopped or not SameScope(window.place, place)
        or (started and (not window.localStart or math.abs(window.localStart - started) > 0.05))
        or not Present(window.record.battle.enemies, enemy) then return end
    return window
end

function addon.HonorWorldWindow()
    local place = addon.EncounterContext()
    if Valid(open) and SameScope(open.place, place) then return open end
    return LateWindow(place)
end

local function BoundWorldDeath(place)
    if Valid(worldDeath) and worldDeath.place.zone == place.zone
        and (not worldDeath.place.mapID or not place.mapID or worldDeath.place.mapID == place.mapID) then
        return worldDeath
    end
end

function addon.WorldDeathWindow(place)
    local origin = Origin()
    if not origin then return end
    local bound = origin == "world" and BoundWorldDeath(place)
    if bound then return bound end
    local window = Valid(open) and (not open.record or Pending(open.record)) and SameScope(open.place, place) and open
        or LateWindow(place)
    if window and window.record and not Pending(window.record) then window = nil end
    if not window then
        window = NewWindow(place, "death")
        if not window then return end
        if Readable(InCombatLockdown()) == true then
            open = window
        else
            tail = window
            Close(window, place, "standalone-event")
        end
    end
    if origin == "world" then worldDeath = window end
    return window
end

function addon.WorldCanResolveRecapPet(window)
    if not Valid(window) or window.area ~= area or not Origin() or not SameScope(window.place, addon.EncounterContext()) then return end
    if window.record and not Pending(window.record) then return end
    return open == window or (not open and tail == window and window.ended and GetTime() - window.ended <= lateEvent)
end

function addon.WorldCanObserveMeter(window)
    return Origin() and Valid(window) and window.area == area and not open and window.ended and Pending(window.record)
        and lastRecord == window.record and lastRecord.lastWindow == window
        and SameScope(window.place, addon.EncounterContext())
end

function addon.WorldMeterObservation(window, status, actor, target)
    if not addon.WorldCanObserveMeter(window) then return end
    local record = window.record
    Assessment(record).meterStatus = status
    if not actor or not target then
        if record.battle.resolution then record.battle.resolution.meter = status end
        return
    end
    local battle = record.battle
    local enemy = Present(battle.enemies, actor) and actor or (Present(battle.enemies, target) and target)
    local ally = Present(battle.allies, actor) and actor or (Present(battle.allies, target) and target)
    if not enemy or not ally then return end
    NewActivity(window, actor, target, "meter")
end

local function LinkedWindow(guid, actor, context)
    local record = lastRecord
    local window = record and record.lastWindow
    if not Pending(record) or not Valid(window) or window.area ~= area or not SameScope(window.place, context)
        or not Present(record.battle.allies, actor) or not Present(record.battle.enemies, guid) then return end
    local bridge = record.bridge
    if bridge and GetTime() - bridge.seen <= bridgeAge then return window end
    -- An attributed allied finish between already linked participants can
    -- be the first readable action after a local death.
    if window.ended and actor ~= window.self and not open then return window end
end

function addon.ObservedWorldOpponent(guid, context, actor)
    local function Find(window)
        local battle = Valid(window) and SameScope(window.place, context) and window.record and window.record.battle
        for _, opponent in ipairs(battle and battle.enemies or {}) do
            if opponent.id == guid then return opponent end
        end
    end
    return Find(open) or Find(LinkedWindow(guid, actor, context) or LateWindow(context))
end

function addon.WorldMeterContext(window, row)
    local origin = Origin()
    if not Valid(window) or window.area ~= area or not window.ended or not origin
        or (window.place.origin or "world") ~= origin or not SameScope(window.place, row)
        or row.instanceType ~= (origin == "battleground" and "pvp" or "none")
        or not row.player or row.player.guid ~= window.self then return end
    local faction = row.player.faction
    if faction ~= "Alliance" and faction ~= "Horde" then return end
    local anchors, enemies = { [window.self] = true }, {}
    local battle = window.record and window.record.battle
    if battle then
        for _, player in ipairs(battle.allies) do anchors[player.id] = true end
        for _, player in ipairs(battle.enemies) do anchors[player.id], enemies[player.id] = true, true end
    end
    return window, anchors, faction, enemies
end

function addon.ReconcileSupersededMeter(window, start, finish, nextStart, row, previousEnd)
    if not Valid(window) or window.area ~= area or not window.record then return end
    local record = window.record
    if record.lastWindow ~= window then return end
    if addon.RestoreSupersededMeter(record.battle, window.segment, start, finish, nextStart, row, previousEnd) then
        Save(record, window)
    end
end

function addon.RecordWorldMeterParticipant(battle, entry, faction)
    local player = entry.player
    local friendly = player.faction == faction
    Participant(friendly and battle.allies or battle.enemies, entry.guid, entry.name, player.level,
        not friendly and entry.guid or nil, nil, {
            race = player.race and player.race:lower(), raceLabel = player.raceName,
            sex = player.sex, class = player.class, classLabel = player.className,
        })
end

function addon.ApplyWorldMeterEvidence(window, additions, faction, row, links, contacts, probe, contributionLinks, localNpcDamage, sourceTotals, outgoing)
    if not Valid(window) or window.area ~= area then return end
    local enemies = {}
    for _, entry in ipairs(additions) do
        if entry.player.faction ~= faction and entry.player.pvp ~= false then enemies[entry.guid] = true end
    end
    if not window.record and not next(enemies) then return end
    local record = Confirm(window, enemies, "meter", LocalMeterOpponents(contributionLinks, window.self), window.ended)
    local battle = record.battle
    local segment = window.segment
    if segment.confirmedBy == "meter" and segment.continuation and battle.observation.playerState == "alive" then
        -- This fresh segment was qualified from the local anchor and a
        -- separate witnessed bridge. Store its lower bound, not a hit time.
        local participation = Participation(record)
        participation.returnedAt = math.max(participation.returnedAt or 0, segment.offset)
    end
    segment.meter = { scope = "aggregate", selection = row.meterSelection, hostileLinks = links }
    if row.meterSessionID then segment.meter.sessionID = row.meterSessionID end
    segment.contributionLinks = contributionLinks
    segment.localNpcDamage = localNpcDamage
    battle.time = math.max(battle.time, row.time or battle.time)
    for _, entry in ipairs(additions) do
        addon.RecordWorldMeterParticipant(battle, entry, faction)
    end
    -- Meter can create the record after Close ran. Keep the captured exit,
    -- since the opponent's combat flag may already differ at read time.
    if not record.endingContact and record.lastWindow == window and segment.endReason == "local-combat-ended" then
        local closing = {}
        for id, contact in pairs(contacts) do
            local unit = contact.latest
            if unit and unit.guid == id and unit.reason == "combat-end" and type(unit.uptime) == "number"
                and math.abs(unit.uptime - window.ended) <= 0.05 then
                closing[id] = { combat = unit.inCombat, dead = unit.dead, targetID = unit.targetGUID }
            end
        end
        record.endingContact = closing
    end
    Ledger.RecordMeterAggregates(battle, segment, probe)
    addon.RecordMeterSourceTotals(segment, sourceTotals)
    addon.RecordOutgoingWindowContext(battle, segment, window.segmentIndex, outgoing, faction)
    window.rewardCorpse = row.restrictedPartyKills == 0 and outgoing and outgoing.rewardCorpse
    addon.ResolveStagedWorldKills(window, contacts)
    local state = Assessment(record)
    if not state.first and not state.last then WatchEnding(window) end
    Save(record, window)
    window.dirty = nil
end

local function TimelinePair(window, actor, target, kind, spell, petEndpoint)
    local key = actor .. ":" .. target .. ":" .. kind .. ":" .. (petEndpoint or "")
    local pairs = window.pairs
    local item = pairs[key]
    local offset = GetTime() - window.began
    if item then
        -- Retain distinct middle observations for life-episode replay while
        -- keeping the existing first/last/count summary and its consumers.
        if offset > item.last and item.last > item.first then
            local middle = item.intermediateOffsets or {}
            middle[#middle + 1] = item.last
            item.intermediateOffsets = middle
        end
        item.last, item.count = offset, item.count + 1
    else
        item = { actorID = actor, targetID = target, kind = kind, spellID = spell, first = offset, last = offset,
            count = 1, petEndpoint = petEndpoint, targetIsPlayer = petEndpoint ~= "target" }
        pairs[key] = item
        local actions = window.segment.actions or {}
        window.segment.actions = actions
        actions[#actions + 1] = item
    end
end

local function FindDeathRecap(window, timestamp)
    if not window or not window.record or type(timestamp) ~= "number" then return end
    local events = window.record.battle.events
    for index = #events, 1, -1 do
        local event = events[index]
        if event.targetID == window.self and event.source == "death-recap" and event.recapTimestamp == timestamp then
            return event, index
        end
    end
end

function addon.RecordWorldEncounter(guid, name, direction, context)
    if guid and guid == PlayerGUID() then return end
    local origin = Origin()
    local bound = context.worldWindow
    local recap = direction == "deathsToThem" and context.deathTimestamp
    if bound and not Valid(bound) then return end
    if bound and recap then origin = bound.place.origin or "world" end
    if not origin then return end
    context.origin = context.origin or origin
    if context.origin ~= origin then return end
    if context.outsideGroup and (not bound or addon.WorldInterventionWindow(guid, context) ~= bound) then
        return nil, nil, "unlinked"
    end
    local candidate = open
    if candidate and candidate.record and not Pending(candidate.record) then candidate = nil end
    local linked = not bound and LinkedWindow(guid, context.actorID, context)
    local teammateKill = direction == "killsAgainstThem" and context.actorID and context.actorID ~= PlayerGUID()
    local window = bound or (teammateKill and linked) or candidate or linked
    if not window then
        local candidate = LateWindow(context)
        if candidate and (not candidate.record or Present(candidate.record.battle.enemies, guid)) then window = candidate end
    end
    if origin == "battleground" and direction == "killsAgainstThem" and context.actorID
        and context.actorID ~= PlayerGUID() then
        -- A battleground raid kill can be delivered while we are fighting
        -- elsewhere. Only actors and victims already linked to our window
        -- can extend it through a teammate's finishing blow.
        local battle = Valid(window) and window.record and window.record.battle
        if not battle or not Present(battle.allies, context.actorID) or not Present(battle.enemies, guid)
            or not SameScope(window.place, context) then return nil, nil, "unlinked" end
    end
    if not Valid(window) or not SameScope(window.place, context) then
        if context.worldWindow then return end
        local latest = lastRecord and lastRecord.lastWindow
        -- A late standalone notification for the same observed corpse
        -- supplies no evidence of a new battle or another death.
        if direction == "killsAgainstThem" and Valid(latest) and latest.area == area
            and SameScope(latest.place, context) and Readable(InCombatLockdown()) == false then
            local prior = Ledger.LatestParticipantLife(lastRecord.battle, guid)
            if prior and prior.kind == "kill" then return nil, nil, "duplicate" end
        end
        window = NewWindow(context, "confirmed-kill")
        if not window then return end
        if Readable(InCombatLockdown()) == true then
            open = window
        else
            tail = window
            Close(window, context, "standalone-event")
        end
    end
    if context.retrying and (window.area ~= area or (open and open ~= window and open.record ~= window.record)) then return end
    local outgoing = direction == "killsAgainstThem"
    local unknownFinisher = not outgoing and not guid and context.unknownFinisher
    local previousRecap, recapIndex = FindDeathRecap(bound, recap)
    if context.repeatRecap and not previousRecap then return end
    if previousRecap and previousRecap.kind == "kill" then return nil, nil, "duplicate" end
    if previousRecap and previousRecap.petFinisher and guid then return nil, nil, "conflicting-finisher" end

    local record
    if unknownFinisher then
        if not bound then return end
        record = bound.record
        if not record and context.petFinisher then record = Confirm(bound, {}, "pet-death-recap") end
        if not record then return end
    else
        local alliedPreludeFinish = outgoing and window.auraPreludeFocus and context.actorID == window.auraPreludeFocus
            and window.continuationOpponents[guid] == "aura-prelude"
        local localPair = (not outgoing or not context.actorID or context.actorID == window.self or alliedPreludeFinish)
            and { [guid] = true }
        record = Confirm(window, { [guid] = true }, "kill", localPair, context.killUptime)
    end
    local battle = record.battle
    local actorID = outgoing and (context.actorID or window.self) or guid
    local targetID = outgoing and guid or window.self
    local event = { kind = unknownFinisher and "death" or "kill", actorID = actorID, targetID = targetID, time = context.time,
        offset = (context.killUptime or GetTime()) - record.began,
        source = outgoing and "party-kill" or "death-recap", recapTimestamp = context.deathTimestamp,
        recapDamage = context.recapDamage, segmentIndex = window.segmentIndex, pvpLinked = unknownFinisher or nil,
        petFinisher = context.petFinisher }
    if previousRecap then
        local hits, changed = event.recapDamage or {}, false
        local previousHits = previousRecap.recapDamage or {}
        local oldPet, pet = previousRecap.petFinisher, event.petFinisher
        if oldPet and pet and pet.sourceID == oldPet.sourceID then
            local attempts = oldPet.ownerAttempts or {}
            for _, attempt in ipairs(pet.ownerAttempts or {}) do
                if #attempts == 4 then break end
                attempts[#attempts + 1] = attempt
            end
            -- Diagnostic reads belong to the saved death even on a duplicate
            -- whose combat evidence does not justify a replacement or reindex.
            oldPet.ownerAttempts, pet.ownerAttempts = attempts, attempts
            pet.sourceName = oldPet.sourceName or pet.sourceName
            pet.ownerID, pet.ownerEvidence = oldPet.ownerID, oldPet.ownerEvidence
            pet.ownerAmbiguous = oldPet.ownerAmbiguous or pet.ownerAmbiguous
            StageRecapPetOwner(record, event, context.petOwner)
            changed = pet.ownerAmbiguous ~= oldPet.ownerAmbiguous or pet.sourceName ~= oldPet.sourceName
        elseif oldPet then
            event.petFinisher = oldPet
        elseif pet then
            changed = true
        end
        for id, time in pairs(hits) do
            if time > (previousHits[id] or 0) then changed = true end
        end
        if unknownFinisher and not changed then return nil, nil, "duplicate" end
        for id, time in pairs(previousHits) do hits[id] = math.max(hits[id] or time, time) end
        event.recapDamage = hits
        event.offset, event.time, event.segmentIndex = previousRecap.offset, previousRecap.time, previousRecap.segmentIndex
    end

    local prior = Ledger.LatestParticipantLife(battle, targetID, event)
    if recap and prior and prior.recapTimestamp and recap < prior.recapTimestamp then return end
    if prior and prior.kind == "kill" then
        local distinctRecap = not outgoing and type(event.recapTimestamp) == "number" and type(prior.recapTimestamp) == "number"
            and event.recapTimestamp > prior.recapTimestamp
        if not distinctRecap then return nil, nil, "duplicate" end
    end
    if outgoing and (prior or context.victimUnit) then
        local state = addon.ReadWorldOutcomeUnits({ [guid] = true })[guid]
        event.observedDead = state and state.dead == true or nil
        if prior and prior.kind == "revive" and not event.observedDead then return nil, nil, "awaiting-death", window end
    end
    if not battle.mapID and context.mapID then battle.mapID, battle.x, battle.y = context.mapID, context.x, context.y end
    battle.time = math.max(battle.time, context.time or 0)
    Participant(battle.allies, window.self, addon.UnitPlayerName("player"), context.playerLevel, nil, true,
        addon.UnitAppearance("player"))
    if guid then Participant(battle.enemies, guid, name, context.rivalLevel, guid, nil, context.rivalAppearance) end
    if outgoing then
        if actorID ~= window.self then
            Participant(battle.allies, actorID, context.actorName, context.actorLevel, nil, nil, context.actorAppearance)
        end
    else
        for _, attacker in ipairs(context.attackers or {}) do
            local appearance = attacker.appearance
            Participant(battle.enemies, attacker.guid, attacker.name, appearance and appearance.level,
                attacker.guid, nil, appearance)
        end
    end
    if recapIndex then
        battle.events[recapIndex] = event
        if not previousRecap.petFinisher then StageRecapPetOwner(record, event, context.petOwner) end
    else
        -- Attach an attributed kill to a sampled corpse. An independently
        -- validated native recap already identifies its own death.
        for index, recorded in ipairs(battle.events) do
            if recorded == prior and recorded.kind == "death" then
                if not recorded.recapTimestamp then table.remove(battle.events, index) end
                break
            elseif recorded.targetID == targetID and Ledger.LaterBattleEvent(recorded, event) then
                if recorded.kind == "death" and not recorded.recapTimestamp then table.remove(battle.events, index) end
                break
            end
        end
        InsertEvent(battle, event)
        StageRecapPetOwner(record, event, context.petOwner)
    end
    if not outgoing then
        -- A bounded recap retry can report the old death after the local
        -- resurrection event has already been observed.
        for _, life in ipairs(battle.observation.life) do
            if life.state == "alive" then
                RecordAlive(record, targetID, { time = life.at, offset = life.offset }, life.source)
            end
        end
    end
    window.segment.lastConfirmedAt = math.max(window.segment.lastConfirmedAt or 0, event.time or 0)
    window.dirty = nil
    local last = Assessment(record).lastAction
    if actorID and not recapIndex and Pending(record) and record.lastWindow == window and not window.segment.observationStopped
        and (not last or last.offset <= event.offset) and not context.delayedAssociation and not context.retrying then
        NewActivity(window, actorID, targetID, "kill", context.spellID, nil, context.killUptime)
    end
    if not outgoing and not context.rivalLevel then
        local reasons = window.segment.rejectedKills or {}
        window.segment.rejectedKills = reasons
        reasons["recap-level-unavailable"] = 1
    end
    return Save(record), battle
end

function addon.StageWorldKill(guid, context, started)
    local window = addon.WorldCombatWindow(started)
    if not Valid(window) or window.area ~= area or not SameScope(window.place, context) then return end
    window.stagedKills = window.stagedKills or {}
    local existing = window.stagedKills[guid]
    if existing then
        if existing.actorID == context.actorID then return "duplicate" end
        existing.ambiguous = true
        return "ambiguous"
    end
    window.stagedKills[guid] = context
    return true
end

function addon.ResolveStagedWorldKills(window, contacts)
    if not Valid(window) or not window.record then return end
    for guid, context in pairs(window.stagedKills or {}) do
        local battle = window.record.battle
        if not context.ambiguous and (Present(battle.allies, context.actorID) or Present(battle.enemies, guid)) then
            local contact = contacts and contacts[guid]
            local latest = contact and contact.latest
            local cached = context.cachedRival or (latest and latest.guid == guid and latest.isPlayer == true
                and latest.opponent == true and latest.faction ~= addon.PlayerFaction() and latest)
            if cached then
                window.stagedKills[guid] = nil
                context.worldWindow, context.delayedAssociation = window, true
                context.rivalLevel = cached.level
                context.rivalAppearance = {
                    level = cached.level, class = cached.class, classLabel = cached.className,
                    race = cached.race and cached.race:lower(), raceLabel = cached.raceName, sex = cached.sex,
                }
                local id, _, status = addon.RecordWorldEncounter(guid, addon.CombatContactName(cached), "killsAgainstThem", context)
                local counters = window.segment.rejectedKills or {}
                window.segment.rejectedKills = counters
                local reason = id and "recovered-linked-kill" or status or "unlinked-team-kill"
                counters[reason] = (counters[reason] or 0) + 1
            end
        end
    end
end

local function AuraPlayer(unit, playerGUID)
    if type(unit) ~= "string" then return end
    local guid = Readable(UnitGUID(unit))
    if type(guid) ~= "string" then return end
    if Readable(UnitIsPlayer(unit)) == true and guid:match("^Player%-.+") then return guid, unit end
    if guid:match("^Pet%-.+") and Readable(UnitGUID("pet")) == guid then return playerGUID, "player", true end
end

local function OpenTable(value)
    value = Readable(value)
    if type(value) == "table" and (not canaccesstable or canaccesstable(value)) then return value end
end

local function NoteUnrelatedPvE(self, actor, target, sourceUnit, targetUnit)
    local window = open
    if not Valid(window) then return end
    local npc
    if actor == self then npc = targetUnit elseif target == self then npc = sourceUnit end
    if not npc then return end
    local guid = Readable(UnitGUID(npc))
    if type(guid) ~= "string" or not guid:match("^Creature%-") or Readable(UnitIsPlayer(npc)) ~= false
        or Readable(UnitCanAttack("player", npc)) ~= true or Readable(UnitGUID(npc)) ~= guid then return end
    if target == self then window.segment.localNpcPressure = true end
    local previous = window.previous
    if not Pending(previous) or window.record or window.pveBoundary or not previous.lastWindow.ended then return end
    local atClose = previous.endingContact and previous.endingContact[self]
    if window.began - previous.lastWindow.ended < bridgeAge then
        local current = addon.ReadWorldOutcomeUnits({ [self] = true })[self]
        local a, b = atClose and atClose.position, current and current.position
        if not a or not b or a.map ~= b.map or (a.x - b.x)^2 + (a.y - b.y)^2 < 55^2 then return end
    end
    window.pveBoundary = true
    if C_Timer and C_Timer.After then
        C_Timer.After(lateEvent, function()
            if Valid(window) and window.area == area and not window.record and lastRecord == previous then
                local bridge = previous.bridge
                if not bridge or bridge.seen < window.began then Finalize(previous, "unrelated-pve") end
            end
        end)
    end
end

local function ObserveHarmfulAura(targetUnit, aura)
    if Readable(aura.isHarmful) ~= true then return end
    local self = PlayerGUID()
    if not self then return end
    local sourceUnit = Readable(aura.sourceUnit)
    local spell = Readable(aura.spellId)
    local actor, source, petActor = AuraPlayer(sourceUnit, self)
    local target, affected, petTarget = AuraPlayer(targetUnit, self)
    if not actor or not target then
        NoteUnrelatedPvE(self, actor, target, sourceUnit, targetUnit)
        return
    end
    if actor == target then return end
    local petEndpoint = petActor and "actor" or (petTarget and "target")
    local faction = addon.PlayerFaction()
    local from, to = Readable(UnitFactionGroup(source)), Readable(UnitFactionGroup(affected))
    if (faction ~= "Alliance" and faction ~= "Horde") or (from ~= "Alliance" and from ~= "Horde")
        or (to ~= "Alliance" and to ~= "Horde") or from == to then return end
    local friendly, hostile, ally, enemy = target, actor, affected, source
    if from == faction then friendly, hostile, ally, enemy = actor, target, source, affected end
    if friendly ~= self and (Readable(UnitGUID(ally)) ~= friendly or Readable(UnitGUID(enemy)) ~= hostile) then return end
    local window = open
    if Valid(window) and window.record and not Pending(window.record) then window = nil end
    local record = Valid(window) and window.record
    local previous = lastRecord
    local latest = previous and previous.lastWindow
    -- A witnessed action between known opponents can bridge a pause even
    -- while the dead player cannot use UnitCanAttack on either participant.
    if friendly ~= self and not record then
        if not Pending(previous) or not Valid(latest) or not latest.ended
            or not Present(previous.battle.allies, friendly) or not Present(previous.battle.enemies, hostile) then return end
        local place = addon.EncounterContext()
        if not SameScope(latest.place, place) then return end
        local now = GetTime()
        local coveredThrough = previous.bridge and previous.bridge.seen or latest.ended
        if now - coveredThrough > continuationWait then return end
        previous.bridge = { opponent = hostile, seen = now }
        if not open and latest.combatDiagnostic then
            addon.ObserveCombatAuras(latest.combatDiagnostic, targetUnit, { addedAuras = { aura } })
        end
        TimelinePair(latest, actor, target, "harmful-aura", spell, petEndpoint)
        latest.segment.lastConfirmedAt = place.time
        NewActivity(latest, actor, target, "harmful-aura")
        return
    end
    if not record and friendly == self and Origin() == "world" and (Valid(worldDeath)
        or UnitIsDeadOrGhost and Readable(UnitIsDeadOrGhost("player")) == true) then
        -- A late aura can describe the death window without opening a new fight.
        local terminal = BoundWorldDeath(addon.EncounterContext())
        local fight = terminal and terminal.record
        if fight and terminal == tail and terminal.ended and GetTime() - terminal.ended <= lateEvent
            and Present(fight.battle.enemies, hostile) then
            TimelinePair(terminal, actor, target, "harmful-aura", spell, petEndpoint)
            if not fight.id then terminal.dirty = true end
        end
        return
    end
    if (not record or not Present(record.battle.enemies, hostile))
        and (Readable(UnitCanAttack("player", enemy)) ~= true
            or (UnitIsPVP and Readable(UnitIsPVP(enemy)) == false)) then return end
    local place = addon.EncounterContext()
    if not Valid(window) or not SameScope(window.place, place) then
        if friendly ~= self then return end
        window = NewWindow(place, "harmful-aura")
        if not window then return end
        open = window
        -- An aura may arrive before PLAYER_REGEN_DISABLED.
        local function CloseUnpaired()
            if open == window and not window.localStart then
                if Readable(InCombatLockdown()) == true then return end
                open, tail = nil, window
                Close(window, addon.EncounterContext(), "local-observation-ended")
            end
        end
        if C_Timer and C_Timer.After then C_Timer.After(auraWindow, CloseUnpaired) end
    end
    if friendly ~= self and not Present(record.battle.enemies, hostile) then return end
    local opponents = { [hostile] = true }
    record = Confirm(window, opponents, "harmful-aura", friendly == self and opponents)
    local battle = record.battle
    Participant(battle.allies, friendly, addon.UnitPlayerName(ally), nil, nil, friendly == self, addon.UnitAppearance(ally))
    Participant(battle.enemies, hostile, addon.UnitPlayerName(enemy), nil, hostile, nil, addon.UnitAppearance(enemy))
    TimelinePair(window, actor, target, "harmful-aura", spell, petEndpoint)
    window.segment.lastConfirmedAt = place.time
    window.dirty = true
    battle.time = math.max(battle.time, place.time or 0)
    local directTarget = sourceUnit == "player" and targetUnit or nil
    NewActivity(window, actor, target, "harmful-aura", spell, directTarget)
end

local handlers = {}

function handlers.UNIT_AURA(unit, update)
    unit, update = Readable(unit), OpenTable(update)
    if type(unit) ~= "string" or not addon.db or not update or not Origin() then return end
    local full = update.isFullUpdate
    if (issecretvalue and issecretvalue(full)) or full == true then return end
    local additions = OpenTable(update.addedAuras)
    if not additions then return end
    for index = 1, #additions do
        local aura = OpenTable(additions[index])
        if aura then ObserveHarmfulAura(unit, aura) end
    end
end

local function ObserveParticipantLife(unit, source)
    if not Origin() then return end
    unit = Readable(unit)
    if type(unit) ~= "string" then return end
    local record = open and open.record or lastRecord
    local window = record and record.lastWindow
    if not Valid(window) or window.area ~= area or (open and open ~= window) then return end

    local id = Readable(UnitGUID(unit))
    if type(id) ~= "string" then return end
    if not Present(record.battle.allies, id) and not Present(record.battle.enemies, id) then return end
    local now = GetTime()
    local place = addon.EncounterContext()
    if not SameScope(window.place, place) then return end
    if open or (window.ended and now - window.ended <= terminalSignalAge) then
        local level = addon.ReadUnitLevel(unit)
        if level and Readable(UnitGUID(unit)) == id then
            for _, opponent in ipairs(record.battle.enemies) do
                if opponent.id == id and not opponent.level then
                    opponent.level = level
                    local reasons = window.segment.rejectedKills
                    if reasons and reasons["recap-level-unavailable"] then reasons["recap-level-recovered"] = 1 end
                    if record.id then Save(record) else window.dirty = true end
                    break
                end
            end
        end
    end
    if not Pending(record) or (not open and not RecentHostility(record)) then return end
    local observed = addon.ReadWorldOutcomeState(unit)
    if not observed or Readable(UnitGUID(unit)) ~= id then return end
    local stamp = { time = place.time, offset = now - record.began }
    local changed
    if id ~= window.self then changed = CorroborateCorpse(record, id, observed, stamp) end
    if observed.dead then
        local life = Ledger.LatestParticipantLife(record.battle, id)
        if life and not Ledger.LaterBattleEvent(stamp, life) then return end
        changed = ObserveDeath(record, id, stamp, source)
    elseif observed.dead == false then
        changed = RecordAlive(record, id, stamp, source)
    end
    if not changed then return end
    local participation = Participation(record)
    if id ~= window.self then
        participation.lifeChangedAt = stamp.offset
        ClearParticipationSamples(record)
        WatchParticipation(window)
    end
    InvalidateEnding(record)
    Save(record)
    WatchEnding(window)
end

function handlers.NAME_PLATE_UNIT_ADDED(unit) ObserveParticipantLife(unit, "nameplate-sighting") end
function handlers.NAME_PLATE_UNIT_REMOVED(unit) ObserveParticipantLife(unit, "nameplate-removed") end
function handlers.PLAYER_TARGET_CHANGED() ObserveParticipantLife("target", "target-sighting") end
function handlers.UPDATE_MOUSEOVER_UNIT() ObserveParticipantLife("mouseover", "mouseover-sighting") end

function handlers.UNIT_FLAGS(unit)
    ObserveParticipantLife(unit, "unit-flags")
    unit = Readable(unit)
    local record = lastRecord
    local window = record and record.lastWindow
    if type(unit) ~= "string" or not window or open
        or (record.battle.resolution and record.battle.resolution.ending == "observed") then return end
    if not RecentHostility(record) then return end
    local state = Assessment(record)
    local guid = Readable(UnitGUID(unit))
    if type(guid) ~= "string" or (not Present(record.battle.allies, guid) and not Present(record.battle.enemies, guid))
        or not addon.WorldCanObserveMeter(window) then return end

    local current = addon.ReadWorldOutcomeState(unit)
    if not current or current.dead == nil or current.combat == nil then return end
    record.flags = record.flags or {}
    local previous = record.flags[guid] or (state.last and state.last.units[guid])
    if previous and previous.dead == current.dead and previous.combat == current.combat then return end
    record.flags[guid] = current
    WatchEnding(window)
end

function handlers.PLAYER_REGEN_DISABLED()
    if not Origin() then return end
    local place = addon.EncounterContext()
    if worldDeath and UnitIsDeadOrGhost and Readable(UnitIsDeadOrGhost("player")) == false then worldDeath = nil end
    if Valid(open) and not open.localStart and open.segment.startReason == "harmful-aura" and SameScope(open.place, place) then
        open.segment.localCombatAt = place.time
        open.localStart = GetTime()
        return
    end
    if open then
        tail = open
        Close(open, place, "next-local-combat")
    end
    open = NewWindow(place, "local-combat")
    if open then
        open.localStart = open.began
        ReserveContinuation(open)
    end
end

function handlers.PLAYER_REGEN_ENABLED()
    if not open then return end
    tail, open = open, nil
    Close(tail, addon.EncounterContext(), "local-combat-ended")
end

local function Life(kind, source)
    if not Origin() then return end
    local place = addon.EncounterContext()
    local window = kind == "dead" and addon.WorldDeathWindow(place) or open or tail
    if not Valid(window) or (window.record and not Pending(window.record)) then return end
    if not SameScope(window.place, place) then return end
    local record = window.record
    local life = record and record.battle.observation.life or window.life or {}
    local last = life[#life]
    if last and (last.state == kind or kind == "dead" and last.state == "ghost" and window == worldDeath) then return end
    local now = GetTime()
    local offset = now - (record and record.began or window.began)
    life[#life + 1] = { state = kind, at = place.time, offset = offset, source = source }
    if kind == "dead" then window.localDeathAt, window.localDeathEvent = now, nil end
    if record then
        record.battle.observation.playerState = kind
        if record.battle.resolution then record.battle.resolution.localLife = kind end
        if kind == "dead" then
            RecordLocalCorpse(record, window, { time = place.time, offset = offset })
            Await(window, now)
            if record.id then Save(record) else window.dirty = true end
        end
        if kind == "alive" and Pending(record) and RecordAlive(record, window.self, { time = place.time, offset = offset }, source) then
            local resolved = record.battle.resolution and record.battle.resolution.ending == "observed"
            if not resolved then InvalidateEnding(record) end
            Save(record)
            if not resolved then WatchEnding(window) end
        end
    else
        window.life = life
    end
end

function handlers.PLAYER_DEAD() Life("dead", "player-dead") end
local Leave

local function LocalAlive(source)
    if not UnitIsDeadOrGhost or Readable(UnitIsDeadOrGhost("player")) ~= false then return end
    if Origin() == "battleground" then
        local window = open or tail
        local record = Valid(window) and window.record
        local boundary = SpiritReturnBoundary(window, record)
        if boundary then
            -- The next local fight starts with fresh evidence after a respawn.
            Leave(boundary)
            spiritHealerInRange = nil
            return
        end
        spiritHealerInRange = nil
    end
    worldDeath = nil
    Life("alive", source)
end
function handlers.PLAYER_ALIVE()
    if UnitIsGhost and Readable(UnitIsGhost("player")) == true then Life("ghost", "released-spirit")
    else LocalAlive("player-alive") end
end
function handlers.PLAYER_UNGHOST()
    LocalAlive("player-unghost")
end

Leave = function(reason, discardUnsaved)
    local window = open or tail
    if Valid(window) then
        if window.record and Pending(window.record) then
            local units = SampleEnding(window.record, nil, true, true).units
            local battle = window.record.battle
            for _, enemy in ipairs(battle.enemies) do
                local observed = units[enemy.id]
                local ally = observed and units[observed.targetID]
                if ally and observed.dead == false and observed.combat == true
                    and ally.dead == false and ally.combat == true and Present(battle.allies, observed.targetID) then
                    window.segment.rosterCaptureInterrupted = true
                    break
                end
            end
        end
        Close(window, addon.EncounterContext(), reason)
        window.segment.observationStopped = reason
        if window.record and (window.record.id or not discardUnsaved) then
            local record = window.record
            local state = Assessment(record)
            if not (record.battle.resolution and record.battle.resolution.ending == "observed") then
                state.interrupted = reason
                record.battle.observation.visibilityGap = true
            end
            if Pending(record) then Finalize(record, reason, discardUnsaved)
            elseif record.id then Save(record) end
        end
    end
    if lastRecord then Finalize(lastRecord, reason, discardUnsaved) end
    if addon.CancelPendingWorldKills then addon.CancelPendingWorldKills() end
    area = area + 1
    open, tail, lastRecord, worldDeath = nil, nil, nil, nil
end

function handlers.ZONE_CHANGED_NEW_AREA()
    local window = open or tail
    if Valid(window) and (not Origin() or not SameScope(window.place, addon.EncounterContext())) then
        Leave("area-changed")
    end
end
function handlers.PLAYER_LEAVING_WORLD()
    Leave("left-world")
    addon.SetBattlegroundEnded(false)
    spiritHealerInRange = nil
end

function handlers.PVP_MATCH_ACTIVE()
    addon.SetBattlegroundEnded(false)
    spiritHealerInRange = nil
    if addon.ResetHonorTracking then addon.ResetHonorTracking() end
end

function handlers.PVP_MATCH_COMPLETE()
    if not addon.BattlegroundMapID() or not addon.IsBattlegroundTrackingEnabled() then return end
    Leave("battleground-match-ended")
    addon.SetBattlegroundEnded(true)
    spiritHealerInRange = nil
    if addon.CloseHonorTracking then addon.CloseHonorTracking() end
end

function handlers.AREA_SPIRIT_HEALER_IN_RANGE()
    if Origin() == "battleground" then spiritHealerInRange = true end
end
function handlers.AREA_SPIRIT_HEALER_OUT_OF_RANGE() spiritHealerInRange = nil end

function addon.OnBattlegroundTrackingChanged()
    Leave("battleground-setting-changed", true)
    addon.ResetWorldTracking()
    if addon.CancelPendingDeath then addon.CancelPendingDeath() end
    if addon.CloseHonorTracking then addon.CloseHonorTracking() end
    if addon.ResetHonorTracking then addon.ResetHonorTracking() end
    if addon.CancelDiagnosticCombat then addon.CancelDiagnosticCombat() end
end
function handlers.PLAYER_LOGOUT()
    Leave("logout")
    if addon.db and addon.RestoreCombatDiagnostics then addon.RestoreCombatDiagnostics(addon.db) end
end

function handlers.DUEL_FINISHED()
    local window = open or LateWindow(addon.EncounterContext())
    if window and (not window.record or not window.record.id) then window.duel = true end
end

local frame = CreateFrame("Frame")
for event in pairs(handlers) do pcall(frame.RegisterEvent, frame, event) end
frame:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
