local _, addon = ...
local Ledger = addon.Ledger

function Ledger.IsWorldRivalEncounter(db, encounter)
    local battle = encounter.skirmishID and db.skirmishes and db.skirmishes[encounter.skirmishID]
    local origin = battle and battle.origin or encounter.origin
    return origin == nil or origin == "world"
end

function Ledger.WorldRivalStats(db, id)
    local rival = db.rivals[id]
    local result = Ledger.SummarizeLegacyRival(rival and rival.encounters, id, function(entry)
        return not entry.skirmishID and Ledger.IsWorldRivalEncounter(db, entry)
    end)
    for _, entry in ipairs(Ledger.RivalSkirmishes(db, id)) do
        if Ledger.IsWorldRivalEncounter(db, entry) then
            result.available = true
            result.wins = result.wins + entry.contributionWins
            result.losses = result.losses + entry.contributionLosses
            result.legacyWins = result.legacyWins + entry.legacyWins
            result.legacyLosses = result.legacyLosses + entry.legacyLosses
            result.honorableKills = result.honorableKills + entry.honorableKills
            result.honor = result.honor + entry.honor
        end
    end
    result.wins = result.wins + result.manualWins
    result.losses = result.losses + result.manualLosses
    return result
end

local function PlayerGUID(id)
    return type(id) == "string" and id:match("^Player%-.+") ~= nil
end

local function ReadMatchRows(match, id)
    local player, rival
    for _, row in ipairs(match.players or {}) do
        if row.isSelf then
            if player then return nil, nil, true end
            player = row
        end
        if row.guid == id then
            if rival then return nil, nil, true end
            rival = row
        end
    end
    return player, rival, player ~= nil and player == rival
end

local function KnownTeam(team)
    return team == 0 or team == 1
end

local function ScoreboardZeros(player, rival)
    return player.killingBlows == 0 or rival.deaths == 0,
        player.deaths == 0 or rival.killingBlows == 0
end

local function RivalBattlegroundScopes(db, id)
    local scopes, zeroKills, zeroDeaths = {}, true, true
    for key, match in pairs(db.battlegroundArchive or {}) do
        local player, rival, conflict = ReadMatchRows(match, id)
        local team = match.localTeam or (player and player.faction)
        local ready = player and not conflict and KnownTeam(team) and (player.faction == nil or player.faction == team)
            and (not rival or KnownTeam(rival.faction))
        local opposing = ready and rival and rival.faction ~= team
        if opposing then
            -- Retain conservative zero coverage even for duplicate snapshots.
            local noKills, noDeaths = ScoreboardZeros(player, rival)
            zeroKills, zeroDeaths = zeroKills and noKills, zeroDeaths and noDeaths
        elseif conflict or (player and rival and not ready) then
            zeroKills, zeroDeaths = false, false
        end
        scopes[#scopes + 1] = {
            match = match, player = player, rival = rival, localTeam = team, key = key,
            opposing = opposing, eligible = ready and (not rival or opposing), personal = {},
        }
    end
    table.sort(scopes, function(a, b)
        local left, right = a.match.finishedAt or 0, b.match.finishedAt or 0
        if left ~= right then return left > right end
        return tostring(a.key) < tostring(b.key)
    end)
    local seen = {}
    for _, entry in ipairs(scopes) do
        local key = entry.match.id or entry.key
        local previous = seen[key]
        entry.duplicateOf = previous
        if not previous then
            seen[key] = entry
        elseif entry.match ~= previous.match and (entry.match.map ~= previous.match.map
            or entry.match.finishedAt ~= previous.match.finishedAt or entry.match.duration ~= previous.match.duration
            or entry.localTeam ~= previous.localTeam or entry.eligible ~= previous.eligible
            or (entry.player and entry.player.guid) ~= (previous.player and previous.player.guid)
            or (entry.rival and entry.rival.faction) ~= (previous.rival and previous.rival.faction)) then
            previous.conflicting = true
            zeroKills, zeroDeaths = false, false
        end
    end
    return scopes, zeroKills, zeroDeaths
end

local function BattlePlayer(battle, id)
    local player, enemy
    for _, ally in ipairs(battle.allies) do
        if ally.isSelf then
            if player or not PlayerGUID(ally.id) or ally.id == id then return end
            player = ally.id
        end
    end
    for _, opponent in ipairs(battle.enemies) do
        if opponent.rivalID == id and opponent.id == id then enemy = true; break end
    end
    if enemy then return player end
end

local function PositiveNumber(value)
    return type(value) == "number" and value > 0 and value < math.huge
end

local function EventTime(event, recap)
    -- Both persisted event.time and the validated native recap stamp use server seconds.
    -- Offsets and client uptime cannot be compared to an archive completion timestamp.
    if recap then
        local time = math.floor(recap)
        if event.time == nil or event.time == time then return time end
    elseif PositiveNumber(event.time) then
        return event.time
    end
