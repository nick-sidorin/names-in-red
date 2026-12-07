local _, addon = ...
local L = addon.L
local version = 1
local rewardFields = { honorKills = "honorableKills", honorPoints = "honorGained" }

local function Count(value)
    if type(value) == "number" and value >= 0 and value < math.huge then return value end
end

function addon.BattlegroundLocalPlayer(match)
    local found
    for _, player in ipairs(match.players or {}) do
        if player.isSelf then
            if found then return end
            found = player
        end
    end
    return found
end

local function Contribution(match)
    if not (Count(match.map) and match.map > 0) then return end
    local player = addon.BattlegroundLocalPlayer(match)
    local team = match.localTeam or (player and player.faction)
    if team ~= 0 and team ~= 1 then team = nil end
    if player and player.faction ~= nil and team ~= player.faction then team = nil end
    local outcome = "unknown"
    if team ~= nil or match.winner == 2 or match.winner == 255 then
        outcome = addon.BattlegroundMatchOutcome(match, team)
    end
    local result = { map = match.map, name = match.name, time = Count(match.finishedAt) or 0, outcome = outcome }
    for metric, field in pairs(rewardFields) do result[metric] = player and Count(player[field]) end
    return result
end

local function Apply(cache, entry, step)
    local row = cache.maps[entry.map]
    if not row then
        row = { map = entry.map, battles = 0, wins = 0, losses = 0, outcomes = 0,
            honorKills = 0, honorPoints = 0, honorKillsKnown = 0, honorPointsKnown = 0 }
        cache.maps[entry.map] = row
    end
    row.battles = row.battles + step
    if entry.outcome ~= "unknown" then
        row.outcomes = row.outcomes + step
        if entry.outcome == "win" then row.wins = row.wins + step end
        if entry.outcome == "loss" then row.losses = row.losses + step end
    end
    for metric in pairs(rewardFields) do
        local known = metric .. "Known"
        if entry[metric] ~= nil then
            row[metric] = row[metric] + step * entry[metric]
            row[known] = row[known] + step
        end
    end
end

local function PreferName(row, entry, key)
    if type(entry.name) == "string" and entry.name ~= ""
        and (not row.nameTime or entry.time > row.nameTime or (entry.time == row.nameTime and key < row.nameKey)) then
        row.name, row.nameTime, row.nameKey = entry.name, entry.time, key
    end
end

local function Update(cache, key, match)
    key = tostring(key)
    local old = cache.matches[key]
    local entry = match and Contribution(match)
    if old then Apply(cache, old, -1) end
    cache.matches[key] = entry
    if entry then Apply(cache, entry, 1) end
    if old then
        local row = cache.maps[old.map]
        if row.battles == 0 then cache.maps[old.map] = nil
        elseif row.nameKey == key then
            if entry and entry.map == old.map and entry.name == old.name and entry.time == old.time then return end
            row.name, row.nameTime, row.nameKey = nil, nil, nil
            for source, contribution in pairs(cache.matches) do
                if contribution.map == old.map then PreferName(row, contribution, source) end
            end
        end
    end
    if entry then PreferName(cache.maps[entry.map], entry, key) end
end

function addon.RebuildBattlegroundSummary(db)
    local cache = { version = version, maps = {}, matches = {} }
    for key, match in pairs(db.battlegroundArchive or {}) do Update(cache, key, match) end
    db.battlegroundSummary = cache
    return cache
end

function addon.BattlegroundSummary(db)
    local cache = db.battlegroundSummary
    if not cache or cache.version ~= version then return addon.RebuildBattlegroundSummary(db) end
    return cache
end

function addon.UpdateBattlegroundSummary(db, key, match)
    local cache = db.battlegroundSummary
    if cache and cache.version == version then Update(cache, key, match)
    else addon.RebuildBattlegroundSummary(db) end
end

-- Map IDs are instance-map IDs. The textures are the native PvPFrame backgrounds.
local mapArt = {
    [30] = "AlteracValley", [489] = "WarsongGulch", [529] = "ArathiBasin",
    [566] = "EyeOfTheStorm", [607] = "StrandOfTheAncients", [628] = "IsleOfConquest",
    [726] = "TwinPeaks", [761] = "Gilneas",
}

