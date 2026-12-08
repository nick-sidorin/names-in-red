local _, addon = ...
local L = addon.L
addon.participantPortraitSize = 64
local participantBadgeSize = 24

function addon.ApplyAtlas(texture, atlas, resetTexCoords)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
        texture:SetAtlas(atlas, false, nil, resetTexCoords)
        return true
    end
end

function addon.SetBookPortrait(frame)
    frame:SetPortraitToAsset(addon.swordsIconPath)
    local portrait = frame:GetPortrait()
    local inset, shift = 4 / 128, 2 / 128
    portrait:SetTexCoord(inset + shift, 1 - inset + shift, inset, 1 - inset)
    local container = frame.PortraitContainer
    local backing = container:CreateTexture(nil, "BACKGROUND")
    backing:SetAllPoints(portrait)
    backing:SetColorTexture(0.02, 0.03, 0.055, 1)
    backing:AddMaskTexture(container.CircleMask)
end

local function SetPortraitRingArt(ring)
    if not addon.ApplyAtlas(ring, "Mode-Selection-Ring") then
        ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        ring:SetTexCoord(0, 0.68, 0, 0.68)
    end
end

local function MaskCircle(parent, icon)
    local mask = parent:CreateMaskTexture()
    mask:SetAllPoints(icon)
    if not addon.ApplyAtlas(mask, "CircleMask") then
        mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    end
    icon:AddMaskTexture(mask)
end

local function SetClassIcon(icon, class)
    local coords = CLASS_ICON_TCOORDS and class and CLASS_ICON_TCOORDS[class]
    if not coords then return end
    icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
    icon:SetTexCoord(unpack(coords))
    return true
end

addon.SetClassIcon = SetClassIcon

function addon.SetRaceIcon(icon, race, sex)
    if not race or (sex ~= 2 and sex ~= 3) or not GetRaceAtlas then return end
    local gender = sex == 3 and "female" or "male"
    return addon.ApplyAtlas(icon, GetRaceAtlas(race, gender, true), true)
        or addon.ApplyAtlas(icon, GetRaceAtlas(race, gender), true)
end

function addon.CreateRoundIcon(parent, size)
    size = size or 64
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size * 13 / 16, size * 13 / 16)
    MaskCircle(parent, icon)
    local ring = parent:CreateTexture(nil, "OVERLAY")
    ring:SetSize(size, size)
    icon:SetPoint("CENTER", ring)
    SetPortraitRingArt(ring)
    return icon, ring
end

local function SetRacePortrait(portrait, rival, id, size, mirrored, raceIcon)
    portrait:SetSize(size * 13 / 16, size * 13 / 16)
    local race, sex, class = rival.race, rival.sex, rival.class
    if not race then
        local knownRace, knownSex, knownClass = addon.RivalAppearance(id)
        race, sex, class = knownRace, knownSex, class or knownClass
    end
    if (raceIcon or addon.SetRaceIcon)(portrait, race, sex) then
        if mirrored then portrait:SetTexCoord(1, 0, 0, 1) end
        return
    end
    if not SetClassIcon(portrait, class) then
        portrait:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        -- The inventory icon includes a light bevel inside the texture.
        portrait:SetTexCoord(0.12, 0.88, 0.12, 0.88)
        portrait:SetSize(size * 11 / 16, size * 11 / 16)
    end
end

local portraitBadges = setmetatable({}, { __mode = "k" })
local snapPixelSize = PixelUtil and PixelUtil.GetNearestPixelSize

local function SizePortraitBadge(badge, size)
    -- A whole-pixel radius keeps the circle center on the same grid on either side.
    local diameter = snapPixelSize and 2 * snapPixelSize(size / 2, badge:GetEffectiveScale(), 1) or size
    badge:SetSize(diameter, diameter)
end

if snapPixelSize then
    local badgeLayout = CreateFrame("Frame")
    badgeLayout:RegisterEvent("UI_SCALE_CHANGED")
    badgeLayout:RegisterEvent("DISPLAY_SIZE_CHANGED")
    badgeLayout:SetScript("OnEvent", function()
        for badge, size in pairs(portraitBadges) do SizePortraitBadge(badge, size) end
    end)
end

