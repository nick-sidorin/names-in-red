local _, addon = ...
local Read, Value = addon.SafeRead, addon.Readable
local matchFields = { "killingBlows", "deaths", "honorableKills", "damageDone", "healingDone", "honorGained" }
local numericFields = { "faction", "gender", "raceID", "rating", "ratingChange", "prematchMMR", "postmatchMMR",
    "mmrChange", "honorLevel", "roleAssigned" }
local textFields = { "name", "guid", "raceName", "raceFile", "className", "classToken", "talentSpec" }
local pvp, current

local function Table(value)
    value = Value(value)
    if type(value) == "table" and (not canaccesstable or canaccesstable(value)) then return value end
end

local function Text(value)
    value = Value(value)
    if type(value) == "string" and value ~= "" then return value end
end

local function Number(value)
    value = Value(value)
    if type(value) == "number" and value > -math.huge and value < math.huge then return value end
end

local function Copy(target, source, fields, reader)
    for _, key in ipairs(fields) do
        local value = reader(source[key])
        if value ~= nil then target[key] = value end
    end
end

local function Faction(value)
    value = Number(value)
    if value == 0 or value == 1 then return value end
end

local function CopyObjectives(match, entries, row)
    for _, entry in ipairs(Table(entries) or {}) do
        entry = Table(entry)
        local id = entry and Number(entry.pvpStatID)
        if id then
            local column = match.objectives[id] or { id = id }
            match.objectives[id] = column
            Copy(column, entry, { "orderIndex", "columnHeaderID" }, Number)
            Copy(column, entry, { "name", "tooltip", "tooltipTitle", "iconName" }, Text)
            if row then
                local value = Number(entry.pvpStatValue)
                if value ~= nil then row.objectives[id] = value end
            end
        end
    end
end

