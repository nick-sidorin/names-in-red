local _, addon = ...
local L, Read = addon.L, addon.SafeRead
local version = 2
local previewStanding
local rewardFields = { honorKills = "honorableKills", honorPoints = "honorGained" }

-- Forever unlock order is independent of the character's queue eligibility.
local catalog = {
    { map = 489, list = 2, art = "Warsong", label = "battlegroundWarsong", tab = "battlegroundWarsongTab", Alliance = 890, Horde = 889,
        tint = { 0.37, 0.74, 0.42 } },
    { map = 529, list = 3, art = "Arathi", label = "battlegroundArathi", tab = "battlegroundArathiTab", Alliance = 509, Horde = 510,
        tint = { 0.84, 0.55, 0.26 } },
    { map = 2997, list = 1157, art = "Darkspear", label = "battlegroundDarkspear", tab = "battlegroundDarkspearTab", Alliance = 2799, Horde = 2798,
        tint = { 0.61, 0.68, 0.53 } },
    { map = 30, list = 1, art = "Alterac", label = "battlegroundAlterac", tab = "battlegroundAlteracTab", Alliance = 730, Horde = 729,
        tint = { 0.60, 0.79, 0.92 } },
}
local maps, nativeNames = {}, {}
for _, item in ipairs(catalog) do maps[item.map] = item end

local function Accessible(value)
    return type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function ReadMapNames()
    local count = Read(GetNumBattlegroundTypes)
    if type(count) ~= "number" or count < 0 or count > 1000 then return end
    for index = 1, count do
        local info = Read(C_PvP and C_PvP.GetBattlegroundInfo, index)
        if Accessible(info) then
            local map = maps[addon.Readable(info.mapID)]
            if map and addon.Readable(info.battlegroundID) == map.list and addon.Readable(info.isRandom) ~= true then
                local name = addon.Readable(info.name)
                if type(name) == "string" and name ~= "" then nativeNames[map.map] = name end
            end
        end
    end
end

local function Number(value)
    value = addon.Readable(value)
    if type(value) == "number" and value > -math.huge and value < math.huge then return value end
end

local function ReadReputation(item, side)
    local id = item[side]
    if not id then return end
    local snapshot = { factionID = id }
    local info = Read(C_Reputation and C_Reputation.GetFactionDataByID, id)
    if not Accessible(info) or addon.Readable(info.factionID) ~= id then return snapshot end
    local name, standing = addon.Readable(info.name), Number(info.reaction)
    if type(name) == "string" then snapshot.name = name end
    if not standing or standing < 1 or standing > 8 or standing ~= math.floor(standing) then return snapshot end
    snapshot.standing = standing
    snapshot.current = Number(info.currentStanding)
    snapshot.minimum = Number(info.currentReactionThreshold)
    snapshot.maximum = Number(info.nextReactionThreshold)
    return snapshot
end

local function SampleReputation(cache)
    local side = addon.PlayerFaction()
    local reputation = {}
    if side == "Alliance" or side == "Horde" then
        for _, item in ipairs(catalog) do reputation[item.map] = ReadReputation(item, side) end
    end
    cache.reputation = reputation
end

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
    SampleReputation(cache)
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
    if cache and cache.version == version then
        Update(cache, key, match)
        SampleReputation(cache)
    else
        addon.RebuildBattlegroundSummary(db)
    end
end

function addon.BattlegroundSummaryName(row)
    local item = row and maps[row.map]
    if item then return nativeNames[item.map] or L[item.label] end
    return row and row.name or L.battlegroundJournal
end

function addon.BattlegroundSummaryRows(db)
    local rows, cache = {}, addon.BattlegroundSummary(db)
    for index, item in ipairs(catalog) do
        rows[index] = { map = item.map, tab = L[item.tab], totals = cache.maps[item.map],
            reputation = cache.reputation[item.map] }
    end
    return rows
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("UPDATE_FACTION")
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then ReadMapNames() end
    if not addon.db then return end
    SampleReputation(addon.BattlegroundSummary(addon.db))
    if addon.RefreshBattlegroundSummary then addon.RefreshBattlegroundSummary() end