local function CreatePortraitBadge(parent, rim, rightSide, size)
    local badge = CreateFrame("Frame", nil, parent)
    SizePortraitBadge(badge, size)
    if snapPixelSize then portraitBadges[badge] = size end
    badge:SetRoundLayoutToNearestPixel(true)
    local corner = rightSide and "BOTTOMRIGHT" or "BOTTOMLEFT"
    badge:SetPoint(corner, rim, corner)
    local circle = badge:CreateTexture(nil, "ARTWORK")
    circle:SetAllPoints(badge)
    circle:SetRoundLayoutToNearestPixel(true)
    circle:SetTexelSnappingBias(0)
    circle:SetSnapToPixelGrid(false)
    circle:SetTexture(addon.levelBadgePath)
    badge:Hide()
    return badge
end

local function CreateLevelBadge(parent, rim, rightSide)
    local badge = CreatePortraitBadge(parent, rim, rightSide, participantBadgeSize)
    local label = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local font, size, flags = label:GetFont()
    label:SetFont(font, size - 1, flags)
    label:SetTextColor(1, 1, 1)
    label:SetAllPoints(badge)
    label:SetRoundLayoutToNearestPixel(true)
    label:SetJustifyH("CENTER")
    label:SetJustifyV("MIDDLE")
    label:SetWordWrap(false)
    label:SetShadowOffset(0, 0)
    local skull = badge:CreateTexture(nil, "OVERLAY", nil, 1)
    skull:SetPoint("CENTER")
    skull:SetSize(14, 14)
    local atlas = addon.ApplyAtlas(skull, "ui-hud-nameplates-levelindicator-skull")
    if not atlas then skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull") end
    function badge:SetLevel(level)
        local numeric = type(level) == "number" and level > 0
        self:SetShown(numeric or level == -1)
        skull:SetShown(level == -1)
        label:SetText(numeric and level or "")
    end
    return badge
end

function addon.HideOwnedTooltip(button)
    local tooltip = GetAppropriateTooltip and GetAppropriateTooltip() or GameTooltip
    if tooltip:IsOwned(button) then tooltip:Hide() end
end

local function EnableMarkerTooltip(marker)
    marker:SetMouseMotionEnabled(true)
    marker:SetScript("OnEnter", function(self)
        if not self.tooltipText then return end
        local tooltip = GetAppropriateTooltip and GetAppropriateTooltip() or GameTooltip
        tooltip:SetOwner(self, "ANCHOR_TOP")
        tooltip:SetText(self.tooltipText)
        tooltip:Show()
    end)
    marker:SetScript("OnLeave", addon.HideOwnedTooltip)
    marker:SetScript("OnHide", addon.HideOwnedTooltip)
end

local function CreateClassBadge(parent, rim, rightSide, size)
    local badge = CreatePortraitBadge(parent, rim, rightSide, size)
    local icon = badge:CreateTexture(nil, "OVERLAY")
    icon:SetPoint("TOPLEFT", 3, -3)
    icon:SetPoint("BOTTOMRIGHT", -3, 3)
    icon:SetRoundLayoutToNearestPixel(true)
    MaskCircle(badge, icon)
    EnableMarkerTooltip(badge)
    function badge:SetClass(class, label)
        local shown = SetClassIcon(icon, class)
        self.tooltipText = shown and label and label ~= "" and label or nil
        self:SetShown(shown == true)
        self:SetMouseMotionEnabled(self.tooltipText ~= nil)
    end
    return badge
end

function addon.SetFramedMarkerTooltip(marker, text)
    if marker.tooltipText == text then return end
    if marker.tooltipText then addon.HideOwnedTooltip(marker) end
    marker.tooltipText = text
    if text and not marker.hasMarkerTooltip then
        EnableMarkerTooltip(marker)
        marker.hasMarkerTooltip = true
    end
    marker:SetMouseMotionEnabled(text ~= nil)
end

