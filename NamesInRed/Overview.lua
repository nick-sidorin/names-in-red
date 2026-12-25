local _, addon = ...
local L, Read = addon.L, addon.SafeRead
local rankFactionID = 2800
local journalIcon = "Interface\\Icons\\INV_Misc_Book_09"
local tabIcon = "Interface\\Icons\\Achievement_General"
local factionTabIcons = {
    Alliance = "Interface/ICONS/INV_SideTab_Honor_Alliance_c60",
    Horde = "Interface/ICONS/INV_SideTab_Honor_Horde_c60",
}
local overviewPage, mockRank, mockProgress, mockFaction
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

local battlegroundStats = { [839] = "played", [840] = "wins" }
local statisticSlots = {}

local function ReadStatistic(category, index)
    if type(GetStatistic) ~= "function" then return end
    local ok, quantity, skip, id = pcall(GetStatistic, category, index)
    if not ok or (issecretvalue and issecretvalue(skip)) or skip then return end
    quantity = addon.Readable(quantity)
    if type(quantity) == "string" then quantity = tonumber(quantity) end
    return Count(id), Count(quantity)
end

local function ReadBattlegroundStats()
    local values, missing = {}, {}
    for id, field in pairs(battlegroundStats) do
        local slot = statisticSlots[id]
        local readID, value
        if slot then readID, value = ReadStatistic(slot.category, slot.index) end
        if readID == id then
            values[field] = value
        else
            missing[id] = true
        end
    end
    if not next(missing) then return values end
    local categories = Read(GetStatisticsCategoryList)
    if not Accessible(categories) then return values end
    local visited = {}
    for _, category in pairs(categories) do
        category = Count(category)
        if category and not visited[category] then
            visited[category] = true
            local count = Count(Read(GetCategoryNumAchievements, category)) or 0
            for index = 1, count do
                local id, value = ReadStatistic(category, index)
                if missing[id] then
                    statisticSlots[id] = { category = category, index = index }
                    values[battlegroundStats[id]], missing[id] = value, nil
                    if not next(missing) then return values end
                end
            end
        end
    end
    return values
end

local function RankAppearance(rank, faction)
    local knownFaction = faction == "Alliance" or faction == "Horde"
    if rank == 0 then
        return addon.Readable(PVP_RANK_0_NAME), knownFaction and "UI-Character-Info-Honor-Icon-" .. faction or nil
    end
    local atlas = ("UI-Character-Info-Honor-Icon-%d"):format(rank)
    local first = Count(Enum and Enum.PvPRanks and Enum.PvPRanks.Rank_1)
    local sex = Read(UnitSex, "player")
    if first and (sex == 2 or sex == 3) and knownFaction then
        local key = ("PVP_RANK_%d_%d"):format(first + rank - 1, faction == "Alliance" and 1 or 0)
        local title = Read(GetText, key, sex)
        if type(title) == "string" and title ~= "" and title ~= key then return title, atlas end
    end
    return nil, atlas
end

function addon.ReadOverviewCharacter()
    local data = { lifetimeHK = Count(Read(GetPVPLifetimeStats)), faction = Read(UnitFactionGroup, "player") }
    local info = Read(C_MajorFactions and C_MajorFactions.GetMajorFactionProgressionInfo, rankFactionID)
    if not Accessible(info) then return data end
    local rank, maximum = Count(info.renownLevel), Count(info.maxLevel)
    if not rank then return data end
    data.rank = rank
    data.rankTitle, data.rankAtlas = RankAppearance(rank, data.faction)
    data.maxRank = maximum and maximum > 0 and rank == maximum or nil
    local current, required = Count(info.renownReputationEarned), Count(info.renownLevelThreshold)
    if not data.maxRank and current and required and required > 0 and current <= required then
        data.current, data.required = current, required
    end
    return data
end

function addon.OverviewDebugFaction()
    return mockFaction
end

