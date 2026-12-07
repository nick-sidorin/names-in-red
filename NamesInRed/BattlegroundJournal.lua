local _, addon = ...
local L = addon.L
local page, showingDemo, resultsWindow, shownMatch, shownRival, journalWindow
local dirty, filterMap = true, nil
local namesWidth, headerHeight, rowHeight = 202, 48, 24
local missing = "-"
local metricHeight, cardHeaderBottom, objectivesPerRow, resultWidth = 25, 34, 6, 148
local warsongMap, flagCapture, flagReturn = 489, 42, 44
local neutralFlag = "Interface\\Icons\\INV_BannerPVP_03"
local enemyFlags = { [0] = "Interface\\Icons\\INV_BannerPVP_02", [1] = "Interface\\Icons\\INV_BannerPVP_01" }
local factionColors = { [0] = { 1, 0.60, 0.55 }, [1] = { 0.62, 0.82, 1 } }
local neutral = { 0.85, 0.81, 0.73 }
local function MatchName(match)
    return match.name or L.battlegroundJournal
end

local function MatchDuration(match)
    local seconds = match.duration and math.floor(match.duration)
    if not seconds then return missing end
    local hours = math.floor(seconds / 3600)
    if hours > 0 then return ("%d:%02d:%02d"):format(hours, math.floor(seconds / 60) % 60, seconds % 60) end
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function Tooltip(target, title, detail, description)
    local tooltip = GetAppropriateTooltip and GetAppropriateTooltip() or GameTooltip
    tooltip:SetOwner(target, "ANCHOR_TOP")
    tooltip:SetText(title, nil, nil, nil, nil, true)
    if detail then tooltip:AddLine(detail, 1, 1, 1, true) end
    if description and description ~= title then tooltip:AddLine(description, 1, 1, 1, true) end
    tooltip:Show()
end

local function MatchOutcome(match, team)
    local outcome = addon.BattlegroundMatchOutcome(match, team)
    return L[outcome == "win" and "winTooltip" or outcome == "loss" and "lossTooltip"
        or outcome == "draw" and "drawOutcome" or "shortUnknownOutcome"]
end

local function FormatValue(value, compact)
    if value == nil then return missing end
    if compact and value >= 1000 then return L.battlegroundThousands:format(math.floor(value / 1000 + 0.5)) end
    return BreakUpLargeNumbers and BreakUpLargeNumbers(value) or tostring(value)
end

local function ScrollList(parent, y, bottom, extent, template, bind)
    local scroll = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
    scroll:SetPoint("TOPLEFT", 16, -y)
    scroll:SetPoint("BOTTOMRIGHT", -26, bottom)
    local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 3, 0)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 3, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(extent)
    view:SetElementInitializer(template, bind)
    ScrollUtil.InitScrollBoxListWithScrollBar(scroll, bar, view)
    return scroll
end

local function CommonStats()
    return {
        { key = "killingBlows", label = SCORE_KILLING_BLOWS or L.finishingBlows, title = L.battlegroundKillingBlows,
            tooltip = KILLING_BLOW_TOOLTIP,
            icon = addon.swordsIconPath },
        { key = "deaths", label = DEATHS or L.battlegroundDeaths, title = L.battlegroundDeaths, tooltip = DEATHS_TOOLTIP,
            icon = addon.smallSkullIconPath },
        { key = "honorableKills", label = HONORABLE_KILLS or L.honorableKills, title = L.honorableKills, tooltip = HONORABLE_KILLS_TOOLTIP,
            icon = addon.honorableKillIconPath },
        { key = "honorGained", label = SCORE_HONOR_GAINED or L.overviewHonor, title = L.overviewHonor,
            icon = addon.HonorIconTexture(addon.PlayerFaction()) },
        { key = "damageDone", label = SCORE_DAMAGE_DONE or DAMAGE or L.battlegroundDamage, title = L.battlegroundDamage,
            tooltip = DAMAGE_DONE_TOOLTIP, compact = true,
            icon = "Interface\\Icons\\Ability_Warrior_Cleave" },
        { key = "healingDone", label = SCORE_HEALING_DONE or L.battlegroundHealing, title = L.battlegroundHealing,
            tooltip = HEALING_DONE_TOOLTIP, compact = true,
            icon = "Interface\\Icons\\Spell_Holy_Heal" },
    }
