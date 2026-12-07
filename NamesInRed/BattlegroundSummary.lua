local _, addon = ...
local L, Read = addon.L, addon.SafeRead
local version = 2
local rewardFields = { honorKills = "honorableKills", honorPoints = "honorGained" }

-- The stable order follows the native legacy Battlemaster list IDs.
-- Reputation IDs are the ordinary PvP factions for that side.
local catalog = {
    { map = 30, list = 1, art = "AlteracValley", label = "battlegroundAlterac", Alliance = 730, Horde = 729,
        tint = { 0.60, 0.79, 0.92 }, trim = "INV_Misc_Gem_Crystal_02" },
    { map = 489, list = 2, art = "WarsongGulch", label = "battlegroundWarsong", Alliance = 890, Horde = 889,
        tint = { 0.37, 0.74, 0.42 }, trim = "INV_Misc_Herb_03" },
    { map = 529, list = 3, art = "ArathiBasin", label = "battlegroundArathi", Alliance = 509, Horde = 510,
        tint = { 0.84, 0.55, 0.26 }, trim = "INV_BannerPVP_03" },
    { map = 566, list = 7, art = "EyeOfTheStorm", label = "battlegroundEye",
        tint = { 0.63, 0.49, 0.91 }, trim = "INV_Misc_Gem_Pearl_03" },
    { map = 607, list = 9, art = "StrandOfTheAncients", label = "battlegroundStrand",
        tint = { 0.74, 0.68, 0.40 }, trim = "INV_Misc_StoneTablet_01" },
    { map = 628, list = 30, art = "IsleOfConquest", label = "battlegroundIsle",
        tint = { 0.84, 0.44, 0.28 }, trim = "INV_Misc_Bomb_04" },
    { map = 726, list = 108, art = "TwinPeaks", label = "battlegroundTwinPeaks",
        tint = { 0.43, 0.73, 0.68 }, trim = "INV_Feather_02" },
    { map = 761, list = 120, art = "Gilneas", label = "battlegroundGilneas",
        tint = { 0.46, 0.60, 0.77 }, trim = "INV_Misc_Lantern_01" },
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
        rows[index] = { map = item.map, totals = cache.maps[item.map], reputation = cache.reputation[item.map] }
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

local function SummaryLabel(parent, font, width, x, y)
    local label = parent:CreateFontString(nil, "OVERLAY", font)
    label:SetPoint("TOP", parent, "TOP", x, y)
    label:SetWidth(width)
    label:SetJustifyH("CENTER")
    label:SetWordWrap(true)
    label:SetMaxLines(2)
    return label
end

local function CoverageMetric(parent, title, field, known, width, height, x, y, icon, salient)
    local cell = CreateFrame("Frame", nil, parent)
    cell:SetPoint("TOP", parent, "TOP", x, y)
    cell:SetSize(width, height)
    cell:SetMouseMotionEnabled(true)
    if icon then
        local marker = addon.CreateMarker(cell, 47, icon, nil, nil, false)
        marker:SetPoint("TOP")
    end
    if field ~= "battles" then
        SummaryLabel(cell, "GameFontNormalSmall", width, 0, icon and -47 or 0):SetText(title)
    end
    local value = cell:CreateFontString(nil, "OVERLAY", salient and "GameFontHighlightLarge" or "GameFontHighlight")
    value:SetPoint("BOTTOM", 0, 0)
    cell:SetScript("OnEnter", function(self)
        local tip = GetAppropriateTooltip and GetAppropriateTooltip() or GameTooltip
        local row = parent.entry.totals
        local count = row and row.battles or 0
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(title)
        tip:AddLine(L.battlegroundSummaryCoverage:format(row and (known and row[known] or row.battles) or 0, count),
            1, 1, 1, true)
        tip:Show()
    end)
    cell:SetScript("OnLeave", addon.HideOwnedTooltip)
    cell:SetScript("OnHide", addon.HideOwnedTooltip)
    return function(row)
        local amount = row and row[field] or 0
        local available = known == "outcomes" or not known or not row or row[known] > 0
        local text = available and (BreakUpLargeNumbers or tostring)(amount) or "-"
        value:SetText(field == "battles" and L.statValue:format(title, amount) or text)
    end
end

local function ProgressTrack(card, width)
    local track = CreateFrame("Frame", nil, card)
    track:SetPoint("TOP", 0, -166)
    track:SetSize(width, 24)
    track:SetMouseMotionEnabled(true)
    local rail = track:CreateTexture(nil, "BACKGROUND")
    rail:SetPoint("TOPLEFT", 11, -5)
    rail:SetPoint("BOTTOMRIGHT", -11, 5)
    local inner = track:CreateTexture(nil, "BORDER")
    inner:SetPoint("TOPLEFT", rail, "TOPLEFT", 1, -1)
    inner:SetPoint("BOTTOMRIGHT", rail, "BOTTOMRIGHT", -1, 1)
    inner:SetColorTexture(0.06, 0.055, 0.05, 0.94)
    local fill = track:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("LEFT", inner)
    fill:SetHeight(12)
    fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    local left, right = track:CreateTexture(nil, "OVERLAY"), track:CreateTexture(nil, "OVERLAY")
    left:SetPoint("LEFT")
    right:SetPoint("RIGHT")
    for _, cap in ipairs({ left, right }) do
        cap:SetSize(22, 22)
        cap:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    track:SetScript("OnEnter", function(self)
        local tip = GetAppropriateTooltip and GetAppropriateTooltip() or GameTooltip
        local snapshot = card.entry.reputation
        local standing = snapshot and snapshot.standing
        local _, amount, span = Progress(snapshot)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(snapshot and snapshot.name or L.battlegroundReputation)
        if standing then tip:AddLine(StandingText(standing), 1, 1, 1, true) end
        if span then
            local format = BreakUpLargeNumbers or tostring
            tip:AddLine(("%s / %s"):format(format(amount), format(span)), 1, 1, 1, true)
        elseif standing ~= 8 then
            tip:AddLine(maps[card.entry.map].Alliance and L.overviewUnavailable or L.battlegroundNoReputation, 1, 1, 1, true)
        end
        tip:Show()
    end)
    track:SetScript("OnLeave", addon.HideOwnedTooltip)
    track:SetScript("OnHide", addon.HideOwnedTooltip)
    return function(item, percent)
        addon.HideOwnedTooltip(track)
        local r, g, b = unpack(item.tint)
        rail:SetColorTexture(r * 0.66, g * 0.66, b * 0.66, 0.95)
        fill:SetVertexColor(r, g, b)
        fill:SetShown(percent ~= nil and percent > 0)
        if percent and percent > 0 then
            fill:SetWidth((width - 24) * percent)
            fill:SetTexCoord(0, percent, 0, 1)
        end
        for _, cap in ipairs({ left, right }) do cap:SetTexture("Interface\\Icons\\" .. item.trim) end
    end
end

addon.battlegroundSummaryCardHeight = 248

function addon.CreateBattlegroundSummaryCard(parent, width, openHistory)
    local card = addon.CreateJournalCard(parent, width, addon.battlegroundSummaryCardHeight)
    local image = card:CreateTexture(nil, "BACKGROUND")
    image:SetPoint("TOPLEFT", 3, -3)
    image:SetPoint("BOTTOMRIGHT", -3, 3)
    image:SetAlpha(0.34)
    local shade = card:CreateTexture(nil, "ARTWORK", nil, -1)
    shade:SetPoint("TOPLEFT", 3, -3)
    shade:SetPoint("TOPRIGHT", -3, -3)
    shade:SetHeight(62)
    shade:SetColorTexture(0.04, 0.035, 0.027, 0.72)
    local title = SummaryLabel(card, "GameFontNormalLarge", width - 24, 0, -10)
    local layout = {
        battles = CoverageMetric(card, L.rivalBattlesTab, "battles", nil, 126, 17, 0, -43),
        wins = CoverageMetric(card, L.wins, "wins", "outcomes", 77, 80, -width * 0.30, -66, addon.swordsIconPath, true),
        losses = CoverageMetric(card, L.losses, "losses", "outcomes", 77, 80, width * 0.30, -66, addon.defeatShieldPath, true),
        honorKills = CoverageMetric(card, L.honorableKills, "honorKills", "honorKillsKnown", width / 2 - 20, 39,
            -width / 4, -203),
        honor = CoverageMetric(card, L.honor, "honorPoints", "honorPointsKnown", width / 2 - 20, 39, width / 4, -203),
    }
    local icon, ring = addon.CreateRoundIcon(card, 76)
    ring:SetPoint("TOP", 0, -61)
    local rank = SummaryLabel(card, "GameFontNormal", width * 0.58, 0, -139)
    local setTrack = ProgressTrack(card, width * 0.62)
    addon.CreateJournalDivider(card, -197)
    card:EnableMouse(true)
    card:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" and self.entry then openHistory(self.entry.map) end
    end)
    function card:SetSummary(entry)
        self.entry = entry
        self:SetShown(entry ~= nil)
        if not entry then return end
        local item, snapshot = maps[entry.map], entry.reputation
        local standing = snapshot and snapshot.standing
        title:SetText(addon.BattlegroundSummaryName(entry))
        if image:SetTexture("Interface\\PVPFrame\\PvpBg-" .. item.art) == false then
            image:SetTexture(addon.battlefieldArtPath)
        end
        image:SetTexCoord(0.02, 0.98, 0.09, 0.87)
        icon:SetShown(standing ~= nil)
        if standing then icon:SetTexture(("Interface\\Icons\\Achievement_Reputation_%02d"):format(standing)) end
        ring:SetVertexColor(unpack(item.tint))
        ring:SetAlpha(standing and 1 or 0.4)
        rank:SetText(standing and StandingText(standing)
            or (item.Alliance and L.overviewUnavailable or L.battlegroundNoReputation))
        setTrack(item, Progress(snapshot))
        for _, update in pairs(layout) do update(entry.totals) end
    end
    return card
end