end

local function FindEventMatch(scopes, player, map, time)
    if not (PositiveNumber(map) and PositiveNumber(time)) then return end
    local found, uncertain
    for _, entry in ipairs(scopes) do
        local match = entry.match
        local canonical = entry.duplicateOf or entry
        -- Every known interval of a conflicted ID can veto a different match.
        if (entry == canonical or canonical.conflicting) and match.map == map
            and PositiveNumber(match.duration) and PositiveNumber(match.finishedAt)
            and match.duration < match.finishedAt and time >= match.finishedAt - match.duration
            and time <= match.finishedAt then
            if canonical.conflicting then return false end
            local localGUID = entry.player and entry.player.guid
            if localGUID == player then
                if found or not entry.eligible then return false end
                found = entry
            elseif not PlayerGUID(localGUID) then
                uncertain = true
            end
        end
    end
    if uncertain then return false end
    return found
end

local function ConfirmedDirection(event, player, rival)
    if event.kind ~= "kill" or event.petFinisher then return end
    if event.source == "party-kill" and event.actorID == player and event.targetID == rival then return "kills" end
    if event.source == "death-recap" and event.actorID == rival and event.targetID == player then return "deaths" end
end

function Ledger.BattlegroundRivalStats(db, id)
    local result = {}
    if not PlayerGUID(id) then return result, {} end
    local scopes, zeroKills, zeroDeaths = RivalBattlegroundScopes(db, id)
    local confirmed, unassigned = { kills = 0, deaths = 0 }, { kills = 0, deaths = 0 }
    local recaps, events, seen = {}, {}, {}
    local historical = false
    for _, entry in ipairs(Ledger.RivalSkirmishes(db, id)) do
        if entry.origin == "battleground" then
            local battle = db.skirmishes[entry.skirmishID]
            if not (battle.manual or battle.demoFaction) then
                historical = true
                local player = BattlePlayer(battle, id)
                if player then
                    for _, event in ipairs(battle.events) do
                        local direction = ConfirmedDirection(event, player, id)
                        if direction and not seen[event] then
                            seen[event] = true
                            local recap = direction == "deaths" and PositiveNumber(event.recapTimestamp) and event.recapTimestamp or nil
                            local map = PositiveNumber(battle.instanceMapID) and battle.instanceMapID
                            local match = FindEventMatch(scopes, player, map, EventTime(event, recap))
                            if recap and not recaps[player] then recaps[player] = {} end
                            local byStamp = recap and recaps[player]
                            local previous = byStamp and byStamp[recap]
                            if previous then
                                -- A more complete copy can supply missing scope. Conflicting
                                -- assignments keep this death in the historical total only.
                                if (map and previous.map and map ~= previous.map)
                                    or (match ~= nil and previous.match ~= nil and previous.match ~= match) then
                                    previous.match = false
                                elseif previous.match == nil then
                                    previous.match = match
                                end
                                previous.map = previous.map or map
                            else
                                local fact = { direction = direction, match = match, map = map }
                                events[#events + 1] = fact
                                if byStamp then byStamp[recap] = fact end
                            end
                        end
                    end
                end
            end
        end
    end
    local rival = db.rivals[id]
    for _, entry in ipairs(rival and rival.encounters or {}) do
        -- Legacy directional BG records without preserved source are not enough
        -- to prove a kill or to establish coverage for a zero.
        if entry.origin == "battleground" and not entry.manual then historical = true end
    end
    for _, fact in ipairs(events) do
        local direction = fact.direction
        confirmed[direction] = confirmed[direction] + 1
        if fact.match then
            local score = fact.match.personal
            score[direction] = (score[direction] or 0) + 1
        else
            unassigned[direction] = unassigned[direction] + 1
        end
    end
    local matches = {}
    for _, entry in ipairs(scopes) do
        local personal = entry.personal
        if not entry.duplicateOf and not entry.conflicting and (entry.opposing or personal.kills or personal.deaths) then
            -- A historical participant belongs to the profile projection only.
            local opponent = entry.rival or { guid = id, name = rival and rival.displayName }
            local noKills, noDeaths = ScoreboardZeros(entry.player, opponent)
            if noKills and not personal.kills then personal.kills = 0 end
            if noDeaths and not personal.deaths then personal.deaths = 0 end
            entry.rival = opponent
            matches[#matches + 1] = entry
        end
    end
    if #matches > 0 then result.matches = #matches end
    if confirmed.kills > 0 or (not historical and #matches > 0 and zeroKills) then result.kills = confirmed.kills end
    if confirmed.deaths > 0 or (not historical and #matches > 0 and zeroDeaths) then result.deaths = confirmed.deaths end
    result.unassigned = unassigned
    return result, matches
end
