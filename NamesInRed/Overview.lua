local _, addon = ...
local L, Read = addon.L, addon.SafeRead
local rankFactionID = 2800
local journalIcon = "Interface\\Icons\\INV_Misc_Book_09"
local tabIcon = "Interface\\Icons\\Achievement_General"
addon.overviewTabIcons = { tabIcon, "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", journalIcon }

local function Accessible(value)
    return type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function Count(value)
    value = addon.Readable(value)
    if type(value) == "number" and value >= 0 and value < math.huge and value == math.floor(value) then return value end
end

local function Format(value)
    if value == nil then return "—" end
    return BreakUpLargeNumbers and BreakUpLargeNumbers(value) or ("%.0f"):format(value)
end

function addon.ReadOverviewCharacter()
    local data = { lifetimeHK = Count(Read(GetPVPLifetimeStats)), faction = Read(UnitFactionGroup, "player") }
    local info = Read(C_MajorFactions and C_MajorFactions.GetMajorFactionProgressionInfo, rankFactionID)
    if not Accessible(info) then return data end
    local rank, maximum = Count(info.renownLevel), Count(info.maxLevel)
    if not rank then return data end
    local faction = data.faction
    if rank == 0 then
        data.rankTitle = addon.Readable(PVP_RANK_0_NAME)
        if faction == "Alliance" or faction == "Horde" then data.rankAtlas = "UI-Character-Info-Honor-Icon-" .. faction end
    else
        data.rankAtlas = ("UI-Character-Info-Honor-Icon-%d"):format(rank)
        local first = Count(Enum and Enum.PvPRanks and Enum.PvPRanks.Rank_1)
        local sex = Read(UnitSex, "player")
        if first and (sex == 2 or sex == 3) and (faction == "Alliance" or faction == "Horde") then
            local key = ("PVP_RANK_%d_%d"):format(first + rank - 1, faction == "Alliance" and 1 or 0)
            local title = Read(GetText, key, sex)
            if type(title) == "string" and title ~= "" and title ~= key then data.rankTitle = title end
        end
    end
    data.maxRank = maximum and maximum > 0 and rank == maximum or nil
    local current, required = Count(info.renownReputationEarned), Count(info.renownLevelThreshold)
    if not data.maxRank and current and required and required > 0 and current <= required then
        data.current, data.required = current, required
    end
    return data
end