end)

function addon.SetBattlegroundReputationDebug(level)
    previewStanding = level and level > 0 and level + 3 or nil
    if addon.RefreshBattlegroundSummary then addon.RefreshBattlegroundSummary() end
end

local function StandingText(standing)
    if not standing then return L.overviewUnavailable end
    local key = "FACTION_STANDING_LABEL" .. standing
    return Read(GetText, key, Read(UnitSex, "player")) or _G[key] or tostring(standing)
end

local function Progress(snapshot)
    if not snapshot or not snapshot.standing then return end
    if snapshot.standing == 8 then return 1 end
    local current, low, high = snapshot.current, snapshot.minimum, snapshot.maximum
    if current and low and high and high > low then
        local span = high - low
        local amount = math.max(0, math.min(span, current - low))
        return amount / span, amount, span
    end
end

local function PresentedReputation(item, snapshot)
    local side = addon.OverviewDebugFaction()
    local gallery = addon.gallery
    local preview = gallery and gallery.reputation[item.map]
    if preview then
        local standing = previewStanding or preview.standing
        local percent = previewStanding and (standing == 8 and 100 or 50) or preview.progress
        return { factionID = item[side or gallery.faction], standing = standing }, percent
    end
    local factionID = side and item[side]
    if factionID and (not snapshot or snapshot.factionID ~= factionID) then
        snapshot = ReadReputation(item, side)
    end
    local standing = previewStanding
    if not standing and factionID and Progress(snapshot) == nil then
        standing = snapshot and snapshot.standing or 4
    end
    if not standing then return snapshot end
    -- The preview record belongs to the card. Leave the persisted snapshot intact.
    return {
        factionID = factionID or (snapshot and snapshot.factionID) or item[addon.PlayerFaction()],
        name = snapshot and snapshot.name,
        standing = standing,
    }, standing == 8 and 100 or 50
end

-- Slots use visible artwork pixels. Positions give horizontal center and
-- vertical top, except the fill opening, which gives its top-left corner.
local draftArt = {
    width = 500, height = 350, canvas = 512,
    title = { 250, 17, 404, 38 }, emblem = { 250, 79, 74, 74 }, standing = { 250, 169, 280, 34 },
    rail = { 250, 209, 296, 38 }, fill = { 110, 220, 280, 16 },
    wins = { 94, 75, 110, 100 }, losses = { 406, 75, 110, 100 },
    honorPoints = { 92, 264, 134, 60 }, battles = { 250, 264, 134, 60 }, honorKills = { 408, 264, 134, 60 },
}
-- Illustrated underlays are authored against this shared Warsong geometry.
local illustratedArt = { __index = {
    width = 1448, height = 1086, canvas = 2048, preserveAspect = true, singleLineTitle = true,
    titleFont = "GameFontNormal", titleScale = 1.25, standingFont = "GameFontNormalLarge2",
    title = { 724, 62, 644, 50 }, emblem = { 724, 233, 240, 240 }, standing = { 724, 522, 600, 78 },
    emblemMask = "WarsongMedallionMask.tga", fallbackEmblem = { 724, 254, 198, 198 },
    rail = { 723, 630, 754, 80 }, fill = { 346, 647, 754, 46 }, illustratedFill = true,
    wins = { 410, 278, 316, 200 }, losses = { 1038, 278, 316, 200 },
    honorPoints = { 272, 863, 372, 112 }, battles = { 718, 863, 372, 112 }, honorKills = { 1164, 863, 372, 112 },
    metric = {
        labelFont = "GameFontNormal", valueFont = "GameFontHighlightHuge", outcomeFont = "GameFontHighlightHuge2",
        iconSize = 52, labelHeight = 24, iconLabelHeight = 24, valueHeight = 30, iconValueHeight = 32,
    },
} }
local layouts = {
    Warsong = setmetatable({ reputationArt = { [890] = "Silverwing", [889] = "WarsongOutriders" } }, illustratedArt),
    Arathi = setmetatable({
        reputationArt = { [509] = "Arathor", [510] = "Defilers" },
        fillArt = "BattlegroundArathiFill.tga",
    }, illustratedArt),
    Darkspear = setmetatable({
        reputationArt = { [2799] = "Theramore", [2798] = "DarkspearRaiders" },
        emblemSize = 264, emblemMask = "BattlegroundDarkspearMedallionMask.tga",
        fillArt = "BattlegroundDarkspearFill.tga",
    }, illustratedArt),
    Alterac = setmetatable({
        reputationArt = { [730] = "Stormpike", [729] = "Frostwolf" },
        emblemSize = 264, emblemMask = "BattlegroundAlteracMedallionMask.tga",
        fillArt = "BattlegroundAlteracFill.tga",
    }, illustratedArt),
}
local draftMetric = {
    labelFont = "GameFontNormalSmall", valueFont = "GameFontHighlight", outcomeFont = "GameFontHighlightLarge",
    iconSize = 46, labelHeight = 31, iconLabelHeight = 26, valueHeight = 29, iconValueHeight = 26,
}
local artPath = "Interface\\AddOns\\NamesInRed\\Art\\"