-- Full name and team can link a row whose GUID is unavailable. Refuse ambiguous
-- or conflicting matches and never correlate anonymous rows by scoreboard index.
local function AddPlayer(match, input, localGUID, localName, localTeam, captureLocale)
    input = Table(input)
    if not input then return end
    local guid, name, team = Text(input.guid), Text(input.name), Faction(input.faction)
    if not (guid or name) then return end
    local row, candidates, count = nil, nil, 0
    for _, previous in ipairs(match.players) do
        if guid and previous.guid == guid then row = previous; break end
        if name and previous.name == name and team ~= nil and previous.faction == team then
            count = count + 1
            if not (guid and previous.guid) then candidates = previous end
        end
    end
    if not row and not guid and count > 1 then return end
    row = row or (count == 1 and candidates) or nil
    if not row then
        row = { objectives = {} }
        match.players[#match.players + 1] = row
    end
    Copy(row, input, textFields, Text)
    if not row.raceFile and captureLocale and addon.BattlegroundRaceToken then
        row.raceFile = addon.BattlegroundRaceToken(input.raceName, captureLocale)
    end
    Copy(row, input, numericFields, Number)
    Copy(row, input, matchFields, Number)
    row.faction = team or row.faction
    CopyObjectives(match, input.stats, row)
    if (guid and guid == localGUID) or (not guid and localName and name == localName
        and localTeam ~= nil and team == localTeam) then
        row.isSelf = true
        match.localTeam = team or match.localTeam
    end
    return row
end

local function NewMatch(id, map, name, finishedAt)
    return { id = id, map = map, name = name, finishedAt = finishedAt, players = {}, objectives = {} }
end

local function StoreMatch(db, map, name, time)
    db.battlegroundArchive = db.battlegroundArchive or {}
    local id = tostring(map) .. ":" .. tostring(time)
    local match = db.battlegroundArchive[id] or NewMatch(id, map, name, time)
    match.name = name or match.name
    db.battlegroundArchive[id] = match
    return match
end

local function SetResult(match, winner, duration, localTeam)
    match.winner = Number(winner) or match.winner
    local seconds = Number(duration)
    if seconds and seconds > 0 then match.duration = seconds end
    match.localTeam = Faction(localTeam) or match.localTeam
end

function addon.BattlegroundMatchOutcome(match, localTeam)
    localTeam = localTeam or match.localTeam
    if match.winner == 255 or match.winner == 2 then return "draw" end
    if Faction(match.winner) ~= nil and localTeam ~= nil then
        return match.winner == localTeam and "win" or "loss"
    end
    return "unknown"
end

local function Snapshot(match)
    local localGUID = Text(Read(UnitGUID, "player"))
    local locale = Read(GetLocale)
    local playerName, realm = Read(UnitFullName, "player")
    if Text(playerName) and Text(realm) then playerName = playerName .. "-" .. realm end
    match.localTeam = Faction(Read(GetBattlefieldArenaFaction)) or match.localTeam
    local count = Number(Read(GetNumBattlefieldScores))
    local first = Table(Read(pvp.GetTeamInfo, 0))
    local second = Table(Read(pvp.GetTeamInfo, 1))
    local sizes = first and second and { Number(first.size), Number(second.size) }
    if sizes and sizes[1] and sizes[2] and sizes[1] + sizes[2] > 0 then
        match.expectedCount = math.max(match.expectedCount or 0, sizes[1] + sizes[2])
    end
    if count and count > 0 and count == math.floor(count) then
        match.hasScoreboard = true
        match.expectedCount = math.max(match.expectedCount or 0, count)
        for index = 1, count do
            AddPlayer(match, Read(pvp.GetScoreInfo, index), localGUID, Text(playerName), match.localTeam, locale)
        end
    end
    if localGUID then AddPlayer(match, Read(pvp.GetScoreInfoByPlayerGuid, localGUID), localGUID, nil, nil, locale) end
    CopyObjectives(match, Read(pvp.GetMatchPVPStatColumns))
end

local function Update(match)
    Snapshot(match)
    addon.UpdateBattlegroundSummary(addon.db, match.id, match)
    if addon.RefreshBattlegroundSummary then addon.RefreshBattlegroundSummary() end
    if addon.RefreshBattlegroundArchive then addon.RefreshBattlegroundArchive() end
    if addon.RefreshRivalModeSummary then addon.RefreshRivalModeSummary() end
end

local function CloseCurrent()
    if current and addon.db and addon.db.battlegroundArchive
        and addon.db.battlegroundArchive[current.id] == current and addon.BattlegroundMapID() == current.map then
        Update(current)
    end
    current = nil
end

local function Complete(winner, duration, reload)
    local db, map = addon.db, addon.BattlegroundMapID()
    local time = Number(Read(GetServerTime))
    if not (db and map and time) then return end
    local zone = Text(Read(GetInstanceInfo)) or Text(Read(GetRealZoneText))
    local existing = reload and db.battlegroundArchive and db.battlegroundArchive[db.battlegroundLastComplete]
    if reload then
        if not existing or existing.map ~= map then return end
        current = existing
    end
    if not current or current.map ~= map or not db.battlegroundArchive
        or db.battlegroundArchive[current.id] ~= current then
        current = StoreMatch(db, map, zone, time)
    end
    db.battlegroundLastComplete = current.id
    SetResult(current, Number(winner) or Read(pvp.GetActiveMatchWinner),
        Number(duration) or Read(pvp.GetActiveMatchDuration), Read(GetBattlefieldArenaFaction))
    Update(current)
    local saved = current
    if C_Timer and C_Timer.After then
        for _, delay in ipairs({ 1, 4 }) do
            C_Timer.After(delay, function()
                if current == saved and db.battlegroundArchive and db.battlegroundArchive[saved.id] == saved
                    and addon.BattlegroundMapID() == map then Update(saved) end
            end)
        end
    end
end

local function ImportRow(db, row)
    if row.kind ~= "PVP_MATCH_COMPLETE" or row.instanceType ~= "pvp"
        or not (Number(row.instanceMapID) and Number(row.time)) then return end
    local match = StoreMatch(db, row.instanceMapID, Text(row.zone), row.time)
    local player = row.player or {}
    local guid = Text(player.guid)
    local name = Text(player.name)
    if name and Text(player.surname) and not name:find("-", 1, true) then name = name .. "-" .. player.surname end
    local team = Faction(row.localTeam) or (player.faction == "Alliance" and 1 or player.faction == "Horde" and 0 or nil)
    SetResult(match, row.winner, row.matchDuration, team)
    if (type(row.score) == "table" or type(row.finalScore) == "table") and (guid or name) then
        local localRow = { name = name, guid = guid, faction = team, raceFile = player.race, gender = player.sex,
            classToken = player.class }
        Copy(localRow, row.score or {}, matchFields, Number)
        Copy(localRow, row.finalScore or {}, matchFields, Number)
        local result = AddPlayer(match, localRow, guid, name, team)
        if result then result.isSelf = true end
    end
    return match
end

local function ImportScoreboard(match, snapshot, player, count)
    CopyObjectives(match, snapshot.columns)
    local guid, name = Text(player.guid), Text(player.name)
    for _, score in ipairs(snapshot.roster or {}) do AddPlayer(match, score, guid, name, match.localTeam) end
    if Number(count) and count > 0 then
        match.hasScoreboard = true
        match.expectedCount = math.max(match.expectedCount or 0, count)
    end
end

local function ImportTrace(db, trace)
    if type(trace) ~= "table" or type(trace.rows) ~= "table" then return end
    local match, anchor
    for _, row in ipairs(trace.rows) do
        if row.instanceMapID == trace.map and row.kind == "PVP_MATCH_COMPLETE" then
            match = ImportRow(db, row)
            if match then anchor = row; break end
        end
    end
    if not match then
        for _, row in ipairs(trace.rows) do
            if row.kind == "BG_RESEARCH_SNAPSHOT" and row.phase == "complete" and row.instanceMapID == trace.map
                and Number(row.time) then
                match, anchor = StoreMatch(db, trace.map, Text(row.zone), row.time), row
                break
            end
        end
    end
    if not match then return end
    for _, row in ipairs(trace.rows) do
        if row.kind == "BG_RESEARCH_SNAPSHOT" and row.instanceMapID == trace.map
            and (row.phase == "complete" or row.phase == "complete+2" or row.phase == "complete+5"
                or row.phase == "before-leave" or row.phase == "logout" or row.phase == "reload")
            and Number(row.time) and row.time >= anchor.time then
            local ref = row.scoreSnapshotRef and trace.rows[row.scoreSnapshotRef]
            -- A completed snapshot may reference an identical earlier snapshot.
            local snapshot = row.scoreSnapshot or (ref and ref.scoreSnapshot)
            if snapshot then
                ImportScoreboard(match, snapshot, row.player or anchor.player or {}, snapshot.count)
            end
            SetResult(match, row.matchWinner, row.matchDuration)
        end
    end
end

function addon.ImportBattlegroundArchive(db, diagnostics, research)
    if db.battlegroundArchiveImport == 1 then return end
    local lastCompletion, lastMatch
    for _, row in ipairs(diagnostics and diagnostics.rows or {}) do
        if row.kind == "PVP_MATCH_COMPLETE" then
            lastCompletion, lastMatch = row, ImportRow(db, row)
        elseif lastMatch and row.kind == "BG_SCORE_ROSTER" and row.instanceMapID == lastMatch.map
            and row.session == lastCompletion.session and Number(row.time) and row.time >= lastMatch.finishedAt
            and row.time <= lastMatch.finishedAt + 6
            and (row.phase == "complete" or row.phase == "complete-delayed") then
            ImportScoreboard(lastMatch, row, row.player or lastCompletion.player or {}, row.scoreCount)
        end
    end
    if research then
        ImportTrace(db, research.last)
        ImportTrace(db, research.active)
    end
    -- Earlier previews may retain only the local totals, without identity or a roster.
    for _, old in pairs(db.battlegroundMatchTotals or {}) do
        if Number(old.instanceMapID) and Number(old.time) then
            local match = StoreMatch(db, old.instanceMapID, Text(old.zone), old.time)
            SetResult(match, old.winner, old.duration)
            local localRow
            for _, row in ipairs(match.players) do if row.isSelf then localRow = row; break end end
            if not localRow then
                localRow = { isSelf = true, objectives = {} }
                match.players[#match.players + 1] = localRow
            end
            for _, field in ipairs(matchFields) do
                if localRow[field] == nil then localRow[field] = Number(old[field]) end
            end
        end
    end
    db.battlegroundArchiveImport = 1
    addon.RebuildBattlegroundSummary(db)
    if addon.RefreshBattlegroundSummary then addon.RefreshBattlegroundSummary() end
end

function addon.SortedBattlegroundMatches(mixed, map)
    local matches = {}
    for _, match in pairs(mixed or {}) do
        if map == nil or match.map == map then matches[#matches + 1] = match end
    end
    table.sort(matches, function(a, b)
        if a.finishedAt ~= b.finishedAt then return a.finishedAt > b.finishedAt end
        return a.id < b.id
    end)
    return matches
end

function addon.SortedBattlegroundPlayers(match, key, ascending)
    local players = {}
    for index, row in ipairs(match.players) do players[index] = { index = index, row = row } end
    local function SortValue(row)
        if type(key) == "number" then return row.objectives[key] end
        if key == "name" then return row.name and row.name:lower() end
        return row[key]
    end
    table.sort(players, function(a, b)
        local left, right = SortValue(a.row), SortValue(b.row)
        if left ~= right then
            if left == nil then return false end
            if right == nil then return true end
            if ascending then return left < right end
            return left > right
        end
        local first, second = a.row.name or "", b.row.name or ""
        if first ~= second then return first < second end
        return a.index < b.index
    end)
    for index, item in ipairs(players) do players[index] = item.row end
    return players
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PVP_MATCH_ACTIVE", "PVP_MATCH_COMPLETE" }) do
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, ...)
    pvp = C_PvP or {}
    if event == "PVP_MATCH_COMPLETE" then
        Complete(...)
    elseif event == "PVP_MATCH_ACTIVE" then
        current = nil
        if addon.db then addon.db.battlegroundLastComplete = nil end
    elseif event == "PLAYER_LEAVING_WORLD" then
        CloseCurrent()
    elseif addon.db then
        addon.ImportBattlegroundArchive(addon.db, NamesInRedDebugDB, NamesInRedBattlegroundDebugDB)
        local complete = Read(pvp.IsMatchComplete)
        if complete == true and addon.BattlegroundMapID() then
            Complete(nil, nil, true)
        else
            addon.db.battlegroundLastComplete = nil
        end
    end
end)
