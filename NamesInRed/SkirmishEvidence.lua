local _, addon = ...

function addon.CombatContactName(unit)
    local name = unit.name
    if not name then return end
    if unit.surname and unit.surname ~= "" then name = name .. " " .. unit.surname end
    name = addon.ManualName(name)
    if addon.HasFullName(name) then return name end
end

local function Index(index, key, entry)
    if index[key] == nil then
        index[key] = entry
    elseif index[key] ~= entry then
        index[key] = false
    end
end

local support = { HealingDone = true, Absorbs = true }
local crossFaction = { DamageTaken = true, EnemyDamageTaken = true, DamageDone = true, Interrupts = true }
local timedDamage = { DamageDone = true, DamageTaken = true, EnemyDamageTaken = true }
local targetFields = { "unitName", "unitClassFilename", "isMob", "isPet", "amount" }
local Evidence = {}

function addon.UniqueCombatPetOwner(owners)
    local owner
    for id in pairs(owners or {}) do
        if owner then return false end
        owner = id
    end
    return owner
end

function addon.NewMeterParticipantEvidence(contacts, petOwners, faction, localID)
    local evidence = setmetatable({
        player = {}, names = {}, fullNames = {}, pet = {}, links = {}, damage = {}, contributions = {},
        contacts = contacts, faction = faction, localID = localID,
    }, { __index = Evidence })
    for guid, contact in pairs(contacts) do
        local player = contact.latest
        if player and player.guid == guid and player.isPlayer == true then
            local name = addon.CombatContactName(player)
            if name then
                local entry = { guid = guid, name = name, player = player }
                Index(evidence.fullNames, name, entry)
                if player.faction == "Alliance" or player.faction == "Horde" then
                    evidence.player[guid] = entry
                    if player.class then Index(evidence.names, name .. "\0" .. player.class, entry) end
                end
            end
        end
    end
    for pet, owners in pairs(petOwners) do
        evidence.pet[pet] = addon.UniqueCombatPetOwner(owners)
    end
    return evidence
end

function Evidence:Source(category, source)
    local guid = source.sourceGUID
    if type(guid) ~= "string" then return nil, "source-guid-" .. (source.status.sourceGUID or "absent") end
    if guid == "" then return nil, "source-guid-empty" end
    local actor = self.player[guid]
    if guid:match("^Pet%-.+") then
        local owner = self.pet[guid]
        if owner == false then return nil, "pet-owner-ambiguous" end
        if not owner then return nil, "pet-owner-unresolved" end
        actor = self.player[owner]
        if not actor then return nil, "pet-owner-contact-unusable" end
    elseif not guid:match("^Player%-.+") then
        return nil, "non-player-source"
    elseif not actor then
        local contact = self.contacts[guid]
        if not contact then return nil, "source-contact-missing" end
        local status = contact.latest and contact.latest.status
        if status and (status.isPlayer == "secret" or status.name == "secret" or status.faction == "secret") then
            return nil, "source-contact-secret"
        end
        return nil, "source-contact-incomplete"
    end
    local friendly = actor.player.faction == self.faction
    if (not friendly and actor.player.opponent ~= true)
        or (category == "DamageTaken" and not friendly)
        or (category == "EnemyDamageTaken" and friendly) then return nil, "source-side-unverified" end
    return actor
end

-- The source is the affected unit in the taken categories. Links are
-- undirected, and repeated spells between the same two players cost one edge.
function Evidence:Link(category, actor, detail, accept, petSource)
    if detail.status.row ~= "readable" then return "detail-" .. detail.status.row end
    if category == "DamageTaken" and not accept and not petSource and actor.guid == self.localID then
        local npcDamage = detail.isMob == true and detail.isPet == false and type(detail.amount) == "number"
            and detail.amount > 0 and detail.amount < math.huge
        self.localNpcDamage = self.localNpcDamage == true or npcDamage
    end
    for _, key in ipairs(targetFields) do
        if detail.status[key] == "secret" then return "target-" .. key .. "-secret" end
    end
    if type(detail.unitName) ~= "string" or detail.unitName == "" then return "target-name-missing" end
    if detail.isMob == true or detail.isPet == true then return "target-not-player" end
    if detail.isMob ~= false or detail.isPet ~= false then return "target-kind-unknown" end
    if type(detail.amount) ~= "number" or not (detail.amount > 0 and detail.amount < math.huge) then
        return "target-amount-missing-or-zero"
    end
    if type(detail.unitClassFilename) ~= "string" or detail.unitClassFilename == "" then return "target-class-missing" end
    local other = self.names[detail.unitName .. "\0" .. detail.unitClassFilename]
    if other == false then return "target-contact-ambiguous" end
    if not other then return "target-contact-missing" end
    if other == actor then return "self-action", other end
    if other.player.faction ~= self.faction and other.player.opponent ~= true then return "target-side-unverified", other end
    local sameSide = actor.player.faction == other.player.faction
    if (support[category] and not sameSide) or (crossFaction[category] and sameSide) then return "unexpected-faction", other end
    if accept and not accept(actor, other) then return "duration-link-unconfirmed", other end
    self:AddLink(category, actor, other, detail.amount, petSource, accept ~= nil or nil)
    return "link", other