function addon.BattlegroundSummaryName(row)
    return row and row.name or L.battlegroundJournal
end

function addon.SortedBattlegroundSummaries(db)
    local rows = {}
    for _, row in pairs(addon.BattlegroundSummary(db).maps) do rows[#rows + 1] = row end
    table.sort(rows, function(a, b)
        if a.battles ~= b.battles then return a.battles > b.battles end
        local left, right = addon.BattlegroundSummaryName(a), addon.BattlegroundSummaryName(b)
        local comparison = strcmputf8i and strcmputf8i(left, right)
        if comparison and comparison ~= 0 then return comparison < 0 end
        if not comparison and left:lower() ~= right:lower() then return left:lower() < right:lower() end
        return a.map < b.map
    end)
    return rows
end

addon.battlegroundSummaryCardHeight = 186

function addon.CreateBattlegroundSummaryCard(parent, width, openHistory)
    local card = addon.CreateJournalCard(parent, width, addon.battlegroundSummaryCardHeight)
    local image = card:CreateTexture(nil, "BACKGROUND")
    image:SetPoint("TOPLEFT", 3, -3)
    image:SetPoint("TOPRIGHT", -3, -3)
    image:SetHeight(99)
    image:SetVertexColor(0.82, 0.79, 0.73)
    local shade = card:CreateTexture(nil, "ARTWORK")
    shade:SetPoint("BOTTOMLEFT", image, "BOTTOMLEFT")
    shade:SetPoint("BOTTOMRIGHT", image, "BOTTOMRIGHT")
    shade:SetHeight(37)
    shade:SetColorTexture(0.04, 0.035, 0.027, 0.88)
    local title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("CENTER", shade)
    title:SetWidth(width - 26)
    title:SetJustifyH("CENTER")
    title:SetWordWrap(true)
    title:SetMaxLines(2)
    addon.CreateJournalDivider(card, -103)
    card:EnableMouse(true)
    card:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" and self.entry then openHistory(self.entry.map) end
    end)

    local values = {}
    local defs = {
        { "battles", L.rivalBattlesTab }, { "wins", L.wins, "outcomes" }, { "losses", L.losses, "outcomes" },
        { "honorKills", L.honorableKills, "honorKillsKnown" }, { "honorPoints", L.honor, "honorPointsKnown" },
    }
    for index, def in ipairs(defs) do
        local upper = index <= 3
        local columns = upper and 3 or 2
        local cell = CreateFrame("Frame", nil, card)
        cell:SetSize((width - 18) / columns, 38)
        cell:SetPoint("TOPLEFT", 9 + (upper and index - 1 or index - 4) * cell:GetWidth(), upper and -106 or -144)
        cell:SetMouseMotionEnabled(true)
        local label = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("TOP")
        label:SetWidth(cell:GetWidth() - 6)
        label:SetJustifyH("CENTER")
        label:SetWordWrap(true)
        label:SetMaxLines(2)
        label:SetText(def[2])
        local value = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        value:SetPoint("BOTTOM", 0, 0)
        values[index] = value
        cell:SetScript("OnEnter", function(self)
            local tip = GetAppropriateTooltip and GetAppropriateTooltip() or GameTooltip
            local row = card.entry
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(def[2])
            tip:AddLine(L.battlegroundSummaryCoverage:format(def[3] and row[def[3]] or row.battles, row.battles),
                1, 1, 1, true)
            tip:Show()
        end)
        cell:SetScript("OnLeave", addon.HideOwnedTooltip)
        cell:SetScript("OnHide", addon.HideOwnedTooltip)
    end
    function card:SetSummary(entry)
        self.entry = entry
        self:SetShown(entry ~= nil)
        if not entry then return end
        title:SetText(addon.BattlegroundSummaryName(entry))
        local art = mapArt[entry.map]
        if not art or image:SetTexture("Interface\\PVPFrame\\PvpBg-" .. art) == false then
            image:SetTexture(addon.battlefieldArtPath)
        end
        image:SetTexCoord(0.02, 0.98, 0.19, 0.75)
        local format = BreakUpLargeNumbers or tostring
        for index, def in ipairs(defs) do
            local available = not def[3] or entry[def[3]] > 0
            values[index]:SetText(available and format(entry[def[1]]) or "-")
        end
    end
    return card
end