local function SummaryLabel(parent, font, width, height)
    local label = parent:CreateFontString(nil, "OVERLAY", font)
    label:SetSize(width, height)
    label:SetJustifyH("CENTER")
    label:SetWordWrap(true)
    label:SetMaxLines(2)
    label:SetShadowColor(0, 0, 0, 1)
    label:SetShadowOffset(1, -1)
    return label
end

local function SummaryMetric(parent, title, field, known, width, scale, style, icon)
    local cell = CreateFrame("Frame", nil, parent)
    local labelTop = 0
    if icon then
        local marker = addon.CreateMarker(cell, style.iconSize * scale, icon, nil, nil, false)
        marker:SetPoint("TOP")
        labelTop = style.iconSize
    end
    local label = SummaryLabel(cell, style.labelFont, width, (icon and style.iconLabelHeight or style.labelHeight) * scale)
    label:SetPoint("TOP", 0, -labelTop * scale)
    label:SetText(title)
    local font = icon and style.outcomeFont or style.valueFont
    local value = SummaryLabel(cell, font, width, (icon and style.iconValueHeight or style.valueHeight) * scale)
    value:SetPoint("TOP", label, "BOTTOM")
    value:SetWordWrap(false)
    return cell, function(row)
        local amount = row and row[field] or 0
        local available = known == "outcomes" or not known or not row or row[known] > 0
        local text = available and (BreakUpLargeNumbers or tostring)(amount) or "-"
        value:SetFontObject(font)
        value:SetText(text)
        if value:GetUnboundedStringWidth() > width then value:SetFontObject("GameFontHighlightSmall") end
    end
end