local function Tooltip(owner, title, detail)
    owner:EnableMouse(true)
    owner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title, nil, nil, nil, nil, true)
        GameTooltip:AddLine(detail(), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", addon.HideOwnedTooltip)
    owner:SetScript("OnHide", addon.HideOwnedTooltip)
end

local function Label(parent, font, anchor, width, height, y)
    local label = parent:CreateFontString(nil, "ARTWORK", font)
    label:SetPoint("TOP", anchor, anchor == parent and "TOP" or "BOTTOM", 0, y)
    label:SetSize(width, height)
    label:SetJustifyH("CENTER")
    label:SetWordWrap(true)
    return label
end

local function SetMetricValue(value, font, width, amount, compactFont)
    value:SetFontObject(font)
    value:SetText(Format(amount))
    if value:GetUnboundedStringWidth() > width then
        value:SetFontObject("GameFontHighlightLarge")
        if compactFont and value:GetUnboundedStringWidth() > width then value:SetFontObject(compactFont) end
    end
end

local function Metric(parent, center, top, prominent, label, texture, tip)
    local tile = CreateFrame("Frame", nil, parent)
    local width, size = 208, prominent and 62 or 44
    tile:SetSize(width, prominent and 185 or 138)
    tile:SetPoint("TOP", parent, "TOPLEFT", center, -top)
    local icon = tile:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOP")
    icon:SetSize(size, size)
    if texture then icon:SetTexture(texture) end
    Label(tile, prominent and "GameFontNormalLarge" or "GameFontNormal", icon, width, 42, -8):SetText(label)
    local font = prominent and "GameFontHighlightHuge2" or "GameFontHighlightHuge"
    local value = Label(tile, font, tile, width, 40, -size - 50)
    value:SetWordWrap(false)
    Tooltip(tile, label, tip)
    return function(amount, updatedTexture)
        if updatedTexture then icon:SetTexture(updatedTexture) end
        SetMetricValue(value, font, width, amount)
    end
end

local function RankBar(parent, title)
    local bar
    if ColoredProgressBarMixin then
        local ok, frame = pcall(CreateFrame, "Frame", nil, parent, "ColoredProgressBarTemplate")
        if ok then
            bar = frame
            bar:SetHeight(29)
        end
    end
    if not bar then
        bar = CreateFrame("StatusBar", nil, parent)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        bar:SetMinMaxValues(0, 1)
        local background = bar:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetColorTexture(0.12, 0.12, 0.12, 1)
        bar.SetFillPercent = bar.SetValue
        bar:SetHeight(13)
    end
    bar:SetWidth(212)
    bar:SetPoint("TOP", title, "BOTTOM", 0, -8)
    return bar
end

local function FunctionalOverview(page, tips)
    local width = page:GetWidth()
    local rank = CreateFrame("Frame", nil, page)
    rank:SetSize(256, 240)
    rank:SetPoint("TOP", page, "TOPLEFT", width / 6, -45)
    local badge = rank:CreateTexture(nil, "ARTWORK")
    badge:SetPoint("TOP", 0, 0)
    badge:SetSize(120, 120)
    local title = Label(rank, "GameFontNormalLarge", rank, 244, 48, -126)
    local progress = RankBar(rank, title)
    Tooltip(progress, L.overviewRankProgress, tips.progress)

    local divider = page:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOP", 0, -318)
    divider:SetSize(width - 94, 13)
    divider:SetTexture("Interface\\Common\\UI-TooltipDivider-Transparent")

    return {
        badge = badge, badgeSize = 120, fallbackBadge = tabIcon, title = title, progress = progress,
        wins = Metric(page, width / 2, 75, true, L.wins, addon.swordsIconPath, tips.wins),
        losses = Metric(page, width * 5 / 6, 75, true, L.losses, addon.defeatStatIconPath, tips.losses),
        honor = Metric(page, width / 6, 366, false, L.overviewHonor, nil, tips.honor),
        hk = Metric(page, width / 2, 366, false, L.honorableKills, addon.honorableKillIconPath, tips.hk),
        skirmishes = Metric(page, width * 5 / 6, 366, false, L.overviewTotal, journalIcon, tips.skirmishes),
    }
end

local function AllianceOverview(page, tips)
    -- Artwork coordinates from the design, independent of the pane and UI scale.
    local artWidth, artHeight = 1448, 1086
    local scale = math.min(page:GetWidth() / artWidth, page:GetHeight() / artHeight)
    local canvas = CreateFrame("Frame", nil, page)
    canvas:SetSize(artWidth * scale, artHeight * scale)
    canvas:SetPoint("CENTER")
    local background = canvas:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    if not background:SetTexture("Interface\\AddOns\\NamesInRed\\Art\\AllianceOverview.tga") then
        canvas:Hide()
        return
    end
    background:SetTexCoord(0, artWidth / 2048, 0, artHeight / 2048)

    local function Position(region, x, y, width, height)
        region:SetSize(width * scale, height * scale)
        region:SetPoint("TOP", canvas, "TOPLEFT", x * scale, -y * scale)
    end

    local function StyledLabel(parent, font)
        local label = parent:CreateFontString(nil, "ARTWORK", font)
        label:SetJustifyH("CENTER")
        label:SetShadowColor(0, 0, 0, 1)
        label:SetShadowOffset(1, -1)
        return label
    end

    local function Plaque(x, y, width, height, labelHeight, labelFont, heading, tip)
        local target = CreateFrame("Frame", nil, canvas)
        Position(target, x, y, width, height)
        Tooltip(target, heading, tip)

        local label = StyledLabel(target, labelFont)
        label:SetPoint("TOP")
        label:SetSize(width * scale, labelHeight * scale)
        label:SetWordWrap(true)
        label:SetMaxLines(2)
        label:SetText(heading)
        local font = "GameFontHighlightHuge"
        local value = StyledLabel(target, font)
        value:SetPoint("TOP", label, "BOTTOM")
        value:SetSize(width * scale, (height - labelHeight) * scale)
        value:SetWordWrap(false)
        return function(amount)
            SetMetricValue(value, font, width * scale, amount, "GameFontHighlightSmall")
        end
    end

    local badge = canvas:CreateTexture(nil, "ARTWORK")
    badge:SetPoint("CENTER", canvas, "TOPLEFT", 724 * scale, -216 * scale)
    local title = StyledLabel(canvas, "GameFontNormalHuge")
    Position(title, 724, 370, 760, 92)
    title:SetWordWrap(true)
    title:SetMaxLines(2)
    local progress = CreateFrame("Frame", nil, canvas)
    Position(progress, 724, 524, 630, 48)
    Tooltip(progress, L.overviewRankProgress, tips.progress)
    local heading = StyledLabel(canvas, "GameFontNormalLarge")
    Position(heading, 724, 636, 560, 66)
    heading:SetText(L.overviewSkirmishStats)

    return canvas, {
        badge = badge, badgeSize = 172 * scale, title = title,
        honor = Plaque(347, 260, 222, 90, 43, "GameFontNormalSmall", L.overviewHonor, tips.honor),
        hk = Plaque(1105, 260, 222, 90, 43, "GameFontNormalSmall", L.honorableKills, tips.hk),
        wins = Plaque(314, 835, 360, 120, 50, "GameFontNormal", L.wins, tips.wins),
        skirmishes = Plaque(724, 835, 360, 120, 50, "GameFontNormal", L.overviewTotal, tips.skirmishes),
        losses = Plaque(1133, 835, 360, 120, 50, "GameFontNormal", L.losses, tips.losses),
    }
end

local function UpdateRank(layout, data)
    layout.title:SetText(data.rankTitle or L.overviewUnavailable)
    local info = data.rankAtlas and Read(C_Texture and C_Texture.GetAtlasInfo, data.rankAtlas)
    local atlasWidth, atlasHeight
    if Accessible(info) then atlasWidth, atlasHeight = Count(info.width), Count(info.height) end
    if atlasWidth and atlasWidth > 0 and atlasHeight and atlasHeight > 0 then
        local scale = layout.badgeSize / math.max(atlasWidth, atlasHeight)
        layout.badge:SetSize(scale * atlasWidth, scale * atlasHeight)
        layout.badge:SetAtlas(data.rankAtlas)
        layout.badge:Show()
    elseif layout.fallbackBadge then
        layout.badge:SetSize(layout.badgeSize, layout.badgeSize)
        layout.badge:SetTexture(layout.fallbackBadge)
    else
        layout.badge:Hide()
    end
    if layout.progress then
        layout.progress:SetFillPercent(data.maxRank and 1 or (data.required and data.current / data.required) or 0)
    end
end

function addon.CreateOverviewPage(page, functionalPage)
    local data, totals = {}, {}
    local tips = {
        progress = function()
            if data.maxRank then return L.overviewMaxRank end
            if data.required then return ("%s / %s"):format(Format(data.current), Format(data.required)) end
            return L.overviewUnavailable
        end,
        wins = function()
            local decided = totals.totalWins + totals.totalLosses
            return decided > 0 and L.overviewWinRate:format(100 * totals.totalWins / decided)
                or L.overviewWinRateUnavailable
        end,
        losses = function() return L.lossesDescription end,
        honor = function() return L.overviewRecordedHonor end,
        hk = function() return data.lifetimeHK ~= nil and L.overviewLifetimeHK or L.overviewJournalRewards end,
        skirmishes = function() return L.overviewTotalHint end,
    }
    local functional = FunctionalOverview(functionalPage, tips)
    local alliancePage, alliance, allianceAttempted
    local layout, honorTexture = functional

    function page:Refresh()
        totals = addon.Ledger.Overview(addon.db)
        layout.wins(totals.totalWins)
        layout.losses(totals.totalLosses)
        layout.honor(addon.Ledger.RecordedHonor(addon.db), honorTexture)
        layout.hk(data.lifetimeHK or totals.honorableKills)
        layout.skirmishes(totals.totalSkirmishes)
    end

    function page:RefreshCharacter()
        data = addon.ReadOverviewCharacter()
        if data.faction == "Alliance" and not allianceAttempted then
            allianceAttempted = true
            alliancePage, alliance = AllianceOverview(page, tips)
        end
        local useAlliance = data.faction == "Alliance" and alliance ~= nil
        layout = useAlliance and alliance or functional
        if alliancePage then alliancePage:SetShown(useAlliance) end
        functionalPage:SetShown(not useAlliance)
        UpdateRank(layout, data)
        if not useAlliance then honorTexture = Read(addon.HonorIconTexture, data.faction) or tabIcon end
        page:Refresh()
    end

    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED",
        "PLAYER_PVP_RANK_CHANGED", "PLAYER_PVP_KILLS_CHANGED", "PLAYER_REGEN_ENABLED" }) do
        pcall(page.RegisterEvent, page, event)
    end
    page:SetScript("OnEvent", function(self, event, unit)
        unit = addon.Readable(unit)
        if self:IsVisible() and (event ~= "PLAYER_PVP_KILLS_CHANGED" or unit == nil or unit == "player") then
            self:RefreshCharacter()
        end
    end)
end
