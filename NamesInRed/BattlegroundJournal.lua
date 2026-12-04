local _, addon = ...
local L = addon.L
local page, showingDemo
local dirty = true
local namesWidth, headerHeight, rowHeight = 178, 36, 24
local factionColors = { [0] = { 1, 0.60, 0.55 }, [1] = { 0.62, 0.82, 1 } }
local neutral = { 0.85, 0.81, 0.73 }
local raceFiles

local function RaceFile(row)
    if row.raceFile then return row.raceFile:lower() end
    if not row.raceName then return end
    if not raceFiles then
        local getRace = C_CreatureInfo and C_CreatureInfo.GetRaceInfo
        if not getRace then return end
        raceFiles = {}
        -- The playable Camelot races use these IDs. Read the client's
        -- localized race name alongside its atlas token.
        for _, id in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8, 10, 11 }) do
            local race = addon.SafeRead(getRace, id)
            if type(race) == "table" and (not canaccesstable or canaccesstable(race)) then
                local name, file = addon.Readable(race.raceName), addon.Readable(race.clientFileString)
                if type(name) == "string" and type(file) == "string" then raceFiles[name] = file:lower() end
            end
        end
    end
    return raceFiles[row.raceName]
end

local function MatchName(match)
    return match.name or L.battlegroundJournal
end

local function MatchDate(match)
    return date("%d/%m/%Y %H:%M", match.finishedAt)
end

local function MatchDuration(match)
    local seconds = match.duration and math.floor(match.duration)
    if not seconds then return "—" end
    local hours = math.floor(seconds / 3600)
    if hours > 0 then return ("%d:%02d:%02d"):format(hours, math.floor(seconds / 60) % 60, seconds % 60) end
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function Tooltip(target, title, detail)
    GameTooltip:SetOwner(target, "ANCHOR_CURSOR")
    GameTooltip:SetText(title, nil, nil, nil, nil, true)
    if detail then GameTooltip:AddLine(detail, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function DescribeMatch(match)
    local outcome = addon.BattlegroundMatchOutcome(match)
    return L[outcome == "win" and "winTooltip" or outcome == "loss" and "lossTooltip"
        or outcome == "draw" and "drawOutcome" or "shortUnknownOutcome"]
end

local function ScrollList(parent, y, bottom, extent, template, bind)
    local scroll = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
    scroll:SetPoint("TOPLEFT", 10, -y)
    scroll:SetPoint("BOTTOMRIGHT", -22, bottom)
    local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 3, 0)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 3, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(extent)
    view:SetElementInitializer(template, bind)
    ScrollUtil.InitScrollBoxListWithScrollBar(scroll, bar, view)
    return scroll
end

