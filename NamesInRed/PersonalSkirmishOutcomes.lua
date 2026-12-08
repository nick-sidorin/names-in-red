local _, addon = ...
local Ledger = addon.Ledger
local DeathEvidence = addon.SkirmishDeathEvidence
local version = 7
local deathLinkAge = DeathEvidence.timedActionAge

local function LastSegment(observation)
    local segments = observation.segments
    return segments and segments[#segments]
end

local function Hostility(battle, observation, sides, me)
    local last, lastLocalAction, targets = nil, nil, {}
    local function Add(actor, target, offset)
        if sides[actor] and sides[target] and sides[actor] ~= sides[target] and type(offset) == "number" then
            last = math.max(last or offset, offset)
            local offsets = targets[target] or {}
            offsets[#offsets + 1] = offset
            targets[target] = offsets
        end
    end
    for _, segment in ipairs(observation.segments or {}) do
        local start = DeathEvidence.SegmentStart(battle, segment)
        for _, action in ipairs(segment.actions or {}) do
            if start and type(action.last) == "number" then
                if type(action.first) == "number" and action.first < action.last then
                    Add(action.actorID, action.targetID, start + action.first)
                end
                for _, offset in ipairs(action.intermediateOffsets or {}) do
                    Add(action.actorID, action.targetID, start + offset)
                end
                local offset = start + action.last
                Add(action.actorID, action.targetID, offset)
                if action.actorID == me then lastLocalAction = math.max(lastLocalAction or offset, offset) end
            end
        end
    end
    local action = observation.assessment and observation.assessment.lastAction
    if action then Add(action.actorID, action.targetID, action.offset) end
    for _, event in ipairs(battle.events) do
        if event.kind == "kill" then Add(event.actorID, event.targetID, event.offset) end
    end
    return last, targets, lastLocalAction
end

local function OpposedKill(event, sides)
    return event.kind == "kill" and sides[event.actorID] and sides[event.targetID] ~= sides[event.actorID]
end

local function LinkedCorpse(event, attacks, prior)
    if event.pvpLinked ~= nil then return event.pvpLinked == true end
    if type(event.offset) ~= "number" then return end
    for _, offset in ipairs(attacks or {}) do
        if offset <= event.offset and event.offset - offset <= deathLinkAge
            and (not prior or type(prior.offset) ~= "number" or offset > prior.offset) then return true end
    end
end

local function ReconstructLives(battle, sides, me, attacks, first, last, lateFirst, lateLast)
    local timeline, life, eventIndexes, episodes = {}, {}, {}, {}
    for index, event in ipairs(battle.events) do
        if sides[event.targetID] and (Ledger.IndicatesDeath(event) or event.kind == "revive") then
            timeline[#timeline + 1] = event
            eventIndexes[event] = index
        end
    end
    -- Samples refine the latest life state. They do not attribute a death
    -- to PvP or rewrite earlier timeline rows.
    local function AddSample(sample)
        for id, unit in pairs(sample and sample.units or {}) do
            if sides[id] and type(unit.dead) == "boolean" then
                local event = { targetID = id, kind = unit.dead and "death" or "revive",
                    offset = sample.offset, time = sample.at, pvpLinked = false, sampled = true }
                local index = #timeline + 1
                while index > 1 and Ledger.LaterBattleEvent(timeline[index - 1], event) do index = index - 1 end
                table.insert(timeline, index, event)
            end
        end
    end
    AddSample(first)
    AddSample(last)
    AddSample(lateFirst)
    AddSample(lateLast)
    for _, event in ipairs(timeline) do
        local id = event.targetID
        local state = life[id] or {}
        life[id] = state
        if event.kind == "revive" then
            if not event.sampled or not state.dead or Ledger.CanObserveRevival(state.lastDeath, event) then
                if state.dead then
                    state.revival = event
                    state.episode.revival = event
                    state.episode = nil
                end
                state.dead, state.recap, state.lastDeath = false, nil, nil
            end
        else
            local index = eventIndexes[event]
            local recap = index and DeathEvidence.EventRecap(battle, event, index)
            local stamp = recap and recap.recapTimestamp
            local distinctRecap = stamp and state.recap and stamp > state.recap
            if distinctRecap then
                -- Distinct validated server recaps imply a new local life.
                state.episode = nil
            end
            if not state.episode then
                local episode = { targetID = id, first = event, after = distinctRecap and state.lastDeath or state.revival }
                state.episode = episode
                state.episodes = state.episodes or {}
                state.episodes[#state.episodes + 1] = episode
                episodes[#episodes + 1] = episode
            end
            local episode = state.episode
            if not event.sampled then
                episode.event = episode.event or event
                episode.index = episode.index or index
                if recap then episode.recap = recap end
                if OpposedKill(event, sides) and not episode.kill then
                    episode.kill, episode.killIndex = event, eventIndexes[event]
                end
                if recap and recap.nonPvPLethal then episode.nonPvPLethal = recap.nonPvPLethal end
                if event.nonPvPLethal or (event.kind == "kill" and DeathEvidence.IsCreatureSource(event.actorID)) then
                    episode.nonPvPLethal = event.nonPvPLethal or "npc"
                end
            end
            local linked = OpposedKill(event, sides)
                or (event.kind == "death" and (event.pvpLinked == true
                    or (id ~= me and LinkedCorpse(event, attacks[id], state.revival))))
            if linked and not episode.witnessedDeath then episode.witnessedDeath = event end
            state.dead, state.lastDeath = true, event
            if stamp then state.recap = stamp end
        end
    end
    return life, episodes
end

local function ConfirmDeaths(observation, segments, sides, life, episodes, me)
    local counts = { friendly = 0, enemy = 0 }
    for _, episode in ipairs(episodes) do
        local id, event = episode.targetID, episode.event
        if event then
            episode.meterPhase, episode.meterAttacks, episode.meterRejection, episode.rejectedSegment =
                DeathEvidence.MeterForEpisode(segments, sides, life, episode, me)
            if episode.kill then
                episode.pvpDeath, episode.qualification = episode.witnessedDeath or episode.kill, "finishing-blow"
            elseif episode.nonPvPLethal then
                local contributor = id == me and DeathEvidence.NonPvPContributor(episode, sides, segments)
                if contributor then
                    episode.nonPvPContributor = contributor
                    episode.pvpDeath, episode.qualification = event, "hostile-pressure-npc-finisher"
                else
                    episode.qualification = "non-pvp-lethal"
                end
            elseif event.pvpLinked == false then
                episode.qualification = "explicitly-unlinked"
            elseif id == me and episode.recap and episode.recap.petFinisher then
                episode.pvpDeath, episode.qualification = event, "hostile-pet-finisher"
            else
                episode.pvpDeath = episode.witnessedDeath
                if episode.pvpDeath then
                    episode.qualification = "witnessed-link"
                elseif id == me then
                    episode.pvpDeath, episode.qualification = DeathEvidence.ConfirmLocalMeterDeath(observation, episode)
                elseif episode.meterAttacks and next(episode.meterAttacks) then
                    episode.pvpDeath, episode.qualification = event, "meter-linked-corpse"
                end
            end
        end
        if episode.pvpDeath then
            counts[sides[id]] = counts[sides[id]] + 1
            local state = life[id]
            if state.episode == episode then
                state.linked, state.death = true, episode.pvpDeath
            else
                state.priorDeath = episode.pvpDeath
            end
        end
    end
    return counts
end

-- Shared life reconstruction for the outcome and rival projections.
function addon.AnalyzeSkirmishLives(battle)
    local observation = battle.observation or {}
    local participation, assessment = observation.participation, observation.assessment or {}
    local sides, me = {}, nil
    for key, side in pairs({ friendly = battle.allies, enemy = battle.enemies }) do
        for _, player in ipairs(side) do
            if player.id then sides[player.id] = key end
            if key == "friendly" and player.isSelf then me = player.id end
        end
    end
    local first, last, lateFirst, lateLast
    if participation then
        first, last = participation.first, participation.last
        lateFirst, lateLast = participation.lateFirst, participation.lateLast
    else
        first, last = assessment.first, assessment.last
    end
    local lastAction, attacks, historicalReturn = Hostility(battle, observation, sides, me)
    local life, episodes = ReconstructLives(battle, sides, me, attacks, first, last, lateFirst, lateLast)
    local segments = DeathEvidence.Segments(battle)
    local counts = ConfirmDeaths(observation, segments, sides, life, episodes, me)
    return { sides = sides, me = me, first = first, last = last, lateFirst = lateFirst, lateLast = lateLast,
        lastAction = lastAction, historicalReturn = historicalReturn, counts = counts, life = life,
        episodes = episodes, segments = segments }
end

local function TerminalEvidence(battle, segment, first, last, lastAction, life, unreturned)
    if not first or not last or type(first.offset) ~= "number" or type(last.offset) ~= "number"
        or last.offset <= first.offset or (lastAction and first.offset < lastAction) then return end
    local summary, visibleOpposition, briefAllyCombat = {}, false, false
    for key, side in pairs({ friendly = battle.allies, enemy = battle.enemies }) do
        local eliminated, survivor = #side > 0, false
        for _, player in ipairs(side) do
            local id = player.id
            local a, b = (first.units or {})[id], (last.units or {})[id]
            local dead = life[id] and life[id].linked
            if key == "enemy" and ((a and a.dead == false and a.combat == false)
                or (b and b.dead == false and b.combat == false)) then visibleOpposition = true end
            if not dead then
                eliminated = false
                if (a and a.dead ~= true and a.combat == true) or (b and b.dead ~= true and b.combat == true) then
                    if key ~= "friendly" or player.isSelf or not a or not b or a.dead ~= false
                        or b.dead ~= false or b.combat ~= false then return nil, nil, true end
                    briefAllyCombat = true
                end
                local contact = segment and segment.contacts and segment.contacts[id]
                if not a and not b and contact and contact.signal == "nameplate-removed" and contact.inCombat == true then
                    return
                end
                if id ~= unreturned and a and b and a.dead == false and b.dead == false
                    and a.combat == false and b.combat == false then
                    survivor = true
                end
            end
        end
        summary[key] = { eliminated = eliminated, survivor = survivor }
    end
    local friendly, enemy = summary.friendly, summary.enemy
    if friendly.eliminated and enemy.eliminated then return "draw", "mutual-elimination" end
    if briefAllyCombat then return nil, nil, enemy.eliminated and "brief-ally-combat" or true end
    if enemy.eliminated and friendly.survivor then return "win", "enemy-elimination" end
    if friendly.eliminated and enemy.survivor then return "loss", "friendly-elimination" end
    if (friendly.survivor or enemy.survivor) and (not unreturned or visibleOpposition) then
        return nil, "observed-disengagement"
    end
end

local function ExitElimination(battle, analysis, assessment)
    local phase = analysis.segments[#analysis.segments]
    local finish = phase and phase.finish
    if not finish or #battle.enemies == 0 or (analysis.lastAction and analysis.lastAction > finish) then return end
    local segment = phase.evidence
    local contact = segment.contacts and segment.contacts[analysis.me]
    local readExit = contact and contact.signal == "combat-end" and contact.deadStatus == "readable"
        and contact.dead == false and contact.inCombat == false and DeathEvidence.IsNumber(contact.last)
        and math.abs(phase.start + contact.last - finish) <= 0.05
    if not segment.outgoingLocalSurvivor and (segment.endReason ~= "local-combat-ended"
        or not (segment.localExitAlive or readExit)) then return end
    -- The last segment supplies the exit. Opponents' latest life episodes
    -- belong to the whole connected record and can begin in earlier segments.
    local firstRevival
    for _, rival in ipairs(battle.enemies) do
        local state = analysis.life[rival.id]
        local episode = state and state.episodes and state.episodes[#state.episodes]
        local death, revival = episode and episode.pvpDeath, episode and episode.revival
        if not death or not DeathEvidence.IsNumber(death.offset) or death.offset > finish then return end
        if revival then
            if not DeathEvidence.IsNumber(revival.offset) or revival.offset <= finish then return end
            firstRevival = math.min(firstRevival or revival.offset, revival.offset)
        end
    end
    if firstRevival then
        local function ActiveRival(sample)
            if not sample or not DeathEvidence.IsNumber(sample.offset) or sample.offset < firstRevival then return end
            for id, unit in pairs(sample.units or {}) do
                if analysis.sides[id] == "enemy" and unit.dead == false and unit.combat == true then return true end
            end
        end
        if ActiveRival(analysis.first) or ActiveRival(analysis.last) or ActiveRival(analysis.lateFirst)
            or ActiveRival(analysis.lateLast) or ActiveRival(assessment.first) or ActiveRival(assessment.last) then return end
    end
    -- A late aggregate receipt before the observed revival can describe the
    -- old life. Receipts after revival leave the boundary ambiguous.
    local pair = assessment.meterPair
    if pair and DeathEvidence.Opponents(analysis.sides, pair.actorID, pair.targetID)
        and DeathEvidence.IsNumber(assessment.lastMeterActivity)
        and assessment.lastMeterActivity >= (firstRevival or finish) and assessment.lastMeterActivity > finish then return end
    return true, firstRevival and finish
end

-- Operates on saved records and plain evidence. No client state or clock reads.
function addon.EvaluatePersonalSkirmish(battle)
    local observation = battle.observation
    local participation = observation and observation.participation
    if participation and participation.state ~= "finalized" then
        return { version = version, lifecycle = participation.state }
    end
    local analysis = addon.AnalyzeSkirmishLives(battle)
    local me, life, counts = analysis.me, analysis.life, analysis.counts
    local first, last, lateFirst, lateLast = analysis.first, analysis.last, analysis.lateFirst, analysis.lateLast
    local assessment = observation and observation.assessment or {}
    local segment = observation and LastSegment(observation)
    local boundary = participation and participation.boundary or assessment.interrupted
        or (segment and segment.observationStopped)
    local lastAction, historicalReturn = analysis.lastAction, analysis.historicalReturn
    if participation and participation.lifeChangedAt then
        lastAction = math.max(lastAction or 0, participation.lifeChangedAt)
    end
    local result = { version = version, lifecycle = "finalized",
        finalizedBy = participation and (participation.boundary or "boundary-unavailable") or "historical",
        coverage = "insufficient", outcome = "unknown", reason = "insufficient-ending-evidence",
        casualties = counts, life = {} }
    for id, state in pairs(life) do
        result.life[id] = state.dead and (state.linked and "pvp-dead" or "dead") or "alive"
    end
    result.boundary = boundary
    if not me then return result end
    local localLife = life[me]
    -- A resurrection by itself is not a return to the confrontation.
    local personalDeath = localLife and (localLife.death or localLife.priorDeath)
    local returned = participation and participation.returnedAt
    if not participation and localLife and localLife.revival and historicalReturn
        and type(localLife.revival.offset) == "number" and historicalReturn > localLife.revival.offset then
        returned = historicalReturn
    end
    if personalDeath and returned and type(personalDeath.offset) == "number" and returned > personalDeath.offset then
        personalDeath = nil
    end
    if #battle.enemies == 0 and not personalDeath then return result end
    local unreturned = personalDeath and me
    local exitWin, lifeCutoff
    if not unreturned and not (localLife and localLife.dead) then
        exitWin, lifeCutoff = ExitElimination(battle, analysis, assessment)
    end
    local outcome, ending, active = TerminalEvidence(battle, segment, lateFirst, lateLast, lastAction, life, unreturned)
    if not ending and active ~= true then
        -- A short burst of ally combat can be unrelated to an eliminated
        -- opponent. Preserve earlier elimination only if no later linked
        -- action or meter increase contradicts those samples.
        local cutoff = lastAction
        local pair = assessment.meterPair
        if active and pair and DeathEvidence.Opponents(analysis.sides, pair.actorID, pair.targetID)
            and DeathEvidence.IsNumber(assessment.lastMeterActivity) then
            cutoff = math.max(cutoff or 0, assessment.lastMeterActivity)
        end
        local earlier, observed = TerminalEvidence(battle, segment, first, last, cutoff, life, unreturned)
        if not active or observed == "enemy-elimination" then outcome, ending = earlier, observed end
    end
    -- A verified exit after enemy elimination settles a window when later
    -- samples are unavailable or describe a later life outside that fight.
    if exitWin and (lifeCutoff or (not outcome and not active)) then
        outcome, ending = "win", "enemy-elimination"
        result.lifeCutoff = lifeCutoff
        result.life[me] = "alive"
    end
    if lifeCutoff then
        for _, rival in ipairs(battle.enemies) do
            result.life[rival.id] = "pvp-dead"
        end
    end
    if not outcome and personalDeath and battle.rosterComplete == true and #battle.allies == 1 and #battle.enemies == 1 then
        local rival = battle.enemies[1].id
        local sample = lateLast and lateLast.units and lateLast.units[rival] and lateLast or last
        local survivor = sample and sample.units and sample.units[rival]
        if personalDeath.actorID == rival and survivor and survivor.dead == false
            and Ledger.LaterBattleEvent({ time = sample.at, offset = sample.offset }, personalDeath) then
            outcome, ending = "loss", "friendly-elimination"
        end
    end
    if ending then
        result.coverage, result.reason = "observed-ending", ending
        if boundary == "quiet-timeout" then result.boundary = "observed-ending" end
        if not outcome then
            outcome = counts.friendly < counts.enemy and "win" or (counts.friendly > counts.enemy and "loss" or "draw")
        end
        result.outcome = outcome
    elseif personalDeath then
        result.coverage, result.reason, result.outcome = "partial", "terminal-personal-death", "loss"
    end
    if result.boundary == "quiet-timeout" then result.boundary = "observation-expired" end
    return result
end

function addon.RefreshPersonalSkirmish(battle, loading, evidenceChanged)
    local observation = battle.observation
    if battle.manual or battle.outcome or not observation or not observation.assessment then return end
    local participation = observation.participation
    if loading and participation and participation.state ~= "finalized" then
        participation.state, participation.boundary = "finalized", "reload"
    elseif loading and not evidenceChanged and battle.personalOutcome and type(battle.personalOutcome.version) == "number"
        and battle.personalOutcome.version >= version then
        return
    end
    if participation or loading then battle.personalOutcome = addon.EvaluatePersonalSkirmish(battle) end
end