end

function Evidence:AddLink(category, actor, other, amount, petSource, corroborated, amountBasis)
    self.links[actor] = self.links[actor] or {}
    self.links[other] = self.links[other] or {}
    self.links[actor][other], self.links[other][actor] = true, true
    local from, to = actor.guid, other.guid
    local taken = category == "DamageTaken" or category == "EnemyDamageTaken"
    if taken then from, to = to, from end
    local pairKey = from .. ":" .. to
    if timedDamage[category] and not amountBasis then
        local totals = self.damage[category] or {}
        self.damage[category] = totals
        local pair = totals[pairKey] or { actorID = from, targetID = to, amount = 0 }
        totals[pairKey] = pair
        pair.amount = pair.amount + amount
    end
    local endpoint = petSource and (taken and "target" or "actor") or nil
    local key = category .. ":" .. pairKey .. ":" .. (endpoint or "")
    self.contributions[key] = { category = category, actorID = from, targetID = to,
        petEndpoint = endpoint, corroborated = corroborated, amountBasis = amountBasis }
end

-- Anchors are GUIDs supplied by the caller. The graph does not depend on kills.
function Evidence:Connected(anchors)
    local reached, queue, additions = {}, {}, {}
    for guid in pairs(anchors) do
        local entry = self.player[guid]
        if entry then
            reached[entry] = true
            queue[#queue + 1] = entry
        end
    end
    local index = 1
    while index <= #queue do
        local entry = queue[index]
        for other in pairs(self.links[entry] or {}) do
            if not reached[other] then
                reached[other] = true
                queue[#queue + 1] = other
                additions[#additions + 1] = other
            end
        end
        index = index + 1
    end
    table.sort(additions, function(a, b) return a.guid < b.guid end)
    return additions, reached
end

-- These are untimed links from the selected meter aggregate, not events.
function Evidence:HostileLinks(reached)
    local result = {}
    for player in pairs(reached) do
        if player.player.faction == self.faction then
            for rival in pairs(self.links[player] or {}) do
                if rival.player.faction ~= self.faction then
                    result[#result + 1] = { allyID = player.guid, opponentID = rival.guid }
                end
            end
        end
    end
    table.sort(result, function(a, b)
        if a.allyID == b.allyID then return a.opponentID < b.opponentID end
        return a.allyID < b.allyID
    end)
    return result
end


-- Take every accepted pair in the connected component before the bounded
-- diagnostic probe can drop rows. The keys make the persisted order stable.
function Evidence:ContributionLinks(reached)
    local keys, result = {}, {}
    for key, link in pairs(self.contributions) do
        if reached[self.player[link.actorID]] and reached[self.player[link.targetID]] then keys[#keys + 1] = key end
    end
    table.sort(keys)
    for _, key in ipairs(keys) do result[#result + 1] = self.contributions[key] end
    return result
end

function Evidence:ApplySourceTotalLinks(links)
    for _, link in ipairs(links or {}) do
        local key = "EnemyDamageTaken:" .. link.attacker.guid .. ":" .. link.victim.guid .. ":"
        if not self.contributions[key] then
            self:AddLink("EnemyDamageTaken", link.victim, link.attacker, link.amount, false, nil, "source-total-matched")
        end
    end
end

local interventionLead = 8
local interventionOpening = 4

local function ContactSamples(contact)
    local samples = {}
    if contact.initial then samples[1] = contact.initial end
    for _, sample in ipairs(contact.changes or {}) do samples[#samples + 1] = sample end
    if contact.latest then samples[#samples + 1] = contact.latest end
    return samples
end

local function VerifiedContact(sample, id, faction, hostile)
    local status = sample.status or {}
    return sample.guid == id and status.guid == "readable" and sample.isPlayer == true
        and status.isPlayer == "readable" and status.faction == "readable"
        and status.opponent == "readable" and sample.opponent == hostile
        and (sample.faction == "Alliance" or sample.faction == "Horde")
        and (sample.faction ~= faction) == hostile and type(sample.uptime) == "number"
end

local function ActiveFocus(sample)
    local status = sample.status
    return sample.dead == false and status.dead == "readable" and sample.inCombat == true
        and status.inCombat == "readable" and status.targetGUID == "readable" and sample.targetGUID
end

-- Later samples can disprove a near-simultaneous pair if either actor
-- visibly moved on before the second observation was collected.
local function FocusHeld(samples, from, through, guid)
    for _, sample in ipairs(samples) do
        if type(sample.uptime) == "number" and sample.uptime > from and sample.uptime <= through then
            local status = sample.status or {}
            if (status.targetGUID == "readable" and sample.targetGUID ~= guid)
                or (status.inCombat == "readable" and sample.inCombat == false)
                or (status.dead == "readable" and sample.dead == true) then return end
        end
    end
    return true
end

-- Roster evidence is scoped to an already proven local encounter. In
-- particular, these observations never create attack or contribution links.
function addon.RecordInterventionRoster(battle, segment, index, contacts, early, start, finish, joinOffset)
    if battle.origin == "battleground" or battle.manual
        or type(start) ~= "number" or type(finish) ~= "number" then return end
    local localPlayer = battle.allies[1]
    local localContact = localPlayer and contacts[localPlayer.id]
    local player = localContact and localContact.initial
    local faction = player and player.faction
    if (faction ~= "Alliance" and faction ~= "Horde")
        or not VerifiedContact(player, localPlayer.id, faction, false)
        or player.uptime < start or player.uptime > start + interventionOpening then return end
    local base = addon.SkirmishDeathEvidence.SegmentStart(battle, segment)
    if not base then return end
    base = base + (joinOffset or 0)
    local directlyLinked = {}
    local function Link(action)
        if action.actorID == localPlayer.id and action.targetID then directlyLinked[action.targetID] = true end
        if action.targetID == localPlayer.id and action.actorID then directlyLinked[action.actorID] = true end
    end
    for _, event in ipairs(battle.events) do
        if event.kind == "kill" and type(event.offset) == "number"
            and event.offset >= base and event.offset <= base + finish - start then Link(event) end
    end
    for _, action in ipairs(segment.actions or {}) do Link(action) end
    for _, link in ipairs(segment.contributionLinks or {}) do
        if not link.corroborated then Link(link) end
    end
    local samplesByID = {}
    for id, contact in pairs(contacts) do samplesByID[id] = ContactSamples(contact) end
    for _, sample in ipairs(early or {}) do
        if type(sample.guid) == "string" then
            local samples = samplesByID[sample.guid] or {}
            samples[#samples + 1] = sample
            samplesByID[sample.guid] = samples
        end
    end
    local focus, roster, firstDeath = {}, {}, {}
    local function BoundDeath(id, at)
        if not firstDeath[id] or at < firstDeath[id] then firstDeath[id] = at end
    end
    for _, event in ipairs(battle.events) do
        if addon.Ledger.IndicatesDeath(event) and event.targetID and type(event.offset) == "number"
            and event.offset >= base and event.offset <= base + finish - start then
            BoundDeath(event.targetID, start + event.offset - base)
        end
    end
    for _, ally in ipairs(battle.allies) do roster[ally.id] = true end
    for _, enemy in ipairs(battle.enemies) do
        roster[enemy.id] = true
        local samples = samplesByID[enemy.id] or {}
        local anchored
        for _, sample in ipairs(samples) do
            if VerifiedContact(sample, enemy.id, faction, true) and sample.uptime >= start and sample.uptime <= finish then
                if directlyLinked[enemy.id] and sample.uptime <= start + interventionOpening
                    and sample.inCombat == true and sample.status.inCombat == "readable" then anchored = true end
                if sample.dead == true and sample.feign == false
                    and sample.status.dead == "readable" and sample.status.feign == "readable" then
                    BoundDeath(enemy.id, sample.uptime)
                end
            end
        end
        if directlyLinked[enemy.id] then
            for _, sample in ipairs(samples) do
                local readable = VerifiedContact(sample, enemy.id, faction, true)
                local earlyFocus = readable and anchored and sample.uptime >= start - interventionLead
                    and sample.uptime <= start + interventionOpening
                local liveFocus = readable and sample.uptime > start + interventionOpening
                if (earlyFocus or liveFocus) and ActiveFocus(sample)
                    and sample.uptime <= finish and (not firstDeath[enemy.id] or sample.uptime < firstDeath[enemy.id]) then
                    local id = sample.targetGUID
                    local list = focus[id] or {}
                    list[#list + 1] = { id = enemy.id, uptime = sample.uptime, opening = earlyFocus }
                    focus[id] = list
                end
            end
        end
    end
    local accepted, rejected = {}, {}
    for id, observations in pairs(focus) do
        if type(id) == "string" and id:match("^Player%-.+") and not roster[id] then
            local identity, corpse, active, reciprocal, pairedIdentity, first, repeated, two, conflict
            for _, ally in ipairs(samplesByID[id] or {}) do
                local status = ally.status or {}
                if (status.guid == "readable" and ally.guid ~= id)
                    or (status.faction == "readable" and ally.faction ~= faction) then conflict = true end
                if VerifiedContact(ally, id, faction, false) and ally.pvp == true and ally.status.pvp == "readable"
                    and ally.uptime >= start - interventionLead and ally.uptime <= finish then
                    local name = addon.CombatContactName(ally)
                    if name and (not identity or ally.uptime > identity.uptime) then identity = ally end
                    if ally.dead == true and ally.feign == false and ally.status.dead == "readable"
                        and ally.status.feign == "readable" and ally.uptime <= start + 20
                        and (not corpse or ally.uptime < corpse) then corpse = ally.uptime end
                    for _, observation in ipairs(observations) do
                        local beforeDeath = not firstDeath[observation.id] or ally.uptime < firstDeath[observation.id]
                        if name and beforeDeath and ActiveFocus(ally) == observation.id
                            and math.abs(ally.uptime - observation.uptime) <= 2
                            and (observation.opening or (FocusHeld(samplesByID[observation.id], observation.uptime, ally.uptime, id)
                                and FocusHeld(samplesByID[id], ally.uptime, observation.uptime, observation.id))) then
                            if not reciprocal or observation.uptime < reciprocal.uptime
                                or (observation.uptime == reciprocal.uptime and observation.id < reciprocal.id) then
                                reciprocal, pairedIdentity = observation, ally
                            end
                        end
                    end
                    if ally.uptime <= start + interventionOpening and ally.inCombat == true
                        and ally.dead == false and ally.status.inCombat == "readable"
                        and ally.status.dead == "readable" then active = true end
                end
            end
            for _, observation in ipairs(observations) do
                if observation.opening and observation.uptime >= start
                    and (not first or observation.uptime < first.uptime
                        or (observation.uptime == first.uptime and observation.id < first.id)) then first = observation end
            end
            if first then
                if corpse and corpse < first.uptime and not reciprocal then corpse = nil end
                for _, observation in ipairs(observations) do
                    local gap = observation.uptime - first.uptime
                    if gap <= 2 and gap >= 0 and observation.id ~= first.id then two = true end
                    if gap >= 0.2 and gap <= 16 and (not corpse or observation.uptime <= corpse) then repeated = true end
                end
            end
            local witness = reciprocal or (first and two and repeated and (active or corpse) and first)
            if pairedIdentity then identity = pairedIdentity end
            if identity and witness and not conflict then
                if corpse and corpse < witness.uptime then corpse = nil end
                accepted[#accepted + 1] = { guid = id, name = addon.CombatContactName(identity), player = identity,
                    opponentID = witness.id, focusOffset = witness.uptime - start,
                    corpseOffset = corpse and corpse - start, basis = reciprocal and "reciprocal-combat-focus" or "repeated-hostile-focus" }
            else
                local reason = conflict and "conflicting-contact-identity"
                    or (identity and "insufficient-connected-focus" or "friendly-identity-unverified")
                rejected[reason] = (rejected[reason] or 0) + 1
            end
        end
    end
    if next(rejected) or not segment.interventionRoster then
        segment.interventionRejected = next(rejected) and rejected or nil
    end
    if #accepted == 0 then return end
    table.sort(accepted, function(a, b) return a.guid < b.guid end)
    segment.interventionRoster = segment.interventionRoster or {}
    for _, entry in ipairs(accepted) do
        addon.RecordWorldMeterParticipant(battle, entry, faction)
        segment.interventionRoster[#segment.interventionRoster + 1] = {
            allyID = entry.guid, opponentID = entry.opponentID, focusOffset = entry.focusOffset,
            corpseOffset = entry.corpseOffset, basis = entry.basis,
        }
        if entry.corpseOffset and base + entry.corpseOffset >= 0 then
            local offset = base + entry.corpseOffset
            local stamp = { offset = offset }
            if not addon.Ledger.IndicatesDeath(addon.Ledger.LatestParticipantLife(battle, entry.guid, stamp)) then
                local at = #battle.events + 1
                while at > 1 and addon.Ledger.LaterBattleEvent(battle.events[at - 1], stamp) do at = at - 1 end
                local recaps = battle.recoveredDeathRecaps
                if recaps then
                    for j = #battle.events, at, -1 do recaps[j + 1] = recaps[j] end
                    recaps[at] = nil
                end
                table.insert(battle.events, at, { kind = "death", targetID = entry.guid, offset = offset,
                    source = "intervention-corpse-observed", observedDead = true, pvpLinked = false, segmentIndex = index })
            end
        end
    end
    return true
end