local function ColumnDefinitions(match)
    local columns = {
        { key = "name", label = NAME or L.battlegroundName, width = namesWidth },
        { key = "killingBlows", label = SCORE_KILLING_BLOWS or L.finishingBlows, tooltip = KILLING_BLOW_TOOLTIP_TITLE, width = 50 },
        { key = "deaths", label = DEATHS or L.battlegroundDeaths, width = 44 },
        { key = "honorableKills", label = HONORABLE_KILLS or L.honorableKills, width = 54 },
        { key = "damageDone", label = SCORE_DAMAGE_DONE or DAMAGE or L.battlegroundDamage, width = 53 },
        { key = "healingDone", label = SCORE_HEALING_DONE or SHOW_COMBAT_HEALING or L.battlegroundHealing, width = 54 },
        { key = "honorGained", label = HONOR or L.overviewHonor, width = 48 },
    }
    local objectives = {}
    for _, column in pairs(match.objectives) do objectives[#objectives + 1] = column end
    table.sort(objectives, function(a, b)
        local left, right = a.orderIndex or math.huge, b.orderIndex or math.huge
        if left ~= right then return left < right end
        return a.id < b.id
    end)
    for _, column in ipairs(objectives) do
        columns[#columns + 1] = { key = column.id, label = column.name or tostring(column.id),
            tooltip = column.tooltip, width = 66 }
    end
    return columns
end

local function DemoMatches()
    local matches = {}
    for index, count in ipairs({ 20, 80, 14 }) do
        local match = { id = "demo" .. index, finishedAt = GetServerTime() - index * 7200,
            duration = 1060 * index, winner = index == 2 and 0 or 1, localTeam = 1, players = {}, objectives = {} }
        match.name = ({ L.battlegroundDemoWarsong, L.battlegroundDemoAlterac, L.battlegroundDemoArathi })[index]
        match.expectedCount, match.hasScoreboard = index == 3 and 30 or count, true
        if index == 1 then
            match.objectives[1] = { id = 1, name = L.battlegroundDemoCaptures, orderIndex = 1 }
            match.objectives[2] = { id = 2, name = L.battlegroundDemoReturns, orderIndex = 2 }
        elseif index == 2 then
            for objective = 1, 6 do
                match.objectives[objective] = { id = objective, name = L.battlegroundDemoObjective:format(objective) }
            end
        end
        for position = 1, count do
            local team = position > count / 2 and 0 or 1
            local row = { name = ("Demo%02d-Preview"):format(position), faction = team, isSelf = position == 1,
                gender = position % 2 + 2, raceFile = team == 1 and "nightelf" or "orc",
                classToken = ({ "WARRIOR", "SHAMAN", "MAGE", "PRIEST", "HUNTER" })[position % 5 + 1],
                killingBlows = position % 23, deaths = position % 7, honorableKills = position % 47,
                damageDone = position * 1559, healingDone = (position % 5) * 3176, objectives = {} }
            if position % 3 == 0 then row.honorGained = position * 2 end
            for id in pairs(match.objectives) do row.objectives[id] = position % (id + 1) end
            match.players[position] = row
        end
        matches[index] = match
    end
    return matches
end

function addon.RefreshBattlegroundArchive()
    dirty = true
    if page and page:IsVisible() then page:Refresh() end
end

function addon.SetBattlegroundDemo(enabled)
    showingDemo = enabled
    if enabled and addon.OpenBattlegroundJournal then addon.OpenBattlegroundJournal() end
    addon.RefreshBattlegroundArchive()
end

function addon.CreateBattlegroundJournal(parent, left, right)
    page, dirty = parent, true
    local selected, match, columns, demoMatches
    local sortKey, ascending, horOffset = "killingBlows", false, 0
    local rowFrames, headers = {}, {}
    local width = right:GetWidth() - 32

    local title = left:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -14)
    title:SetPoint("RIGHT", -10, 0)
    title:SetJustifyH("LEFT")
    title:SetText(L.battlegroundJournal)

    local name = right:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    name:SetPoint("TOPLEFT", 12, -14)
    name:SetPoint("RIGHT", -12, 0)
    name:SetJustifyH("LEFT")
    local details = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    details:SetPoint("TOPLEFT", 12, -40)
    details:SetPoint("RIGHT", -12, 0)
    details:SetJustifyH("LEFT")
    local empty = right:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("CENTER")

    local header = CreateFrame("Frame", nil, right)
    header:SetPoint("TOPLEFT", 10, -64)
    header:SetSize(width, headerHeight)
    header:SetClipsChildren(true)
    local slider = CreateFrame("Slider", nil, right)
    slider:SetOrientation("HORIZONTAL")
    slider:SetPoint("BOTTOMLEFT", 10, 8)
    slider:SetPoint("BOTTOMRIGHT", -22, 8)
    slider:SetHeight(13)
    slider:SetValueStep(1)
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local rail = slider:CreateTexture(nil, "BACKGROUND")
    rail:SetPoint("LEFT")
    rail:SetPoint("RIGHT")
    rail:SetHeight(2)
    rail:SetColorTexture(0.45, 0.32, 0.15, 0.8)

    local function Position(item)
        item.content:SetPoint("TOPLEFT", -horOffset, 0)
    end
    local headerContent = CreateFrame("Frame", nil, header)
    header.content = headerContent
    headerContent:SetHeight(headerHeight)
    Position(header)
    slider:SetScript("OnValueChanged", function(_, value)
        horOffset = value
        Position(header)
        for _, row in ipairs(rowFrames) do Position(row) end
    end)

    local function BindPlayer(row, player)
        if not row.content then
            row:SetClipsChildren(true)
            row.content = CreateFrame("Frame", nil, row)
            row.content:SetHeight(rowHeight)
            row.background = row:CreateTexture(nil, "BACKGROUND")
            row.background:SetAllPoints()
            row.race = row.content:CreateTexture(nil, "ARTWORK")
            row.race:SetSize(16, 16)
            row.race:SetPoint("LEFT", 3, 0)
            row.class = row.content:CreateTexture(nil, "ARTWORK")
            row.class:SetSize(16, 16)
            row.class:SetPoint("LEFT", 21, 0)
            row.playerName = row.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.playerName:SetPoint("LEFT", 40, 0)
            row.playerName:SetWidth(namesWidth - 44)
            row.playerName:SetJustifyH("LEFT")
            row.playerName:SetWordWrap(false)
            row.values = {}
            row:EnableMouse(true)
            row:SetScript("OnEnter", function(self)
                if self.player then
                    Tooltip(self, self.player.name or L.unknownPlayer, self.player.isSelf and L.battlegroundSelf or nil)
                end
            end)
            row:SetScript("OnLeave", addon.HideOwnedTooltip)
            row:SetScript("OnHide", addon.HideOwnedTooltip)
            rowFrames[#rowFrames + 1] = row
        end
        addon.HideOwnedTooltip(row)
        row.player = player
        Position(row)
        row.content:SetWidth(headerContent:GetWidth())
        local color = factionColors[player.faction] or neutral
        row.background:SetColorTexture(color[1] * 0.38, color[2] * 0.38, color[3] * 0.38, player.isSelf and 0.71 or 0.34)
        row.race:SetShown(addon.SetRaceIcon(row.race, RaceFile(player), player.gender) == true)
        row.class:SetShown(addon.SetClassIcon(row.class, player.classToken) == true)
        row.playerName:SetTextColor(unpack(color))
        row.playerName:SetText(player.name or (player.isSelf and L.battlegroundSelf or L.unknownPlayer))
        local x = namesWidth
        for index = 2, #columns do
            local column = columns[index]
            local cell = row.values[index]
            if not cell then
                cell = row.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.values[index] = cell
            end
            cell:SetPoint("LEFT", x, 0)
            cell:SetWidth(column.width)
            cell:Show()
            local value
            if type(column.key) == "number" then value = player.objectives[column.key] else value = player[column.key] end
            cell:SetText(value ~= nil and (BreakUpLargeNumbers and BreakUpLargeNumbers(value) or tostring(value)) or "—")
            x = x + column.width
        end
        for index, cell in pairs(row.values) do
            if not columns[index] then cell:Hide() end
        end
    end

    local players = ScrollList(right, 100, 25, rowHeight, "Frame", BindPlayer)
    local function RefreshPlayers(retain)
        for _, item in ipairs(headers) do
            if item.column then
                local selectedColumn = item.column.key == sortKey
                item.arrow:SetText(selectedColumn and (ascending and "▲" or "▼") or "")
            end
        end
        players:SetDataProvider(CreateDataProvider(match and addon.SortedBattlegroundPlayers(match, sortKey, ascending) or {}),
            retain and ScrollBoxConstants.RetainScrollPosition)
    end

    local function ShowMatch(newMatch)
        local same = match and newMatch and match.id == newMatch.id
        match = newMatch
        if not same then sortKey, ascending = "killingBlows", false end
        name:SetText(match and MatchName(match) or "")
        local summary = match and (MatchDate(match) .. "  ·  " .. MatchDuration(match) .. "  ·  " .. DescribeMatch(match)) or ""
        if match and match.expectedCount and #match.players < match.expectedCount then
            summary = summary .. "  ·  " .. L.battlegroundPartial:format(#match.players, match.expectedCount)
        elseif match and not match.hasScoreboard then
            summary = summary .. "  ·  " .. L.partialRoster
        end
        details:SetText(summary)
        empty:SetText(not match and L.noBattlegroundMatches or #match.players == 0 and L.noBattlegroundRoster or "")
        columns = match and ColumnDefinitions(match) or {}
        local x, hasSortKey = 0, false
        for index, column in ipairs(columns) do
            local button = headers[index]
            if not button then
                button = CreateFrame("Button", nil, headerContent)
                button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                button.label = button:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
                button.label:SetPoint("TOPLEFT", 2, -2)
                button.label:SetPoint("BOTTOMRIGHT", -2, 8)
                button.label:SetMaxLines(2)
                button.arrow = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                button.arrow:SetPoint("BOTTOM", 0, 0)
                button:SetScript("OnEnter", function(self) Tooltip(self, self.column.label, self.column.tooltip) end)
                button:SetScript("OnLeave", addon.HideOwnedTooltip)
                button:SetScript("OnHide", addon.HideOwnedTooltip)
                button:SetScript("OnClick", function(self)
                    local key = self.column.key
                    if sortKey == key then ascending = not ascending else sortKey, ascending = key, key == "name" end
                    RefreshPlayers(false)
                end)
                headers[index] = button
            end
            button.column = column
            button.label:SetText(column.label)
            button:SetPoint("TOPLEFT", x, 0)
            button:SetSize(column.width, headerHeight)
            button:Show()
            x = x + column.width
            hasSortKey = hasSortKey or column.key == sortKey
        end
        for index = #columns + 1, #headers do
            headers[index]:Hide()
            headers[index].column = nil
        end
        if not hasSortKey then sortKey, ascending = "killingBlows", false end
        headerContent:SetWidth(math.max(width, x))
        local overflow = math.max(0, x - width)
        slider:SetMinMaxValues(0, overflow)
        slider:SetValue(same and math.min(horOffset, overflow) or 0)
        slider:SetShown(overflow > 0)
        RefreshPlayers(same)
    end

    local list
    list = ScrollList(left, 34, 8, 43, "Button", function(row, entry)
        if not row.name then
            row.glow = row:CreateTexture(nil, "BACKGROUND")
            row.glow:SetAllPoints()
            row.glow:SetColorTexture(0.48, 0.31, 0.09, 0.39)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.name:SetPoint("TOPLEFT", 4, -4)
            row.name:SetPoint("RIGHT", -4, 0)
            row.name:SetJustifyH("LEFT")
            row.name:SetMaxLines(1)
            row.date = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            row.date:SetPoint("BOTTOMLEFT", 4, 5)
            row:SetScript("OnClick", function(self)
                selected = self.match.id
                ShowMatch(self.match)
                list:ForEachFrame(function(item) item.glow:SetShown(item.match.id == selected) end)
            end)
            row:SetScript("OnEnter", function(self) Tooltip(self, MatchName(self.match), DescribeMatch(self.match)) end)
            row:SetScript("OnLeave", addon.HideOwnedTooltip)
            row:SetScript("OnHide", addon.HideOwnedTooltip)
        end
        addon.HideOwnedTooltip(row)
        row.match = entry
        row.name:SetText(MatchName(entry))
        row.date:SetText(MatchDate(entry))
        row.glow:SetShown(entry.id == selected)
    end)

    local wasDemo, previousArchive
    function parent:Refresh()
        local archive = addon.db.battlegroundArchive
        if not dirty and showingDemo == wasDemo and archive == previousArchive then return end
        dirty, previousArchive = false, archive
        if showingDemo and not demoMatches then demoMatches = DemoMatches() end
        local rows = showingDemo and demoMatches or addon.SortedBattlegroundMatches(archive)
        local found
        for _, entry in ipairs(rows) do if entry.id == selected then found = entry; break end end
        local chosen = found or rows[1]
        selected = chosen and chosen.id
        title:SetText(showingDemo and L.battlegroundDemo or L.battlegroundJournal)
        header:SetShown(chosen ~= nil)
        players:SetShown(chosen ~= nil)
        ShowMatch(chosen)
        list:SetDataProvider(CreateDataProvider(rows), wasDemo == showingDemo and ScrollBoxConstants.RetainScrollPosition)
        wasDemo = showingDemo
    end
end