local function ProgressTrack(card, Place, scaleX, scaleY, tint, hasArt, layout)
    local track = CreateFrame("Frame", nil, card)
    Place(track, layout.rail)
    track:SetMouseMotionEnabled(true)
    local openingX, openingY, openingWidth, openingHeight = unpack(layout.fill)
    if not hasArt then
        local rail = track:CreateTexture(nil, "BACKGROUND")
        Place(rail, { openingX + openingWidth / 2, openingY, openingWidth, openingHeight })
        rail:SetColorTexture(0.13, 0.13, 0.12, 1)
    end
    local fill = track:CreateTexture(nil, "ARTWORK")
    local width, height = openingWidth * scaleX, openingHeight * scaleY
    fill:SetPoint("TOPLEFT", card, "TOPLEFT", openingX * scaleX, -openingY * scaleY)
    fill:SetHeight(height)
    local mask, setGlint
    if layout.illustratedFill then
        local reveal = track:CreateMaskTexture()
        local fillPath = artPath .. (layout.fillArt or "BattlegroundWarsongFill.tga")
        if reveal:SetTexture(artPath .. "AllianceProgressMask.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            and fill:SetTexture(fillPath) then
            mask = reveal
            mask:SetSize(width + 2 * height, height)
            fill:SetWidth(width)
            fill:AddMaskTexture(mask)
            fill:SetSnapToPixelGrid(false)
            fill:SetTexelSnappingBias(0)
            setGlint = addon.CreateProgressGlint(track, fill, fillPath, 36 * scaleX, height, {
                path = artPath .. "BattlegroundWarsongGlint.tga", blendMode = "ADD",
            })
        end
    end
    if not mask then
        fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        fill:SetVertexColor(unpack(tint))
    end
    track:SetScript("OnEnter", function(self)
        local tip = GetAppropriateTooltip and GetAppropriateTooltip() or GameTooltip
        local snapshot = card.reputation
        local standing = snapshot and snapshot.standing
        local _, amount, span = Progress(snapshot)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(snapshot and snapshot.name or L.battlegroundReputation)
        if standing then tip:AddLine(StandingText(standing), 1, 1, 1, true) end
        if card.testProgress then
            tip:AddLine(L.overviewTestProgress:format(card.testProgress), 1, 1, 1, true)
        elseif span then
            local format = BreakUpLargeNumbers or tostring
            tip:AddLine(("%s / %s"):format(format(amount), format(span)), 1, 1, 1, true)
        elseif standing ~= 8 then
            tip:AddLine(L.overviewUnavailable, 1, 1, 1, true)
        end
        tip:Show()
    end)
    track:SetScript("OnLeave", addon.HideOwnedTooltip)
    track:SetScript("OnHide", addon.HideOwnedTooltip)
    return function(percent)
        addon.HideOwnedTooltip(track)
        local visible = percent ~= nil and percent > 0
        fill:SetShown(visible)
        local edge = visible and width * percent
        if setGlint then setGlint(edge) end
        if visible then
            if mask then
                -- Reveal the fixed artwork; at full progress the baked aperture supplies the end cap.
                mask:SetPoint("TOPRIGHT", fill, "TOPLEFT", edge + (percent == 1 and height or 0), 0)
            else
                fill:SetWidth(edge)
                fill:SetTexCoord(0, percent, 0, 1)
            end
        end
    end
end

function addon.CreateBattlegroundSummaryCard(parent, map)
    local item = maps[map]
    local layout = layouts[item.art] or draftArt
    -- Use native font sizes on the illustrated card and retain the draft proportions.
    local pageScale = parent:GetWidth() / (layout.metric and 800 or 400)
    local width, height = parent:GetWidth() / pageScale, parent:GetHeight() / pageScale
    local scaleX, scaleY = width / layout.width, height / layout.height
    if layout.preserveAspect then
        local scale = math.min(scaleX, scaleY)
        scaleX, scaleY = scale, scale
    end
    local artWidth, artHeight = layout.width * scaleX, layout.height * scaleY
    local card = CreateFrame("Frame", nil, parent)
    card:SetAllPoints(parent)
    local art = CreateFrame("Frame", nil, card)
    art:SetSize(artWidth, artHeight)
    art:SetScale(pageScale)
    art:SetPoint("CENTER", card, "CENTER")
    local function Place(region, slot)
        local x, y, w, h = unpack(slot)
        region:SetSize(w * scaleX, h * scaleY)
        region:SetPoint("TOP", art, "TOPLEFT", x * scaleX, -y * scaleY)
    end

    local image = art:CreateTexture(nil, "BACKGROUND")
    image:SetAllPoints(art)
    local hasArt = image:SetTexture(artPath .. "Battleground" .. item.art .. ".tga")
    if hasArt then
        image:SetTexCoord(0, layout.width / layout.canvas, 0, layout.height / layout.canvas)
    else
        image:SetColorTexture(0.08, 0.08, 0.075, 1)
    end

    local titleFont = layout.titleFont or "GameFontNormalLarge"
    local title = SummaryLabel(art, titleFont, 0, 0)
    Place(title, layout.title)
    local titleFile, titleSize, titleFlags
    if layout.singleLineTitle then
        title:SetWordWrap(false)
        title:SetMaxLines(1)
        local file, baseSize, flags = title:GetFont()
        titleFile, titleSize, titleFlags = file, baseSize * layout.titleScale, flags
    end
    local icon = art:CreateTexture(nil, "ARTWORK")
    local emblemSlot = layout.emblem
    if layout.emblemSize then
        local x, y, _, height = unpack(emblemSlot)
        local size = layout.emblemSize
        emblemSlot = { x, y + (height - size) / 2, size, size }
    end
    Place(icon, emblemSlot)
    if layout.emblemMask then
        local mask = art:CreateMaskTexture()
        if mask:SetTexture(artPath .. layout.emblemMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") then
            mask:SetAllPoints(icon)
            icon:AddMaskTexture(mask)
        else
            -- The smaller inset keeps the two gold points clear if the mask fails to load.
            Place(icon, layout.fallbackEmblem)
        end
    else
        addon.MaskRoundIcon(art, icon)
    end
    local rank = SummaryLabel(art, layout.standingFont or "GameFontNormal", 0, 0)
    Place(rank, layout.standing)
    local setTrack = ProgressTrack(art, Place, scaleX, scaleY, item.tint, hasArt, layout)
    local metricScale = layout.metric and 1 or width / draftArt.width

    local updates = {}
    local function Metric(label, field, known, marker)
        local slot = layout[field]
        local cell, update = SummaryMetric(art, label, field, known, slot[3] * scaleX, metricScale, layout.metric or draftMetric, marker)
        Place(cell, slot)
        updates[#updates + 1] = update
    end
    Metric(L.wins, "wins", "outcomes", addon.swordsIconPath)
    Metric(L.losses, "losses", "outcomes", addon.defeatShieldPath)
    Metric(L.honor, "honorPoints", "honorPointsKnown")
    Metric(L.overviewTotal, "battles")
    Metric(L.honorableKills, "honorKills", "honorKillsKnown")

    function card:SetSummary(entry)
        local snapshot, testProgress = PresentedReputation(item, entry.reputation)
        art.reputation, art.testProgress = snapshot, testProgress
        local standing = snapshot and snapshot.standing
        title:SetText(addon.BattlegroundSummaryName(entry))
        if layout.singleLineTitle then
            local width = title:GetWidth()
            -- GetFont on the live string would return the last explicitly fitted size.
            title:SetFont(titleFile, titleSize, titleFlags)
            local textWidth = math.max(1, title:GetUnboundedStringWidth())
            local fittedSize = math.min(layout.title[4] * scaleY, titleSize * width / textWidth)
            if fittedSize < titleSize then title:SetFont(titleFile, math.max(8, math.floor(fittedSize)), titleFlags) end
        end
        local emblem
        if standing then
            if layout.reputationArt then
                local family = layout.reputationArt[snapshot.factionID]
                if family and standing >= 4 and standing <= 8 then
                    emblem = (artPath .. "%sReputation%d.tga"):format(family, standing)
                end
            else
                emblem = ("Interface\\Icons\\Achievement_Reputation_%02d"):format(standing)
            end
        end
        icon:SetShown(emblem ~= nil and icon:SetTexture(emblem) == true)
        rank:SetText(StandingText(standing))
        setTrack(testProgress and testProgress / 100 or Progress(snapshot))
        for _, update in ipairs(updates) do update(entry.totals) end
    end
    return card
end