end

local function ObjectiveStats(match)
    local objectives = {}
    for _, column in pairs(match.objectives) do objectives[#objectives + 1] = column end
    table.sort(objectives, function(a, b)
        local left, right = a.orderIndex or math.huge, b.orderIndex or math.huge
        if left ~= right then return left < right end
        return a.id < b.id
    end)
    return objectives
end

local function ObjectiveLabel(column)
    return column.name or column.tooltipTitle or L.battlegroundDemoObjective:format(column.id)
end

local function ColumnDefinitions(match)
    local columns = { { key = "name", label = NAME or L.battlegroundName, width = namesWidth } }
    for _, stat in ipairs(CommonStats()) do columns[#columns + 1] = stat end
    for _, column in ipairs(ObjectiveStats(match)) do
        columns[#columns + 1] = { key = column.id, label = ObjectiveLabel(column),
            title = column.tooltipTitle, tooltip = column.tooltip, objective = true }
    end
    return columns
end

local function StatValue(player, key)
    if not player then return end
    if type(key) == "number" then return player.objectives and player.objectives[key] end
    return player[key]
end

local function CreateMetric(card, width, centered)
    local metric = CreateFrame("Frame", nil, card)
    metric:SetSize(width, metricHeight)
    metric:SetMouseMotionEnabled(true)
    local icon = metric:CreateTexture(nil, "ARTWORK")
    local value = metric:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local iconGap, cellInset = 4, 4
    if centered then
        value:SetPoint("LEFT", icon, "RIGHT", iconGap, 0)
    else
        value:SetPoint("LEFT", 20, 0)
        value:SetWidth(width - 24)
    end
    value:SetJustifyH("LEFT")
    value:SetWordWrap(false)
    metric:SetScript("OnEnter", function(self)
        local stat = self.stat
        local detail = self.value == nil and not stat.recorded and L.overviewUnavailable
            or stat.compact and self.value and self.value >= 1000 and FormatValue(self.value) or nil
        Tooltip(self, stat.title or stat.label, detail, stat.tooltip)
    end)
    metric:SetScript("OnLeave", addon.HideOwnedTooltip)
    metric:SetScript("OnHide", addon.HideOwnedTooltip)
    function metric:SetStat(stat, amount)
        addon.HideOwnedTooltip(self)
        self.stat, self.value = stat, amount
        local size = stat.icon == addon.swordsIconPath and 20 or stat.icon == addon.smallSkullIconPath and 19 or 16
        icon:SetSize(size, size)
        if not centered then icon:SetPoint("CENTER", self, "LEFT", 8, 0) end
        if not (stat.atlas and addon.ApplyAtlas(icon, stat.atlas, true)) then
            local texture = stat.icon or neutralFlag
            icon:SetTexture(texture)
            if size == 16 then addon.CropJournalSquareIcon(icon) else addon.SetStatIconCrop(icon, texture) end
        end
        local text = FormatValue(amount or (stat.recorded and 0 or nil), stat.compact)
        value:SetFontObject("GameFontHighlight")
        value:SetText(text)
        local available = centered and width - size - iconGap - 2 * cellInset or width - 24
        if value:GetUnboundedStringWidth() > available then value:SetFontObject("GameFontHighlightSmall") end
        if centered then
            local textWidth = math.min(value:GetUnboundedStringWidth(), available)
            value:SetWidth(math.ceil(textWidth))
            -- Center the combined visible width. The cell itself keeps its fixed footprint.
            icon:SetPoint("CENTER", self, "CENTER", -(iconGap + textWidth) / 2, 0)
        end
        self:Show()
    end
    return metric
end

local function ObjectiveIcon(match, player, column)
    if match.map == warsongMap then
        if column.id == flagReturn then return neutralFlag end
        if column.id == flagCapture then
            local team = match.localTeam or (player and player.faction)
            return enemyFlags[team] or neutralFlag
        end
    end
    return nil, column.iconName
end

local function MetricRows(match)
    local count = 0
    for _ in pairs(match.objectives) do count = count + 1 end
    return 1 + math.ceil(count / objectivesPerRow)
end

function addon.BattlegroundCardHeight(match)
    return cardHeaderBottom + math.max(108, MetricRows(match) * metricHeight + 36)
end

function addon.CreateBattlegroundCard(parent, width)
    local card = addon.CreateJournalCard(parent, width, 1)
    addon.CreateJournalSectorDivider(card, resultWidth)
    local name, timestamp = addon.CreateFullJournalHeader(card, width * 0.5 - 14, width * 0.4)
    local action = addon.CreateJournalCardAction(card)
    addon.AnchorFullJournalAction(card, action, timestamp)
    action:SetIcon("Interface\\FriendsFrame\\InformationIcon")
    action:SetTooltipInfo(L.battlegroundResults)
    action:SetOnClickHandler(function() addon.OpenBattlegroundResults(card.match) end)
    local setResult = addon.CreateJournalResultSector(card, resultWidth)
    local common, objectives = {}, {}
    local inset = resultWidth + 18
    local cellWidth = (width - inset - 14) / objectivesPerRow
    local stats = CommonStats()
    for index = 1, #stats do
        local metric = CreateMetric(card, cellWidth)
        common[index] = metric
    end
    function card:SetMatch(match)
        self.match = match
        if not match then
            self:Hide()
            return
        end
        local height = addon.BattlegroundCardHeight(match)
        self:SetHeight(height)
        local middle = -(cardHeaderBottom + height) / 2
        local firstRow = middle + (MetricRows(match) - 1) * metricHeight / 2
        name:SetText(MatchName(match))
        local day, time = addon.JournalDate({ time = match.finishedAt })
        timestamp:SetText(("%s  %s      %s"):format(day, time, MatchDuration(match)))
        addon.HideOwnedTooltip(action)
        setResult(addon.BattlegroundMatchOutcome(match), true, middle)
        local player = addon.BattlegroundLocalPlayer(match)
        for index, stat in ipairs(stats) do
            local metric = common[index]
            metric:SetPoint("LEFT", card, "TOPLEFT", inset + (index - 1) * cellWidth, firstRow)
            metric:SetStat(stat, StatValue(player, stat.key))
        end
        local columns = ObjectiveStats(match)
        for index, column in ipairs(columns) do
            local metric = objectives[index]
            if not metric then
                metric = CreateMetric(card, cellWidth)
                objectives[index] = metric
            end
            local x = inset + ((index - 1) % objectivesPerRow) * cellWidth
            local y = firstRow - (1 + math.floor((index - 1) / objectivesPerRow)) * metricHeight
            metric:SetPoint("LEFT", card, "TOPLEFT", x, y)
            local icon, atlas = ObjectiveIcon(match, player, column)
            metric:SetStat({ label = ObjectiveLabel(column), title = column.tooltipTitle, tooltip = column.tooltip,
                icon = icon, atlas = atlas }, StatValue(player, column.id))
        end
        for index = #columns + 1, #objectives do
            addon.HideOwnedTooltip(objectives[index])
            objectives[index]:Hide()
        end
        self:Show()
    end
    return card
end

local rivalRosterTop = 42
local rivalMetricsTop = rivalRosterTop + addon.participantPortraitSize + 36 + metricHeight / 2
local rivalFooterTop = rivalMetricsTop + 1.5 * metricHeight + 4
addon.rivalBattlegroundCardHeight = rivalFooterTop + metricHeight + 8

function addon.CreateRivalBattlegroundCard(parent, width, owner)
    local card = addon.CreateJournalCard(parent, width, addon.rivalBattlegroundCardHeight)
    local stampWidth = 160
    local name, stamp = addon.CreateFullJournalHeader(card, width - stampWidth - 68, stampWidth)
    local action = addon.CreateJournalCardAction(card)
    addon.AnchorFullJournalAction(card, action, stamp)
    action:SetIcon("Interface\\FriendsFrame\\InformationIcon")
    action:SetTooltipInfo(L.battlegroundResults)
    action:SetOnClickHandler(function()
        local entry = card.entry
        addon.OpenBattlegroundResults(entry.match, entry.rival.guid, owner, entry.localTeam)
    end)
    local centerWidth, inset = 100, 14
    local sideWidth = (width - centerWidth - 2 * inset) / 2
    local cell = sideWidth / 2
    local team = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    team:SetPoint("TOP", 0, -rivalRosterTop)
    team:SetWidth(centerWidth)
    team:SetWordWrap(true)
    team:SetMaxLines(2)
    team:SetText(L.rivalBattleTeamResult)
    local setResult = addon.CreateJournalCenteredResult(card, centerWidth)
    local binds, metrics = {}, {}
    local common = CommonStats()
    local stats = { common[1], common[2], common[5], common[6] }
    for _, stat in ipairs(stats) do stat.tooltip = L.rivalBattleTotals end
    for side = 1, 2 do
        local x = side == 1 and inset or width - inset - sideWidth
        binds[side] = addon.CreateJournalParticipant(card, side == 2, sideWidth, x, -rivalRosterTop,
            addon.SetBattlegroundRaceIcon)
        metrics[side] = {}
        for index = 1, #stats do
            local metric = CreateMetric(card, cell, true)
            metric:SetPoint("CENTER", card, "TOPLEFT", x + ((index - 1) % 2 + 0.5) * cell,
                -rivalMetricsTop - math.floor((index - 1) / 2) * metricHeight)
            metrics[side][index] = metric
        end
    end
    addon.CreateJournalDivider(card, -rivalFooterTop)
    local personal = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    personal:SetPoint("LEFT", card, "TOPLEFT", inset, -rivalFooterTop - metricHeight / 2 - 2)
    personal:SetWidth(width - 2 * inset - 128)
    personal:SetJustifyH("LEFT")
    personal:SetWordWrap(true)
    personal:SetMaxLines(2)
    personal:SetText(L.rivalBattlePersonalScore)
    local personalStats = {
        { title = L.rivalBGKillsHint, tooltip = L.rivalRecordedHint, recorded = true,
            icon = addon.battlegroundFinishingBlowIconPath },
        { title = L.rivalBGDeathsHint, tooltip = L.rivalRecordedHint, recorded = true, icon = addon.smallSkullIconPath },
    }
    local personalMetrics = {}
    for index in ipairs(personalStats) do
        local metric = CreateMetric(card, 60)
        metric:SetPoint("LEFT", card, "TOPLEFT", width - inset - (3 - index) * 60, -rivalFooterTop - metricHeight / 2 - 2)
        personalMetrics[index] = metric
    end
    function card:SetBattle(entry)
        local changed = self.entry ~= entry
        self.entry = entry
        if not entry then self:Hide(); return end
        local match = entry.match
        name:SetText(MatchName(match))
        local day, time = addon.JournalDate({ time = match.finishedAt })
        stamp:SetText(("%s  %s    %s"):format(day, time, MatchDuration(match)))
        if changed then addon.HideOwnedTooltip(action) end
        setResult(addon.BattlegroundMatchOutcome(match, entry.localTeam), changed, -rivalRosterTop - 59)
        personalMetrics[1]:SetStat(personalStats[1], entry.personal.kills)
        personalMetrics[2]:SetStat(personalStats[2], entry.personal.deaths)
        for side, player in ipairs({ entry.player, entry.rival }) do
            local race, sex, class = addon.BattlegroundPlayerAppearance(player)
            binds[side]({ id = player.guid, name = player.name, race = race, sex = sex, class = class,
                classLabel = player.className })
            for index, stat in ipairs(stats) do metrics[side][index]:SetStat(stat, StatValue(player, stat.key)) end
        end
        self:Show()
    end
    return card
end

local function DemoMatches()
    local scenarios = {
        { L.battlegroundDemoWarsong, 20, 1, { L.battlegroundDemoCaptures, L.battlegroundDemoReturns }, map = warsongMap },
        { L.battlegroundDemoAlterac, 80, 0, {}, map = 30 },
        { L.battlegroundDemoArathi, 14, 2, { L.battlegroundDemoAssaulted, L.battlegroundDemoDefended }, map = 529 },
        { L.battlegroundDemoWarsong, 0, nil, { L.battlegroundDemoCaptures, L.battlegroundDemoReturns }, map = warsongMap },
        { L.battlegroundDemoArathi, 30, 0, { L.battlegroundDemoAssaulted, L.battlegroundDemoDefended }, map = 529 },
        { L.battlegroundDemoWarsong, 20, 1, { L.battlegroundDemoCaptures, L.battlegroundDemoReturns }, map = warsongMap },
    }
    for id = 1, 10 do scenarios[2][4][id] = L.battlegroundDemoObjective:format(id) end
    local matches = {}
    local now = GetServerTime()
    for index, scenario in ipairs(scenarios) do
        local name, count, winner, labels = unpack(scenario, 1, 4)
        local match = { id = "demo" .. index, finishedAt = now - index * 7200,
            duration = winner and 1060 * index, winner = winner, localTeam = 1, players = {}, objectives = {} }
        match.name, match.map = name, scenario.map
        if count == 0 then match.localTeam = nil end
        if index == 6 then match.localTeam = 0 end
        match.expectedCount, match.hasScoreboard = index == 3 and 30 or count, count > 0
        for order, label in ipairs(labels or {}) do
            local id = order
            if match.map == warsongMap then id = order == 1 and flagCapture or flagReturn end
            if match.map == 529 then id = 121 + order end
            match.objectives[id] = { id = id, name = label, orderIndex = order }
        end
        local selfPosition = match.localTeam == 0 and count or math.floor(count / 2)
        for position = 1, count do
            local team = position > count / 2 and 0 or 1
            local row = { name = ("Demo%02d-Preview"):format(position), faction = team, isSelf = position == selfPosition,
                gender = position % 2 + 2, raceFile = team == 1 and "nightelf" or "orc",
                classToken = ({ "WARRIOR", "SHAMAN", "MAGE", "PRIEST", "HUNTER" })[position % 5 + 1],
                killingBlows = position % 23, deaths = position % 7, honorableKills = position % 47,
                damageDone = position * 1559, healingDone = (position % 5) * 3176, objectives = {} }
            if position % 3 == 0 then row.honorGained = position * 2 end
            for id, column in pairs(match.objectives) do row.objectives[id] = position % (column.orderIndex + 1) end
            if row.isSelf and index == 1 then row.damageDone, row.healingDone = 59489, 3898 end
            if row.isSelf and index == 6 then row.damageDone, row.healingDone = 124780, 999 end
            if row.isSelf and index == 3 then row.damageDone, row.healingDone = nil, nil end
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

function addon.SetBattlegroundHistoryFilter(map)
    if map then showingDemo = false end
    if filterMap == map then return end
    filterMap = map
    addon.RefreshBattlegroundArchive()
end

function addon.SetBattlegroundDemo(enabled)
    showingDemo = enabled
    if enabled and addon.OpenBattlegroundJournal then addon.OpenBattlegroundJournal() end
    addon.RefreshBattlegroundArchive()
end

local function CreateResultsWindow(owner)
    local right = CreateFrame("Frame", "NamesInRedBattlegroundResults", UIParent, "PortraitFrameTemplate")
    right:Hide()
    local screenWidth = UIParent:GetWidth()
    right:SetSize(math.min(1080, math.max(500, (screenWidth or 1100) - 30)), 550)
    right:SetPoint("CENTER")
    right:SetFrameStrata("DIALOG")
    right:SetToplevel(true)
    right:SetClampedToScreen(true)
    right:EnableMouse(true)
    right:SetTitle(L.battlegroundResults)
    addon.SetBookPortrait(right)
    local backing = right:CreateTexture(nil, "BACKGROUND", nil, -7)
    backing:SetPoint("TOPLEFT", 2, -21)
    backing:SetPoint("BOTTOMRIGHT", -2, 2)
    backing:SetColorTexture(0.065, 0.047, 0.033, 1)
    if right.Bg and addon.ApplyAtlas(right.Bg, "Profession-Background-Overview") and right.TopTileStreaks then
        right.TopTileStreaks:Hide()
    end
    right.onCloseCallback = function() right:Hide(); return false end
    addon.UseJournalWindowBehavior(right)
    local trim = CreateFrame("Frame", nil, right)
    trim:SetPoint("TOPLEFT", 4, -26)
    trim:SetPoint("BOTTOMRIGHT", -4, 4)
    addon.InsideTrim(trim)
    tinsert(UISpecialFrames, right:GetName())
    local journalName = owner:GetName()
    local journalSuspended
    right:HookScript("OnShow", function()
        if journalSuspended then return end
        for index = #UISpecialFrames, 1, -1 do
            if UISpecialFrames[index] == journalName then
                table.remove(UISpecialFrames, index)
                journalSuspended = true
            end
        end
    end)
    right:HookScript("OnHide", function()
        shownMatch, shownRival = nil, nil
        -- CloseSpecialWindows iterates the live array. Restore our journal's
        -- Escape entry after that traversal, for the next key press.
        C_Timer.After(0, function()
            if journalSuspended and not right:IsShown() then
                tinsert(UISpecialFrames, journalName)
                journalSuspended = nil
            end
        end)
    end)
    local match, columns, highlightedRival
    local sortKey, ascending, horOffset = "killingBlows", false, 0
    local rowFrames, headers = {}, {}
    local width = right:GetWidth() - 42

    local name = right:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    name:SetPoint("TOPLEFT", 58, -37)
    name:SetWidth(right:GetWidth() - 80)
    name:SetJustifyH("LEFT")
    local details = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    details:SetPoint("TOPLEFT", 58, -61)
    details:SetWidth(right:GetWidth() - 80)
    details:SetJustifyH("LEFT")
    local empty = right:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("CENTER")

    local header = CreateFrame("Frame", nil, right)
    header:SetPoint("TOPLEFT", 16, -93)
    header:SetSize(width, headerHeight)
    header:SetClipsChildren(true)
    local slider = CreateFrame("Slider", nil, right)
    slider:SetOrientation("HORIZONTAL")
    slider:SetPoint("BOTTOMLEFT", 16, 8)
    slider:SetPoint("BOTTOMRIGHT", -26, 8)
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
    local function HideHeaderTooltips()
        for _, button in ipairs(headers) do addon.HideOwnedTooltip(button) end
    end
    right:HookScript("OnHide", HideHeaderTooltips)
    slider:SetScript("OnValueChanged", function(_, value)
        HideHeaderTooltips()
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
            row.playerName:SetJustifyH("LEFT")
            row.playerName:SetWordWrap(true)
            row.playerName:SetMaxLines(2)
            row.values = {}
            rowFrames[#rowFrames + 1] = row
        end
        Position(row)
        row.content:SetWidth(headerContent:GetWidth())
        local color = factionColors[player.faction] or neutral
        local opacity = player.isSelf and 0.71 or (highlightedRival and player.guid == highlightedRival) and 0.52 or 0.34
        row.background:SetColorTexture(color[1] * 0.38, color[2] * 0.38, color[3] * 0.38, opacity)
        local race, sex, class = addon.BattlegroundPlayerAppearance(player)
        local hasRace = addon.SetBattlegroundRaceIcon(row.race, race, sex)
        local hasClass = addon.SetClassIcon(row.class, class)
        if not hasRace then
            row.race:SetTexture(nil)
            row.race:SetTexCoord(0, 1, 0, 1)
        end
        if not hasClass then
            row.class:SetTexture(nil)
            row.class:SetTexCoord(0, 1, 0, 1)
        end
        row.race:SetShown(hasRace == true)
        row.class:SetShown(hasClass == true)
        row.playerName:SetWidth(columns[1].width - 44)
        row.playerName:SetTextColor(unpack(color))
        row.playerName:SetText(player.name or (player.isSelf and L.battlegroundSelf or L.unknownPlayer))
        for index = 2, #columns do
            local column = columns[index]
            local cell = row.values[index]
            if not cell then
                cell = row.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.values[index] = cell
            end
            cell:SetPoint("CENTER", row.content, "LEFT", column.center, 0)
            cell:SetWidth(column.width - 6)
            cell:SetJustifyH("CENTER")
            cell:Show()
            cell:SetText(FormatValue(StatValue(player, column.key), column.compact))
        end
        for index, cell in pairs(row.values) do
            if not columns[index] then cell:Hide() end
        end
    end

    local players = ScrollList(right, 141, 25, rowHeight, "Frame", BindPlayer)
    players:RegisterCallback(BaseScrollBoxEvents.OnScroll, HideHeaderTooltips)
    local function RefreshPlayers(retain)
        HideHeaderTooltips()
        for _, item in ipairs(headers) do
            if item.column then
                local selectedColumn = item.column.key == sortKey
                item.arrow:SetShown(selectedColumn)
                item.arrow:SetTexCoord(0, 0.5625, ascending and 1 or 0, ascending and 0 or 1)
            end
        end
        players:SetDataProvider(CreateDataProvider(match and addon.SortedBattlegroundPlayers(match, sortKey, ascending) or {}),
            retain and ScrollBoxConstants.RetainScrollPosition)
    end

    function right:ShowMatch(newMatch, retain, rivalGUID, localTeam)
        local same = retain and match and match.id == newMatch.id
        match, highlightedRival = newMatch, rivalGUID
        if not same then sortKey, ascending = "killingBlows", false end
        name:SetText(MatchName(match))
        local day, time = addon.JournalDate({ time = match.finishedAt })
        local summary = ("%s  %s      %s      %s"):format(day, time, MatchDuration(match), MatchOutcome(match, localTeam))
        if match.expectedCount and #match.players < match.expectedCount then
            summary = summary .. "      " .. L.battlegroundPartial:format(#match.players, match.expectedCount)
        elseif not match.hasScoreboard then
            summary = summary .. "      " .. L.partialRoster
        end
        details:SetText(summary)
        empty:SetText(#match.players == 0 and L.noBattlegroundRoster or "")
        columns = ColumnDefinitions(match)
        local total, hasSortKey = 0, false
        for index, column in ipairs(columns) do
            local button = headers[index]
            if not button then
                button = CreateFrame("Button", nil, headerContent)
                button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                button.label = button:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
                button.label:SetPoint("TOPLEFT", index == 1 and 40 or 3, -2)
                button.label:SetPoint("BOTTOMRIGHT", -3, 8)
                button.label:SetJustifyH(index == 1 and "LEFT" or "CENTER")
                button.label:SetJustifyV("MIDDLE")
                button.label:SetWordWrap(true)
                button.label:SetMaxLines(3)
                button.arrow = button:CreateTexture(nil, "OVERLAY")
                button.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
                button.arrow:SetSize(9, 8)
                button.arrow:SetPoint("BOTTOM", 0, 0)
                button:SetScript("OnEnter", function(self)
                    Tooltip(self, self.column.title or self.column.label, nil, self.column.tooltip)
                end)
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
            if not column.width then
                local minimum = column.objective and 98 or 78
                column.width = math.max(minimum, math.min(166, math.ceil(button.label:GetUnboundedStringWidth() / 2 + 15)))
            end
            button:Show()
            total = total + column.width
            hasSortKey = hasSortKey or column.key == sortKey
        end
        for index = #columns + 1, #headers do
            headers[index]:Hide()
            headers[index].column = nil
        end
        if not hasSortKey then sortKey, ascending = "killingBlows", false end
        local spare = math.max(0, width - total)
        local x = 0
        for index, column in ipairs(columns) do
            column.width = column.width + spare / #columns
            column.center = x + column.width / 2
            headers[index]:SetPoint("TOP", headerContent, "TOPLEFT", column.center, 0)
            headers[index]:SetSize(column.width, headerHeight)
            x = x + column.width
        end
        headerContent:SetWidth(math.max(width, total))
        local overflow = math.max(0, total - width)
        slider:SetMinMaxValues(0, overflow)
        slider:SetValue(same and math.min(horOffset, overflow) or 0)
        slider:SetShown(overflow > 0)
        RefreshPlayers(same)
    end

    return right
end

function addon.OpenBattlegroundResults(match, rivalGUID, owner, localTeam)
    if not match then return end
    resultsWindow = resultsWindow or CreateResultsWindow(owner or journalWindow)
    shownMatch, shownRival = match, rivalGUID
    resultsWindow:ShowMatch(match, nil, rivalGUID, localTeam)
    if resultsWindow:IsShown() then resultsWindow:Raise() else resultsWindow:Show() end
end

function addon.CreateBattlegroundJournal(parent, list, owner)
    page, dirty, journalWindow = parent, true, owner
    local title = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 20, -15)
    local empty = parent:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("CENTER")
    empty:SetText(L.noBattlegroundMatches)
    local clear = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    clear:SetPoint("TOPRIGHT", -42, -10)
    clear:SetSize(150, 24)
    clear:SetText(L.battlegroundAllMaps)
    clear:SetScript("OnClick", function() addon.SetBattlegroundHistoryFilter(nil) end)
    local wasDemo, previousArchive, previousFilter, demoMatches
    function parent:Refresh()
        local archive = addon.db.battlegroundArchive
        if not dirty and showingDemo == wasDemo and archive == previousArchive then return end
        if wasDemo ~= showingDemo or previousFilter ~= filterMap then list:SetVerticalScroll(0) end
        dirty, previousArchive = false, archive
        if showingDemo and not demoMatches then demoMatches = DemoMatches() end
        local rows = showingDemo and demoMatches or addon.SortedBattlegroundMatches(archive, filterMap)
        local text = showingDemo and L.battlegroundDemo or L.battlegroundHistory
        if filterMap and not showingDemo then
            local map = addon.BattlegroundSummary(addon.db).maps[filterMap]
            text = L.battlegroundHistoryFilter:format(addon.BattlegroundSummaryName(map or { map = filterMap }))
        end
        title:SetText(text)
        title:SetWidth(parent:GetWidth() - 230)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        clear:SetShown(filterMap ~= nil and not showingDemo)
        empty:SetShown(#rows == 0)
        list:SetEntries(rows)
        if shownMatch and not shownRival then
            local found
            for _, match in ipairs(rows) do if match == shownMatch then found = match; break end end
            if found then resultsWindow:ShowMatch(found, true) else resultsWindow:Hide() end
        end
        wasDemo, previousFilter = showingDemo, filterMap
    end
end