function addon.SetOverviewDebugValue(kind, value)
    if kind == "rank" then
        mockRank = value
    elseif kind == "rankprogress" then
        mockProgress = value
    elseif kind == "overviewfaction" then
        mockFaction = value
        if addon.RefreshBattlegroundSummary then addon.RefreshBattlegroundSummary() end
    end
    if overviewPage and overviewPage:IsVisible() then overviewPage:RefreshCharacter() end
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
    local title = Label(rank, "GameFontNormalLarge2", rank, 244, 48, -126)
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
        played = Metric(page, width * 5 / 6, 366, false, L.overviewTotal, journalIcon, tips.played),
    }
end

-- The highlight uses the fixed fill's alpha to stay inside the painted opening.
function addon.CreateProgressGlint(track, fill, openingPath, width, height, style)
    local glint = track:CreateTexture(nil, "OVERLAY")
    glint:Hide()
    local opening = track:CreateMaskTexture()
    local path = style and style.path or "Interface\\AddOns\\NamesInRed\\Art\\OverviewProgressGlint.tga"
    if not glint:SetTexture(path)
        or not opening:SetTexture(openingPath, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") then return end
    opening:SetAllPoints(fill)
    glint:SetSize(width, height)
    glint:AddMaskTexture(opening)
    if style then glint:SetBlendMode(style.blendMode) end
    return function(edge)
        local visible = edge and edge > 0
        if visible then
            glint:SetPoint("TOPRIGHT", fill, "TOPLEFT", edge, 0)
            glint:SetAlpha(math.min(1, edge / width))
        end
        glint:SetShown(not not visible)
    end
end

local function IllustratedOverview(page, tips)
    -- Artwork coordinates from the design, independent of the pane and UI scale.
    local artWidth, artHeight = 1448, 1086
    local scale = page:GetWidth() / artWidth
    local canvas = CreateFrame("Frame", nil, page)
    canvas:SetAllPoints(page)
    local background = canvas:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()

    local function Position(region, x, y, width, height, dy)
        region:SetSize(width * scale, height * scale)
        region:SetPoint("TOP", canvas, "TOPLEFT", x * scale, -y * scale + (dy or 0))
    end

    local function StyledLabel(parent, font)
        local label = parent:CreateFontString(nil, "ARTWORK", font)
        label:SetJustifyH("CENTER")
        label:SetShadowColor(0, 0, 0, 1)
        label:SetShadowOffset(1, -1)
        return label
    end

    local function Plaque(x, y, width, height, labelHeight, upper, heading, tip)
        local target = CreateFrame("Frame", nil, canvas)
        Position(target, x, y, width, height)
        Tooltip(target, heading, tip)

        local label = StyledLabel(target, upper and "GameFontNormalSmall" or "GameFontNormal")
        label:SetPoint("TOP")
        label:SetSize(width * scale, labelHeight * scale)
        label:SetWordWrap(true)
        label:SetMaxLines(2)
        label:SetText(heading)
        local font = upper and "GameFontHighlightHuge" or "GameFontHighlightHuge2"
        local value = StyledLabel(target, font)
        value:SetPoint("TOP", label, "BOTTOM", 0, upper and 2 or 0)
        value:SetSize(width * scale, (height - labelHeight) * scale)
        value:SetWordWrap(false)
        return function(amount)
            SetMetricValue(value, font, width * scale, amount, "GameFontHighlightSmall")
        end
    end

    local badge = canvas:CreateTexture(nil, "ARTWORK")
    badge:SetPoint("CENTER", canvas, "TOPLEFT", 724 * scale, -235 * scale)
    local title = StyledLabel(canvas, "GameFontNormalLarge2")
    Position(title, 724, 396, 760, 76, -1.5)
    title:SetWordWrap(true)
    title:SetMaxLines(2)
    local progress = CreateFrame("Frame", nil, canvas)
    Position(progress, 724, 530, 628, 40)
    Tooltip(progress, L.overviewRankProgress, tips.progress)
    local fill = progress:CreateTexture(nil, "ARTWORK")
    local mask = progress:CreateMaskTexture()
    local artPath = "Interface\\AddOns\\NamesInRed\\Art\\"
    local hasMask = mask:SetTexture(artPath .. "AllianceProgressMask.tga",
        "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    local fillWidth, fillHeight = 627 * scale, 39 * scale
    fill:SetSize(fillWidth, fillHeight)
    fill:SetPoint("TOPLEFT", canvas, "TOPLEFT", 410 * scale, -529 * scale)
    fill:Hide()
    if hasMask then
        mask:SetSize(fillWidth + 25 * scale, fillHeight)
        fill:AddMaskTexture(mask)
    end
    -- Both faction fills share this alpha cutout, including the gold crest.
    local setGlint = hasMask and addon.CreateProgressGlint(progress, fill,
        artPath .. "AllianceProgressFill.tga", 36 * scale, fillHeight)
    function progress:SetFillPercent(fraction)
        -- The energy artwork stays fixed while the reveal edge carries its glint.
        local width = fillWidth * fraction
        if fraction > 0 then
            mask:SetPoint("TOPRIGHT", fill, "TOPLEFT", width, 0)
            fill:Show()
        else
            fill:Hide()
        end
        if setGlint then setGlint(width) end
    end
    local heading = StyledLabel(canvas, "GameFontNormalLarge")
    Position(heading, 724, 646, 560, 50)
    heading:SetText(L.overviewBattlegroundStats)

    return canvas, {
        badge = badge, badgeSize = 172 * scale, title = title, progress = progress,
        setArt = function(faction)
            if not hasMask
                or not background:SetTexture(artPath .. faction .. "Overview.tga")
                or not fill:SetTexture(artPath .. faction .. "ProgressFill.tga") then
                return false
            end
            background:SetTexCoord(0, artWidth / 2048, 0, artHeight / 2048)
            return true
        end,
        honor = Plaque(346, 261, 222, 88, 43, true, L.overviewHonor, tips.honor),
        hk = Plaque(1105, 261, 222, 88, 43, true, L.honorableKills, tips.hk),
        wins = Plaque(286, 845, 360, 128, 48, false, L.wins, tips.wins),
        played = Plaque(724, 845, 360, 128, 48, false, L.overviewTotal, tips.played),
        losses = Plaque(1163, 845, 360, 128, 48, false, L.losses, tips.losses),
    }
end

local function UpdateRank(layout, data, faction)
    local title, atlas = data.rankTitle, data.rankAtlas
    local gallery = addon.gallery
    local previewRank = mockRank or (gallery and gallery.rank) or (mockFaction and data.rank)
    if previewRank then title, atlas = RankAppearance(previewRank, faction) end
    layout.title:SetText(title or L.overviewUnavailable)
    local info = atlas and Read(C_Texture and C_Texture.GetAtlasInfo, atlas)
    local atlasWidth, atlasHeight
    if Accessible(info) then atlasWidth, atlasHeight = Count(info.width), Count(info.height) end
    if atlasWidth and atlasWidth > 0 and atlasHeight and atlasHeight > 0 then
        local scale = layout.badgeSize / math.max(atlasWidth, atlasHeight)
        layout.badge:SetSize(scale * atlasWidth, scale * atlasHeight)
        layout.badge:SetAtlas(atlas)
        layout.badge:Show()
    elseif layout.fallbackBadge then
        layout.badge:SetSize(layout.badgeSize, layout.badgeSize)
        layout.badge:SetTexture(layout.fallbackBadge)
    else
        layout.badge:Hide()
    end
    local previewProgress = mockProgress or (gallery and gallery.progress)
    local fraction = previewProgress and previewProgress / 100
        or (data.maxRank and 1 or (data.required and data.current / data.required) or 0)
    local progress = layout.progress
    progress:SetFillPercent(fraction)
    if GameTooltip:IsOwned(progress) then progress:GetScript("OnEnter")(progress) end
end

function addon.CreateOverviewPage(page, functionalPage, tabTexture)
    overviewPage = page
    tabTexture:SetTexture(factionTabIcons[mockFaction or (addon.gallery and addon.gallery.faction) or Read(UnitFactionGroup, "player")] or tabIcon)
    local data, matches = {}, {}
    local tips = {
        progress = function()
            local percent = mockProgress or (addon.gallery and addon.gallery.progress)
            if percent ~= nil then return L.overviewTestProgress:format(percent) end
            if data.maxRank then return L.overviewMaxRank end
            if data.required then return ("%s / %s"):format(Format(data.current), Format(data.required)) end
            return L.overviewUnavailable
        end,
        wins = function()
            local totals = addon.gallery and addon.gallery.matches or matches
            return totals.wins and totals.played and totals.played > 0 and totals.wins <= totals.played
                and L.overviewWinRate:format(100 * totals.wins / totals.played)
                or L.overviewWinRateUnavailable
        end,
        losses = function() return addon.gallery and L.battlegroundDemo or L.overviewLossesHint end,
        honor = function() return addon.gallery and L.battlegroundDemo or L.overviewRecordedHonor end,
        hk = function()
            if addon.gallery then return L.battlegroundDemo end
            return data.lifetimeHK ~= nil and L.overviewLifetimeHK or L.overviewJournalRewards
        end,
        played = function() return addon.gallery and L.battlegroundDemo or L.overviewTotalHint end,
    }
    local functional = FunctionalOverview(functionalPage, tips)
    local illustratedPage, illustrated, artFaction, useArt
    local layout, honorTexture = functional

    function page:Refresh()
        local gallery = addon.gallery
        if gallery then
            layout.wins(gallery.matches.wins)
            layout.losses(gallery.matches.losses)
            layout.honor(gallery.honor, honorTexture)
            layout.hk(gallery.hk)
            layout.played(gallery.matches.played)
            return
        end
        layout.wins(matches.wins)
        -- Defeats on this page include all client-counted battles without a win.
        local played, wins = matches.played, matches.wins
        layout.losses(played and wins and math.max(0, played - wins) or nil)
        layout.honor(addon.Ledger.RecordedHonor(addon.db), honorTexture)
        layout.hk(data.lifetimeHK or addon.Ledger.Overview(addon.db).honorableKills)
        layout.played(matches.played)
    end

    function page:RefreshCharacter()
        data = addon.ReadOverviewCharacter()
        matches = ReadBattlegroundStats()
        local faction = mockFaction or (addon.gallery and addon.gallery.faction) or data.faction
        if faction ~= artFaction then
            tabTexture:SetTexture(factionTabIcons[faction] or tabIcon)
            artFaction, useArt = faction, false
            if artFaction == "Alliance" or artFaction == "Horde" then
                if not illustratedPage then illustratedPage, illustrated = IllustratedOverview(page, tips) end
                useArt = illustrated.setArt(artFaction)
            end
        end
        layout = useArt and illustrated or functional
        if illustratedPage then illustratedPage:SetShown(useArt) end
        functionalPage:SetShown(not useArt)
        UpdateRank(layout, data, faction)
        if not useArt then honorTexture = Read(addon.HonorIconTexture, faction) or tabIcon end
        page:Refresh()
    end

    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED",
        "PLAYER_PVP_RANK_CHANGED", "PLAYER_PVP_KILLS_CHANGED", "PLAYER_REGEN_ENABLED", "CRITERIA_UPDATE" }) do
        pcall(page.RegisterEvent, page, event)
    end
    page:SetScript("OnEvent", function(self, event, unit)
        unit = addon.Readable(unit)
        if self:IsVisible() and (event ~= "PLAYER_PVP_KILLS_CHANGED" or unit == nil or unit == "player") then
            if event == "CRITERIA_UPDATE" then
                matches = ReadBattlegroundStats()
                self:Refresh()
            else
                self:RefreshCharacter()
            end
        end
    end)
end
