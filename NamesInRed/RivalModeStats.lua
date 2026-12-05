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
            if player then return end
            player = row
        end
        if row.guid == id then
            if rival then return end
            rival = row
        end
    end
    if player and rival and player ~= rival then return player, rival end
end

local function KnownTeam(team)
    return team == 0 or team == 1
end

function Ledger.RivalBattlegroundMatches(db, id)
    local matches, zeroKills, zeroDeaths = {}, true, true
    if not PlayerGUID(id) then return matches end
    for key, match in pairs(db.battlegroundArchive or {}) do
        local player, rival = ReadMatchRows(match, id)
        if player then
            local team = match.localTeam or player.faction
            if not KnownTeam(team) or not KnownTeam(rival.faction)
                or (player.faction ~= nil and player.faction ~= team) then
                zeroKills, zeroDeaths = false, false
            elseif team ~= rival.faction then
                -- Retain conservative zero coverage even when an archive contains duplicate snapshots.
                zeroKills = zeroKills and (player.killingBlows == 0 or rival.deaths == 0)
                zeroDeaths = zeroDeaths and (player.deaths == 0 or rival.killingBlows == 0)
                matches[#matches + 1] = { match = match, player = player, rival = rival, localTeam = team, key = key }
            end
        end
    end
    table.sort(matches, function(a, b)
        local left, right = a.match.finishedAt or 0, b.match.finishedAt or 0
        if left ~= right then return left > right end
        return tostring(a.key) < tostring(b.key)
    end)
    local seen, count = {}, 0
    for _, entry in ipairs(matches) do
        local id = entry.match.id or entry.key
        if not seen[id] then
            seen[id] = true
            count = count + 1
            matches[count] = entry
        end
    end
    for index = #matches, count + 1, -1 do matches[index] = nil end
    return matches, zeroKills, zeroDeaths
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

function Ledger.BattlegroundRivalStats(db, id)
    local result = {}
    if not PlayerGUID(id) then return result, {} end
    local confirmedKills, confirmedDeaths = 0, 0
    local seenRecaps = {}
    local historical = false
    for _, entry in ipairs(Ledger.RivalSkirmishes(db, id)) do
        if entry.origin == "battleground" then
            local battle = db.skirmishes[entry.skirmishID]
            if not (battle.manual or battle.demoFaction) then
                historical = true
                local player = BattlePlayer(battle, id)
                if player then
                    for _, event in ipairs(battle.events) do
                        if event.kind == "kill" and not event.petFinisher then
                            if event.source == "party-kill" and event.actorID == player and event.targetID == id then
                                confirmedKills = confirmedKills + 1
                            elseif event.source == "death-recap" and event.actorID == id and event.targetID == player then
                                local stamp = event.recapTimestamp
                                if type(stamp) ~= "number" or not seenRecaps[stamp] then
                                    confirmedDeaths = confirmedDeaths + 1
                                    if type(stamp) == "number" then seenRecaps[stamp] = true end
                                end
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
    local matches, zeroKills, zeroDeaths = Ledger.RivalBattlegroundMatches(db, id)
    if #matches > 0 then result.matches = #matches end
    if confirmedKills > 0 or (not historical and #matches > 0 and zeroKills) then result.kills = confirmedKills end
    if confirmedDeaths > 0 or (not historical and #matches > 0 and zeroDeaths) then result.deaths = confirmedDeaths end
    return result, matches
end