function addon.CreateMarker(parent, size, texture, tooltipText, glyph, withBackground)
    local marker = CreateFrame("Frame", nil, parent)
    marker:SetSize(size, size)
    if withBackground ~= false then
        local rim = marker:CreateTexture(nil, "BACKGROUND")
        rim:SetAllPoints()
        if not addon.ApplyAtlas(rim, "UI-HUD-UnitFrame-SmallCircle") then rim:SetTexture(addon.levelBadgePath) end
        if texture == addon.smallSkullIconPath then rim:SetVertexColor(1, 0.68, 0.64) end
    end
    if not texture then
        local mark = marker:CreateFontString(nil, "OVERLAY", size >= 24 and "GameFontNormalLarge" or "GameFontNormal")
        mark:SetPoint("CENTER")
        mark:SetText(glyph or "?")
    else
        local icon = marker:CreateTexture(nil, "OVERLAY", nil, 1)
        local iconSize = size * (texture == addon.defeatShieldPath and 0.95 or 0.7)
        icon:SetSize(iconSize, iconSize)
        icon:SetPoint("CENTER")
        icon:SetTexture(texture)
        if texture == addon.swordsIconPath then
            local inset = addon.smallSwordsInset / 128
            icon:SetTexCoord(inset, 1 - inset, inset, 1 - inset)
        end
    end
    if tooltipText then addon.SetFramedMarkerTooltip(marker, tooltipText) end
    return marker
end

function addon.FormatRivalCounters(winCount, lossCount, hideZero, iconOffsetY, showZero, firstIcon)
    winCount, lossCount = winCount or 0, lossCount or 0
    if not showZero and winCount == 0 and lossCount == 0 then return end
    iconOffsetY = iconOffsetY or 1
    local wins, losses
    if showZero or not hideZero or winCount > 0 then
        if firstIcon then
            wins = ("|T%s:14:14:0:%d|t %d"):format(firstIcon, iconOffsetY, winCount)
        else
            local inset, edge = addon.smallSwordsInset, 128 - addon.smallSwordsInset
            wins = ("|T%s:14:14:0:%d:128:128:%d:%d:%d:%d|t %d"):format(
                addon.swordsIconPath, iconOffsetY, inset, edge, inset, edge, winCount)
        end
    end
    if showZero or not hideZero or lossCount > 0 then
        losses = ("|T%s:14:14:0:%d|t %d"):format(addon.smallSkullIconPath, iconOffsetY, lossCount)
    end
    if wins and losses then return wins .. "   " .. losses end
    return wins or losses
end

function addon.CreateParticipantPortrait(parent, options)
    options = options or {}
    local size = addon.participantPortraitSize
    local opposing = options.opposing
    local portrait, rim = addon.CreateRoundIcon(parent, size)
    if options.highlightRim then
        local highlight = parent:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints(rim)
        SetPortraitRingArt(highlight)
        highlight:SetBlendMode("ADD")
        highlight:SetAlpha(0.45)
        parent:SetHighlightTexture(highlight)
    end
    local level = CreateLevelBadge(parent, rim, opposing)
    local classBadge = options.showClass and CreateClassBadge(parent, rim, not opposing, participantBadgeSize)
    local death
    if options.showCasualty then
        death = addon.CreateMarker(parent, 20, addon.smallSkullIconPath, L.portraitDeath)
        death:SetPoint("CENTER", rim, opposing and "TOPLEFT" or "TOPRIGHT", opposing and 10 or -10, -10)
        death:Hide()
    end

    local component = { rim = rim, death = death, classBadge = classBadge }
    function component:SetParticipant(appearance, id, playerLevel, died, revived)
        if options.livePlayerFallback and (not appearance.race or not appearance.sex) and SetPortraitTexture then
            portrait:SetSize(size * 13 / 16, size * 13 / 16)
            SetPortraitTexture(portrait, "player", true)
            portrait:SetTexCoord(0, 1, 0, 1)
        else
            SetRacePortrait(portrait, appearance, id, size, opposing, options.raceIcon)
        end
        level:SetLevel(playerLevel)
        local class = appearance.class
        if classBadge then
            if not class and id then
                local _, _, knownClass = addon.RivalAppearance(id)
                class = knownClass
            end
            local classes = appearance.sex == 3 and LOCALIZED_CLASS_NAMES_FEMALE or LOCALIZED_CLASS_NAMES_MALE
            classBadge:SetClass(class, classes and classes[class] or appearance.classLabel)
        end
        if death then
            death:SetShown(died == true)
            local down = died == true and not revived
            portrait:SetDesaturated(down)
            local shade = down and 0.78 or 1
            portrait:SetVertexColor(shade, shade, shade)
        end
        return class
    end
    return component
end
