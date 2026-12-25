local addon, callback, locale = { db = { version = 1, rivals = {} } }, nil, "enUS"
SlashCmdList = {}
local pixelFactor, dividerScale = 0.8, 0.7
local displayHandlers, bookLogin = {}
PixelUtil = {
    GetPixelToUIUnitFactor = function() return pixelFactor end,
    GetNearestPixelSize = function(size, scale, minimum)
        return math.max(minimum, math.floor(size * scale / pixelFactor + 0.5)) * pixelFactor / scale
    end,
}
local function DisplayChanged()
    for _, handler in ipairs(displayHandlers) do handler() end
end
function GetLocale() return locale end
function CreateFrame()
    local layoutFrame, playerLogin
    return {
        RegisterEvent = function(_, event)
            if event == "UI_SCALE_CHANGED" then layoutFrame = true end
            if event == "PLAYER_LOGIN" then playerLogin = true end
        end,
        SetScript = function(_, _, handler)
            if layoutFrame then displayHandlers[#displayHandlers + 1] = handler end
            if playerLogin then bookLogin = handler end
        end,
    }
end

local tooltipLines, tooltipWrap = {}, {}
GameTooltip = {
    IsOwned = function(self, owner) return self.owner == owner end,
    SetOwner = function(self, owner, anchor) self.owner, self.anchor = owner, anchor end,
    SetText = function(self, title, _, _, _, _, wrap) self.title, self.titleWrap = title, wrap end,
    Show = function(self) self.shown = true end,
    Hide = function(self) self.shown, self.owner = false, nil end,
    AddLine = function(_, text, _, _, _, wrap)
        assert(type(text) == "string" and text ~= "")
        table.insert(tooltipLines, text)
        tooltipWrap[#tooltipLines] = wrap
    end,
}
Enum = { TooltipDataType = { Unit = 2 } }
TooltipDataProcessor = {
    AddTooltipPostCall = function(kind, handler)
        assert(kind == Enum.TooltipDataType.Unit)
        callback = handler
    end,
}

local LoadLocale = assert(loadfile("NamesInRed/Locale.lua"))
local function FormatArguments(text)
    local args, cursor = {}, 1
    while true do
        local start = text:find("%", cursor, true)
        if not start then return table.concat(args) end
        if text:sub(start + 1, start + 1) == "%" then
            cursor = start + 2
        else
            local kind, finish = text:sub(start):match("^%%[-+ #0]*%d*%.?%d*([cdiouxXeEfgGqs])()")
            assert(kind, "Invalid format specifier in " .. text)
            args[#args + 1], cursor = kind, start + finish - 1
        end
    end
end

LoadLocale("NamesInRed", addon)
local english = addon.L
assert(english.personalScore == "Skirmish statistics:" and english.rivalBattlegroundStats == "Battleground statistics:")
assert(english.rivalWinsHint == "Times you defeated this opponent in open-world skirmishes, alone or with allies.")
assert(english.rivalLossesHint == "Times this opponent defeated you in open-world skirmishes, alone or with allies.")
local tocFile = assert(io.open("NamesInRed/NamesInRed.toc"))
local toc = tocFile:read("*a")
tocFile:close()
assert(toc:match("## Notes: [^\r\n]+"))
local spanish
for _, supported in ipairs({
    "enUS", "enGB", "ruRU", "deDE", "frFR", "esES", "esMX", "itIT", "ptBR", "koKR", "zhCN", "zhTW",
}) do
    locale = supported
    LoadLocale("NamesInRed", addon)
    assert(addon.title == "Names in Red")
    for key, default in pairs(english) do
        local translated = rawget(addon.L, key)
        assert(type(translated) == "string" and translated ~= "", supported .. " missing " .. key)
        assert(FormatArguments(translated) == FormatArguments(default), supported .. " format mismatch for " .. key)
    end
    for key in pairs(addon.L) do assert(english[key], "Unknown translation key " .. key) end
    assert(addon.L.deleteConfirm:format("Rival"):find("Rival", 1, true))
    assert(addon.L.finishingBlow:format("Rival"):find("Rival", 1, true))
    local _, lineBreaks = addon.L.minimapHint:gsub("\n", "")
    assert(lineBreaks == 2)
    if supported == "enUS" or supported == "enGB" then
        assert(addon.L.recentView == english.recentView)
    else
        assert(toc:match("## Notes%-" .. supported .. ": [^\r\n]+"), supported .. " missing AddOns description")
        assert(addon.L.recentView ~= english.recentView)
    end
    if supported == "esES" then spanish = addon.L.recentView end
    if supported == "esMX" then assert(addon.L.recentView == spanish) end
    for _, key in ipairs({ "rivalBattlesTab", "noRivalBattles", "rivalBattleTeamResult", "rivalBattleTotals",
        "rivalBattlePersonalScore", "rivalRecordedHint", "rivalBGMatchesHint", "rivalBGUnassigned" }) do
        assert(type(addon.L[key]) == "string" and addon.L[key] ~= "")
        if supported ~= "enUS" and supported ~= "enGB" then assert(addon.L[key] ~= english[key]) end
    end
    if supported == "enUS" or supported == "enGB" then
        assert(addon.L.rivalBGMatches == "Battles" and addon.L.battlegroundResults == "Battle results")
    end
    if supported == "ruRU" then
        assert(addon.L.winTooltip == "Победа" and addon.L.lossTooltip == "Поражение")
        assert(addon.L.rivalBGKillsHint == "Смертельный удар по этому противнику на поле боя.")
        assert(addon.L.rivalBGDeathsHint == "Смертельный удар от этого противника на поле боя.")
        assert(addon.L.rivalBGMatches == "Сражения" and addon.L.battlegroundResults == "Результаты сражения")
        assert(addon.L.rivalBGMatchesHint == "Количество сохранённых сражений, в которых вы с этим противником воевали на разных сторонах.")
        for _, label in pairs(addon.L) do
            assert(not label:find("матч", 1, true) and not label:find("Матч", 1, true))
        end
        assert(addon.L.recentView == "История стычек в открытом мире")
        assert(addon.L.battlegroundJournal == "Поля боя" and addon.L.battlegroundHistory == "История сражений на полях боя")
        assert(addon.L.rivalBattlesTab == "Сражения" and addon.L.noRivalBattles == "Сражений пока нет")
        assert(addon.L.noRivalWorldSkirmishes == "Вы ещё не встречались в открытом мире.")
        assert(addon.L.personalScore == "Статистика стычек:" and addon.L.rivalBattlegroundStats == "Статистика полей боя:")
        assert(addon.L.rivalWinsHint == "Сколько раз ты победил этого противника в открытом мире, один или с союзниками.")
        assert(addon.L.rivalLossesHint == "Сколько раз этот противник победил тебя в открытом мире, один или с союзниками.")
    end
end

locale = "deDE"
LoadLocale("NamesInRed", addon)
addon.L.finishingBlow = nil
assert(addon.L.finishingBlow == english.finishingBlow)
locale = "unknownLocale"
LoadLocale("NamesInRed", addon)
assert(addon.L.recentView == english.recentView and addon.L.debugStatus == english.debugStatus)
locale = "enUS"
LoadLocale("NamesInRed", addon)

local secret = {}
function issecretvalue(value) return value == secret end
for _, file in ipairs({ "Ledger", "RivalModeStats", "SkirmishDeathEvidence", "PersonalSkirmishOutcomes", "RivalContributions" }) do
    assert(loadfile("NamesInRed/" .. file .. ".lua"))("NamesInRed", addon)
end
assert(loadfile("NamesInRed/Encounter.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/Portraits.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/EncounterCards.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/BattlegroundSummary.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/BattlegroundJournal.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/Core.lua"))("NamesInRed", addon)
assert(loadfile("NamesInRed/Overview.lua"))("NamesInRed", addon)
assert(addon.HonorIconTexture("Alliance") == 463450 and addon.HonorIconTexture("Horde") == 463451)
Constants = { CurrencyConsts = { CLASSIC_HONOR_CURRENCY_ID = 1901 } }
local listedHonorIcon = 900101
C_CurrencyInfo = {
    GetCurrencyListSize = function() return 2 end,
    GetCurrencyListInfo = function(index)
        if index == 1 then return { currencyID = 777, iconFileID = 900100 } end
        return { currencyID = 1901, iconFileID = listedHonorIcon }
    end,
    GetCurrencyInfo = function(id)
        if id == 1792 then return { iconFileID = secret } end
        assert(id == 1901)
        return { iconFileID = 900103 }
    end,
}
assert(addon.HonorIconTexture("Alliance") == 900101)
listedHonorIcon = 900102
assert(addon.HonorIconTexture("Horde") == 900102)
UnitFactionGroup = function() return "Alliance" end
assert(addon.HonorIconTexture("Alliance") == 900102 and addon.HonorIconTexture("Horde") == 463451)
UnitFactionGroup = nil
listedHonorIcon = secret
assert(addon.HonorIconTexture("Horde") == 900103)
C_CurrencyInfo.GetCurrencyListInfo = function(index)
    if index == 1 then return { currencyID = 1901, iconFileID = 463450 } end
    return { currencyID = 1792, iconFileID = 900104 }
end
assert(addon.HonorIconTexture("Alliance") == 900104)
C_CurrencyInfo.GetCurrencyListSize = function() return 0 end
C_CurrencyInfo.GetCurrencyInfo = function(id)
    assert(id == 1792)
    return { iconFileID = 900105 }
end
assert(addon.HonorIconTexture("Alliance") == 900105)
assert(addon.HonorIconTexture("Horde") == 900105)
Constants, C_CurrencyInfo = nil, nil
assert(loadfile("NamesInRed/Book.lua"))("NamesInRed", addon)
addon.db.rivals["Player-test"] = { displayName = "Test Rival", encounters = { { outcome = "win" }, { outcome = "win" }, { outcome = "loss" } } }
addon.db.rivals["Player-empty"] = { displayName = "Empty Rival", killsAgainstThem = 0, deathsToThem = 0 }
addon.db.rivals["Player-partial"] = { displayName = "Rival", killsAgainstThem = 1, deathsToThem = 0 }
callback(GameTooltip, { guid = secret })
callback(GameTooltip, { guid = "Player-unknown" })
callback(GameTooltip, { guid = "Player-empty" })
callback(GameTooltip, { guid = "Player-partial" })
callback({}, { guid = "Player-test" })
assert(#tooltipLines == 0)
callback(GameTooltip, { guid = "Player-test" })
assert(#tooltipLines == 0)
local art = "|TInterface\\AddOns\\NamesInRed\\Art\\"
local swordCounter = art .. "CrossedSwords.tga:14:14:0:1:128:128:22:106:22:106|t"
local loss = art .. "TooltipSkull.tga:14:14:0:1|t"
addon.db.showUnitTooltip = false
callback(GameTooltip, { guid = "Player-test" })
assert(#tooltipLines == 0)
addon.db.showUnitTooltip = true
print("Rival tooltip and locale checks passed")

function UnitIsPlayer(unit) return unit == "target" or unit == "player" end
function RegionalUniqueNamesEnabled() return true end
local targetName = "Target Rival"
function UnitName(unit) return unit == "player" and "Local Character" or targetName end
local targetGUID = "Player-target"
function UnitGUID(unit)
    if unit == "target" then return targetGUID end
    if unit == "player" then return "Player-self" end
end
local targetLevel = 42
function UnitLevel() return targetLevel end
function UnitRace() return "Human", "Human" end
function UnitSex() return 3 end
function UnitClass() return "Mage", "MAGE" end
function UnitFactionGroup() return "Alliance", "Alliance" end

local target = assert(addon.ManualTarget())
local id = addon.AddManualEncounter(target.name, "killsAgainstThem", target)
assert(id == "Player-target")
local linked = addon.db.rivals[id]
assert(linked.addedManually and linked.killsAgainstThem == 1)
assert(linked.race == "human" and linked.raceLabel == "Human" and linked.sex == 3)
assert(linked.class == "MAGE" and linked.classLabel == "Mage" and linked.factionLabel == "Alliance")
assert(linked.encounters[1].rivalLevel == 42 and linked.encounters[1].time == nil)
local differentID = addon.AddManualEncounter("Different Rival", "deathsToThem", target)
assert(differentID == "manual:different rival")
local different = addon.db.rivals[differentID]
assert(not different.race and not different.class and not different.factionLabel and not different.encounters[1].rivalLevel)
callback(GameTooltip, { guid = "Player-target" })
assert(#tooltipLines == 3 and tooltipLines[2] == addon.title)
assert(tooltipLines[3] == swordCounter .. " 1   " .. loss .. " 0")
callback(GameTooltip, { guid = "Player-other" })
assert(#tooltipLines == 3)
targetGUID = secret
assert(addon.ManualTarget() == nil)
targetGUID = "Player-self"
local selfTarget = assert(addon.ManualTarget())
assert(selfTarget.name == "Local Character" and selfTarget.guid == targetGUID)
assert(addon.AddManualEncounter(selfTarget.name, "deathsToThem", selfTarget) == targetGUID)
callback(GameTooltip, { guid = targetGUID })
assert(#tooltipLines == 6 and tooltipLines[6] == swordCounter .. " 0   " .. loss .. " 1")
addon.db.showUnitTooltip = false
callback(GameTooltip, { guid = targetGUID })
assert(#tooltipLines == 6)
addon.db.showUnitTooltip = true
targetGUID, targetLevel = "Player-restricted", secret
assert(addon.ManualTarget().level == nil)
print("Target-linked manual entry checks passed")

function UnitIsPlayer(unit) return unit == "target" or unit == "mouseover" end
local surname = "Топичмолоток"
function UnitName() return "Айро", surname end
targetGUID = "Player-ayro"
assert(addon.ManualTarget().name == "Айро Топичмолоток")

targetGUID = nil
local manualID = assert(addon.AddManualEncounter("Айро\194\160Топичмолоток", "deathsToThem"))
local manualRival = addon.db.rivals[manualID]
targetGUID = "Player-ayro"
assert(addon.FindVisibleRival(targetGUID, "target") == manualRival)
function GameTooltip:GetUnit() return "Айро Топичмолоток", "target", targetGUID end
callback(GameTooltip, { guid = targetGUID })
assert(#tooltipLines == 9 and tooltipLines[9] == swordCounter .. " 0   " .. loss .. " 1")
GameTooltip.GetUnit = nil
assert(addon.db.rivals[manualID] == manualRival and manualRival.deathsToThem == 1)
assert(addon.db.rivals[targetGUID] == nil)
surname = nil
assert(not addon.FindVisibleRival(targetGUID, "target"))
surname = "Топичмолоток"
addon.db.rivals["Player-namesake"] = { displayName = "Айро Топичмолоток", killsAgainstThem = 2, deathsToThem = 0 }
assert(not addon.FindVisibleRival(targetGUID, "target"))
assert(addon.AddManualEncounter(addon.ManualTarget().name, "killsAgainstThem", addon.ManualTarget()) == targetGUID)
callback(GameTooltip, { guid = secret })
assert(#tooltipLines == 9)
print("Full-name manual identity checks passed")
tooltipLines, tooltipWrap = {}, {}

local duelGUID = "Player-reciprocal"
local directBattle = {
    startedAt = 100, time = 100,
    personalOutcome = { lifecycle = "finalized", outcome = "draw", version = 2 },
    allies = { { id = "Player-self", isSelf = true } }, enemies = { { id = duelGUID, rivalID = duelGUID, name = "Reciprocal Rival" } },
    events = { { kind = "kill", actorID = "Player-self", targetID = duelGUID, offset = 1 },
        { kind = "revive", targetID = duelGUID, offset = 4 },
        { kind = "kill", actorID = duelGUID, targetID = "Player-self", offset = 5 } },
}
local duelRef = "tooltip-skirmish"
do
    local ledger = addon.Ledger
    local db = ledger.Open()
    local uncredited, credited, otherCredit = "Player-a", "Player-z", "Player-y"
    ledger.Add(db, uncredited, "Alpha Rival")
    ledger.Add(db, credited, "Zulu Rival")
    ledger.Add(db, otherCredit, "Yonder Rival")
    assert(not addon.LatestRival(db))

    local me = "Player-self"
    local battle = {
        startedAt = 10, time = 100, sequence = 4,
        allies = { { id = me, isSelf = true } },
        enemies = { { id = credited, rivalID = credited }, { id = uncredited, rivalID = uncredited },
            { id = otherCredit, rivalID = otherCredit } },
        events = { { kind = "kill", actorID = me, targetID = credited, offset = 1 } },
    }
    ledger.SaveSkirmish(db, "fixture:recent", battle)
    assert(addon.LatestRival(db) == credited)
    battle.events[2] = { kind = "kill", actorID = otherCredit, targetID = me, offset = 2 }
    ledger.SaveSkirmish(db, "fixture:recent", battle)
    assert(addon.LatestRival(db) == otherCredit)
    battle.enemies[1], battle.enemies[3] = battle.enemies[3], battle.enemies[1]
    assert(addon.LatestRival(ledger.Open(db)) == otherCredit)

    battle.events = {}
    battle.outcome = "win"
    ledger.SaveSkirmish(db, "fixture:recent", battle)
    assert(addon.LatestRival(db) == uncredited)
    ledger.Add(db, "Player-incomplete")
    ledger.SaveSkirmish(db, "fixture:orphan", {
        time = 200, allies = battle.allies, events = {},
        enemies = { { id = "Player-unlinked" }, { id = "Player-missing", rivalID = "Player-missing" },
            { id = "Player-incomplete", rivalID = "Player-incomplete" } },
    })
    assert(addon.LatestRival(db) == uncredited)
    local manualID = "manual:typed rival"
    local manual = ledger.Add(db, manualID, "Typed Rival")
    manual.encounters = { { manual = true, recordedAt = 100, sequence = 5 } }
    assert(addon.LatestRival(db) == manualID)
    manual.encounters[1].sequence = 3
    assert(addon.LatestRival(db) == uncredited)
end
local refreshes = 0
function GameTooltip:IsShown() return true end
function GameTooltip:IsTooltipType(kind) return kind == Enum.TooltipDataType.Unit end
function GameTooltip:RefreshDataNextUpdate() refreshes = refreshes + 1 end
addon.RecordSkirmish(duelRef, directBattle)
callback(GameTooltip, { guid = duelGUID })
assert(refreshes == 1 and #tooltipLines == 3)
assert(tooltipLines[1] == " " and tooltipLines[2] == addon.title)
assert(tooltipLines[3] == swordCounter .. " 1   " .. loss .. " 1")
addon.db.showUnitTooltip = false
callback(GameTooltip, { guid = duelGUID })
assert(#tooltipLines == 3)
addon.db.showUnitTooltip = true
directBattle.allies[2] = { id = "Player-ally" }
directBattle.events[4] = { kind = "revive", targetID = "Player-self", offset = 5.5 }
directBattle.events[5] = { kind = "kill", actorID = "Player-ally", targetID = duelGUID, offset = 8 }
directBattle.observation = { segments = { {
    offset = 6, duration = 3,
    contributionLinks = { { category = "HealingDone", actorID = "Player-self", targetID = "Player-ally" } },
} } }
addon.RecordSkirmish(duelRef, directBattle)
callback(GameTooltip, { guid = duelGUID })
assert(refreshes == 2 and #tooltipLines == 6)
assert(tooltipLines[6] == swordCounter .. " 2   " .. loss .. " 1")

local unavailableTexture
local function MockRegion(parent)
    local region = { parent = parent, children = {}, shown = true, scripts = {} }
    if parent then parent.children[#parent.children + 1] = region end
    function region:CreateFontString(_, _, font)
        local label = MockRegion(self)
        label.font = font
        return label
    end
    function region:CreateTexture() return MockRegion(self) end
    function region:CreateMaskTexture() return MockRegion(self) end
    function region:SetText(text)
        assert(text ~= nil)
        self.text = text
    end
    function region:GetText() return self.text end
    function region:GetFont()
        local style = rawget(self, "textStyle")
        if style then return unpack(style) end
        return "ClientFont", 10, "OUTLINE"
    end
    function region:SetFont(path, size, flags) self.textStyle = { path, size, flags } end
    function region:SetSnapToPixelGrid(enabled) self.snapToGrid = enabled end
    function region:SetTexelSnappingBias(bias) self.texelBias = bias end
    function region:GetStringWidth() return #(tostring(self.text or "")) * 6 end
    region.GetUnboundedStringWidth = region.GetStringWidth
    function region:GetStringHeight()
        local lines = self.width and math.ceil(self:GetStringWidth() / self.width) or 1
        return 10 * math.min(math.max(1, lines), self.maxLines or 1)
    end
    function region:GetWidth() return self.width end
    function region:SetBlendMode(mode) self.blend = mode end
    function region:SetHighlightTexture(texture) self.highlight = texture end
    function region:SetHighlightFontObject(font) self.hoverFont = font end
    function region:SetFontObject(font) self.font = font end
    function region:SetFontString(label) self.buttonLabel = label end
    function region:LockHighlight() self.highlightLocked = true end
    function region:UnlockHighlight() self.highlightLocked = false end
    function region:SetDesaturated(active) self.desaturated = active end
    function region:SetTextColor(r, g, b) self.color = { r, g, b } end
    function region:SetVertexColor(r, g, b) self.color = { r, g, b } end
    function region:SetAlpha(alpha) self.alpha = alpha end
    function region:IsTruncated() return rawget(self, "truncated") == true end
    function region:IsMouseMotionFocus() return rawget(self, "hovered") == true end
    function region:SetColorTexture(_, _, _, opacity) self.fillOpacity = opacity end
    function region:SetBackdropColor(...) self.backdropColor = { ... } end
    function region:SetRoundLayoutToNearestPixel(enabled) self.roundToPixel = enabled end
    function region:GetEffectiveScale() return dividerScale end
    function region:SetPoint(...) self.anchor = { ... } end
    function region:SetJustifyH(value) self.justifyH = value end
    function region:SetJustifyV(value) self.justifyV = value end
    function region:SetWordWrap(value) self.wordWrap = value end
    function region:SetMaxLines(value) self.maxLines = value end
    function region:AddMaskTexture(mask) self.mask = mask end
    function region:SetAllPoints(target) self.bounds = target end
    function region:SetSize(width, height) self.width, self.height = width, height end
    function region:SetScale(scale) self.scale = scale end
    function region:SetTexture(texture, _, _, filter)
        self.filter = filter
        if unavailableTexture and texture == unavailableTexture then return false end
        self.texture, self.atlas = texture, nil
        return true
    end
    function region:SetTexCoord(...) self.texcoords = { ... } end
    function region:SetAtlas(atlas, _, _, resetTexCoords)
        -- Reassigning an atlas already on the texture preserves its custom coordinates.
        if self.atlas ~= atlas or resetTexCoords then self:SetTexCoord(0, 1, 0, 1) end
        self.atlas = atlas
    end
    function region:SetHitRectInsets(...) self.insets = { ... } end
    function region:SetShown(shown) self.shown = shown end
    function region:Show() self:SetShown(true) end
    function region:Hide() self:SetShown(false) end
    function region:SetHeight(height) self.height = height end
    function region:SetWidth(width) self.width = width end
    function region:SetScript(event, handler) self.scripts[event] = handler end
    function region:GetScript(event) return self.scripts[event] end
    function region:HookScript(event, handler)
        local previous = self.scripts[event]
        self:SetScript(event, function(...)
            if previous then previous(...) end
            handler(...)
        end)
    end
    function region:SetOnClickHandler(handler) self.scripts.OnClick = handler end
    function region:SetTooltipInfo(title) self.title = title end
    return setmetatable(region, { __index = function(_, key) if key:match("^%u") then return function() end end end })
end


function CreateFrame(_, _, parent, template)
    local region = MockRegion(parent)
    region.template = template
    if template == "CommonSquareIconButtonTemplate" then
        region.Icon = MockRegion(region)
        function region:SetIcon(texture) self.Icon:SetTexture(texture) end
        function region:SetTooltipAnchor(anchor) self.tooltipAnchor = anchor end
        function region:SetAtlas(atlas) self.Icon:SetAtlas(atlas) end
        region:SetScript("OnMouseDown", function(self) self.Icon:SetPoint("CENTER", self, "CENTER", -2, -1) end)
        region:SetScript("OnMouseUp", function(self) self.Icon:SetPoint("CENTER", self, "CENTER", -1, 0) end)
    elseif template == "SharedButtonSmallTemplate" then
        function region:SetTextToFit(value)
            self:SetText(value)
            local label = value:gsub("|T.-|t", "")
            self:SetWidth(math.max(138, #label * 6 + 44))
        end
    end
    return region
end
assert(loadfile("NamesInRed/ManualDialog.lua"))("NamesInRed", addon)
local allianceAtlas = "UI-HUD-UnitFrame-SmallCircle-Alliance"
local hordeAtlas = "UI-HUD-UnitFrame-SmallCircle-Horde"
local missingAtlas
C_Texture = {
    GetAtlasInfo = function(atlas)
        if atlas == missingAtlas then return end
        if atlas == allianceAtlas then return { width = 24, height = 32 } end
        if atlas == hordeAtlas then return { width = 16, height = 32 } end
        if atlas == "Profession-Background-Template2" then
            return { width = 668, height = 588, leftTexCoord = 0.2, rightTexCoord = 0.6,
                topTexCoord = 0.3, bottomTexCoord = 0.8 }
        end
        return { leftTexCoord = 0.2, rightTexCoord = 0.4, topTexCoord = 0.3, bottomTexCoord = 0.5 }
    end,
}
date = os.date
local selectedRival, journalMapOpened, timelineRequested
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
local card = addon.CreateSkirmishCard(MockRegion(), 736, function() journalMapOpened = true end,
    function(id) selectedRival = id end, function(battle) timelineRequested = battle end)
local allies = { { id = "me", name = "My Character", isSelf = true }, { id = "ally", name = "Ally Warrior" } }
local enemies = {
    { id = "enemy", name = "Test Rival", rivalID = "Player-test", class = "MAGE", level = 42 },
    { id = "other", name = "Other Rival" },
}
local large = { time = 100, startedAt = 80, zone = "Hillsbrad Foothills", mapID = 1424, x = 0.45, y = 0.51,
    allies = allies, enemies = enemies, rosterComplete = true,
    rewards = { enemy = { honorableKills = 1, honor = 10 }, other = { honorableKills = 2, honor = 4000 } },
    events = {
    { kind = "kill", actorID = "ally", targetID = "enemy", time = 91 },
    { kind = "revive", targetID = "enemy", time = 95 },
    { kind = "kill", actorID = "other", targetID = "me", time = 97 },
} }
local function FindRegion(region, key, expected)
    if not region.shown then return end
    if rawget(region, key) == expected then return region end
    for _, child in ipairs(region.children) do
        local match = FindRegion(child, key, expected)
        if match then return match end
    end
end
local function FindText(region, expected)
    return FindRegion(region, "text", expected)
end

do
    local reportOpened
    function addon.OpenIssueReport() reportOpened = true end
    addon.issueBugIcon = "Interface\\HelpFrame\\HelpIcon-Bug.blp"
    local function HeaderAtWidth(width)
        local parent = MockRegion()
        function parent:GetWidth() return width end
        addon.CreateBookHeader(parent)
        local report = assert(FindRegion(parent, "template", "SharedButtonSmallTemplate"))
        assert(report.text:find(addon.L.reportIssue, 1, true) and report.text:find(addon.issueBugIcon, 1, true))
        local hint = assert(FindText(parent, addon.L.issuePrompt))
        assert(hint.textStyle[1] == "ClientFont" and hint.textStyle[2] == 11 and hint.textStyle[3] == "OUTLINE")
        reportOpened = nil
        report.scripts.OnClick()
        assert(reportOpened)
        return assert(FindRegion(parent, "atlas", "Profession-Background-Template2"))
    end
    local original, wide = HeaderAtWidth(700), HeaderAtWidth(810)
    assert(original.width == 694 and wide.width == 804 and original.height == wide.height)
    for index = 1, 4 do
        assert(original.texcoords[index] == wide.texcoords[index])
    end
end

assert(loadfile("NamesInRed/RivalList.lua"))("NamesInRed", addon)
do
    local function Color(r, g, b) return { GetRGB = function() return r, g, b end } end
    PROFESSION_RECIPE_COLOR = Color(0.85, 0.84, 0.81)
    DIM_RED_FONT_COLOR = Color(0.9, 0.22, 0.28)
    HIGHLIGHT_FONT_COLOR = Color(1, 1, 1)
    ScrollBoxConstants = { RetainScrollPosition = true, AlignNearest = 3, NoScrollInterpolation = true }
    CreateDataProvider = function(entries) return entries end
    local view
    function CreateScrollBoxListLinearView(top, bottom, left, right, spacing)
        assert(top == 5 and bottom == 5 and left == 10 and right == 5 and spacing == 1)
        view = {
            SetElementExtent = function(self, height) self.height = height end,
            SetElementInitializer = function(self, template, bind)
                self.template, self.bind = template, bind
            end,
        }
        return view
    end
    ScrollUtil = {
        InitScrollBoxListWithScrollBar = function(scroll, bar)
            assert(scroll.template == "WowScrollBoxList" and bar.template == "MinimalScrollBar")
            function scroll:SetDataProvider(entries, retain)
                assert(retain)
                self.providerUpdates = (rawget(self, "providerUpdates") or 0) + 1
                self.entries = entries
                self.rows = self.rows or {}
                for index, entry in ipairs(entries) do
                    local row = self.rows[index]
                    if not row then
                        row = CreateFrame("Button", nil, self, view.template)
                        if view.template == "ProfessionsRecipeListRecipeTemplate" then
                            for _, key in ipairs({ "Label", "SkillUps", "LockedIcon", "Count" }) do
                                row[key] = MockRegion(row)
                            end
                            row:SetScript("OnEnter", function() error("Recipe handlers require recipe data") end)
                            row.SelectedOverlay, row.HighlightOverlay = MockRegion(row), MockRegion(row)
                            function row:SetSelected(selected)
                                self.SelectedOverlay:SetShown(selected)
                                self.HighlightOverlay:SetShown(not selected)
                            end
                        end
                        self.rows[index] = row
                    end
                    function row:GetElementData() return self.entry end
                    row.entry = entry
                    view.bind(row, entry)
                end
            end
            function scroll:ForEachFrame(callback)
                for index, entry in ipairs(self.entries) do callback(self.rows[index], entry) end
            end
            function scroll:ScrollToElementDataByPredicate(predicate, alignment, offset, noInterpolation)
                assert(alignment == ScrollBoxConstants.AlignNearest and offset == 0 and noInterpolation == true)
                for _, entry in ipairs(self.entries) do
                    if predicate(entry) then self.visibleEntry = entry end
                end
            end
            scroll.rows = {}
        end,
    }
    local firstRival = { id = "first", name = "First Rival" }
    local secondRival = { id = "second", name = "Second Rival" }
    local clicked
    ProfessionsRecipeListRecipeMixin = {}
    local list, bar = addon.CreateRivalList(MockRegion(), function(id) clicked = id end)
    assert(addon.rivalListWidth == 304 and bar.anchor[2] == list and view.height == 20)
    assert(view.template == "ProfessionsRecipeListRecipeTemplate")
    list:SetRivals({ firstRival, secondRival }, "second")
    list:ScrollToRival("second")
    assert(list.visibleEntry == secondRival and list.entries[1] == firstRival)
    local first, second = unpack(list.rows)
    local normal = first.Label.color
    assert(first.Label:GetText() == "First Rival" and normal[1] > normal[2] and normal[1] > normal[3])
    assert(normal[2] < 0.84 and normal[3] < 0.81)
    assert(not first.SelectedOverlay.shown and first.HighlightOverlay.shown)
    assert(second.SelectedOverlay.shown and not second.HighlightOverlay.shown and not second.Count.shown)
    first.Label.truncated = true
    first.scripts.OnEnter(first)
    assert(first.Label.color[1] == 1 and GameTooltip.owner == first)
    first.scripts.OnClick(first)
    assert(clicked == "first")
    first.scripts.OnLeave(first)
    assert(first.Label.color[1] == normal[1] and first.Label.color[2] == normal[2]
        and first.Label.color[3] == normal[3] and not GameTooltip.owner)
    list:SetRivals({ firstRival, secondRival }, "first")
    assert(first.SelectedOverlay.shown and not second.SelectedOverlay.shown and list.providerUpdates == 1)
    list:SetRivals({ secondRival }, "second")
    first.scripts.OnClick(first)
    assert(clicked == "second" and first.Label:GetText() == "Second Rival" and list.providerUpdates == 2)

    ProfessionsRecipeListRecipeMixin = nil
    local fallback = addon.CreateRivalList(MockRegion(), function() end)
    fallback:SetRivals({ firstRival }, "first")
    local row = fallback.rows[1]
    assert(view.template == "Button" and row.Label.font == "GameFontHighlight_NoShadow")
    assert(row.HighlightOverlay.atlas == "Professions_Recipe_Hover" and row.HighlightOverlay.alpha == 0.5)
    assert(row.SelectedOverlay.shown and not row.HighlightOverlay.shown)
end
print("Native recipe row style, search data reuse, and rival selection checks passed")

local function CheckLevelLabel(label)
    local size = 24
    local badge = label.parent
    local circle = assert(FindRegion(badge, "texture", addon.levelBadgePath))
    local expectedPixels = 2 * math.floor(size / 2 * dividerScale / pixelFactor + 0.5)
    assert(math.abs(badge.width * dividerScale / pixelFactor - expectedPixels) < 1e-6)
    assert(badge.width == badge.height and badge.roundToPixel and label.roundToPixel and circle.roundToPixel)
    assert(label.bounds == badge and circle.bounds == badge and circle.snapToGrid == false and circle.texelBias == 0)
    assert(label.justifyH == "CENTER" and label.justifyV == "MIDDLE" and not label.anchor)
    assert(label.font == "GameFontHighlight")
    assert(label.textStyle[1] == "ClientFont" and label.textStyle[2] == 9 and label.textStyle[3] == "OUTLINE")
    return badge
end
local classSheet = "Interface\\TargetingFrame\\UI-Classes-Circles"
CLASS_ICON_TCOORDS = {
    MAGE = { 0.25, 0.5, 0, 0.25 },
    ROGUE = { 0.5, 0.75, 0, 0.25 },
    WARRIOR = { 0, 0.25, 0, 0.25 },
}
local function CheckClassBadge(tile, class, label, corner)
    local badge = tile.avatar.classBadge
    assert(badge.shown and badge.anchor[1] == corner and badge.anchor[3] == corner)
    assert(badge.anchor[2] == tile.avatar.rim and badge.roundToPixel)
    assert(FindRegion(badge, "texture", addon.levelBadgePath))
    local icon = assert(FindRegion(badge, "texture", classSheet))
    assert(icon.mask and #icon.texcoords == 4)
    for index, coord in ipairs(CLASS_ICON_TCOORDS[class]) do assert(icon.texcoords[index] == coord) end
    assert(tile.name.wordWrap and tile.name.maxLines == 2 and tile.name.justifyV == "TOP")
    badge.scripts.OnEnter(badge)
    assert(GameTooltip.shown and GameTooltip.title == label)
    badge.scripts.OnLeave(badge)
    assert(not GameTooltip.shown)
    return badge
end
local function FindDivider(region)
    for _, child in ipairs(region.children) do
        if rawget(child, "fillOpacity") == 0.30 then return child end
    end
end
local faction = "Alliance"
function UnitFactionGroup(unit)
    assert(unit == "player")
    return faction
end
local function CheckFactionColors(left, right)
    assert(left.color[3] > left.color[1] and right.color[1] > right.color[3])
end
local function CheckRewards(card, kills, honor, currencyTexture)
    local function CheckCounter(texture, value, tooltip)
        local icon = assert(FindRegion(card, "texture", texture))
        local target = icon.parent
        assert(target.width == 14 and target.height == 14 and icon.texcoords[1] > 0 and icon.texcoords[2] < 1)
        local count
        for _, region in ipairs(target.parent.children) do
            if rawget(region, "text") == value and region.anchor[2] == target then count = region end
        end
        assert(count and count.anchor[1] == "RIGHT" and count.anchor[3] == "LEFT" and count.anchor[4] < 0)
        assert(rawget(count, "width") == nil)
        target.scripts.OnEnter(target)
        assert(GameTooltip.shown and GameTooltip.title == tooltip)
        target.scripts.OnLeave(target)
        assert(not GameTooltip.shown)
        return target, count
    end
    local honorIcon, honorCount = CheckCounter(currencyTexture, honor, addon.L.skirmishHonorEarned)
    local killsIcon = CheckCounter(addon.honorableKillIconPath, kills, addon.L.skirmishHonorableKillsEarned)
    assert(killsIcon.anchor[2] == honorCount and killsIcon.anchor[4] < honorCount.anchor[4])
    return honorIcon
end
card:SetSkirmish(large, "Player-test")
local rewardIcon = CheckRewards(card, "3", "4010", 463450)
local collapsedHeight = card.height
assert(collapsedHeight == addon.SkirmishCardHeight(large) and not FindText(card, "0:11"))
local timelineTitle = assert(FindText(card, addon.L.finishingBlows))
local timelineHeader = timelineTitle.parent
assert(rewardIcon.parent == timelineHeader.parent and rewardIcon.anchor[1] == "TOPRIGHT")
assert(rewardIcon.anchor[3] - rewardIcon.height / 2 == -timelineHeader.height / 2)
assert(collapsedHeight == -rewardIcon.parent.anchor[3] + timelineHeader.height)
assert(timelineHeader.buttonLabel == timelineTitle and timelineHeader.hoverFont == "GameFontHighlightSmall")
assert(not timelineHeader.highlight and timelineHeader.width < card.width / 2)
timelineTitle.parent.scripts.OnClick(timelineTitle.parent)
assert(timelineRequested == large)
card:SetSkirmish(large, "Player-test", true)
assert(CheckRewards(card, "3", "4010", 463450) == rewardIcon)
local largeHeight = card.height
assert(largeHeight == addon.SkirmishCardHeight(large, true) and collapsedHeight < largeHeight)
assert(FindText(card, "2 × 2") and FindText(card, "Ally Warrior") and FindText(card, "0:11"))
assert(not FindText(card, "0:15"))
assert(not FindText(card, addon.L.showOnMap) and not FindText(card, "45.0, 51.0"))
local journalMap = assert(FindRegion(card, "title", addon.L.showOnMap))
local zone = assert(FindText(card, large.zone))
local stamp = assert(FindText(card, date("%x", large.time) .. "  " .. date("%H:%M", large.time)))
assert(journalMap.template == "CommonSquareIconButtonTemplate" and stamp.anchor[4] < journalMap.anchor[4])
assert(zone.anchor[5] == stamp.anchor[5] and stamp.anchor[5] == journalMap.anchor[5])
assert(FindText(card, "2 × 2").anchor[5] == stamp.anchor[5] - 2)
local eventTitle, firstTime = timelineTitle, FindText(card, "0:11")
local secondTime = FindText(card, "0:17")
local timeline = firstTime.parent
local arrows = 0
for _, region in ipairs(timeline.children) do
    if region.atlas == "common-icon-forwardarrow" and region.anchor[1] == "CENTER" then
        local target = region.anchor[2]
        assert(target.parent == timeline and target.font == "GameFontHighlightSmall")
        assert(region.anchor[3] == "LEFT" and region.anchor[5] == 0)
        arrows = arrows + 1
    end
end
assert(arrows == 2)
assert(firstTime.anchor[3] > secondTime.anchor[3])
local headerLine, blowsLine = assert(FindDivider(card)), assert(FindDivider(eventTitle.parent.parent))
assert(headerLine.anchor[3] - 2 == 2 * journalMap.anchor[5])
addon.ShowEncounterWaypoint = function(battle) assert(battle == large); return true end
journalMap.scripts.OnClick()
assert(journalMapOpened)
assert(not FindRegion(card, "template", "UIPanelInfoButton"))
local allyHeading, enemyHeading = FindText(card, addon.L.alliedSide), FindText(card, addon.L.enemySide)
local allyEmblem = assert(FindRegion(card, "atlas", allianceAtlas))
local enemyEmblem = assert(FindRegion(card, "atlas", hordeAtlas))
assert(allyEmblem.anchor[2] == allyHeading and enemyEmblem.anchor[2] == enemyHeading)
assert(allyEmblem.height == 18 and allyEmblem.width == 13.5 and enemyEmblem.height == 18 and enemyEmblem.width == 9)
local allyPanel, enemyPanel = allyHeading.parent, enemyHeading.parent
for _, panel in ipairs({ allyPanel, enemyPanel }) do
    local r, g, b, alpha = unpack(panel.backdropColor)
    assert(r == g and g == b and alpha < 0.5)
end
assert(not FindRegion(card, "texture", addon.battlefieldArtPath) and card.backdropColor[4] < 0.72)
CheckFactionColors(allyHeading, enemyHeading)
large.demoFaction = "Horde"
card:SetSkirmish(large, "Player-test")
CheckFactionColors(enemyHeading, allyHeading)
CheckRewards(card, "3", "4010", 463451)
assert(faction == "Alliance" and allyEmblem.atlas == hordeAtlas and enemyEmblem.atlas == allianceAtlas)
large.demoFaction = nil
faction = "Horde"
card:SetSkirmish(large, "Player-test")
CheckFactionColors(enemyHeading, allyHeading)
assert(allyEmblem.atlas == hordeAtlas and allyEmblem.width == 9)
assert(enemyEmblem.atlas == allianceAtlas and enemyEmblem.width == 13.5)
missingAtlas = hordeAtlas
card:SetSkirmish(large, "Player-test")
assert(not allyEmblem.shown and enemyEmblem.shown)
missingAtlas = nil
faction = "Alliance"
local name = assert(FindText(card, "Test Rival"))
assert(name.color[1] == 0.25 and name.color[2] == 0.78 and name.color[3] == 0.92)
local rimHighlight = name.parent.highlight
assert(name.parent.highlightLocked and rimHighlight.bounds == name.parent.avatar.rim)
assert(rimHighlight.atlas == "Mode-Selection-Ring" and rimHighlight.blend == "ADD" and rimHighlight.alpha == 0.45)
assert(name.parent.avatar.death.shown and FindRegion(name.parent.avatar.death, "atlas", "UI-HUD-UnitFrame-SmallCircle"))
CheckLevelLabel(assert(FindText(name.parent, 42)))
name.parent.scripts.OnClick(name.parent)
assert(selectedRival == "Player-test")
local finished = { allies = { allies[1] }, enemies = { enemies[1] }, rosterComplete = true,
    personalOutcome = { lifecycle = "finalized", outcome = "win" },
    events = { { kind = "kill", actorID = "me", targetID = "enemy" } } }
card:SetSkirmish(finished)
CheckRewards(card, "0", "0", 463450)
assert(allyEmblem.shown and allyEmblem.atlas == allianceAtlas and enemyEmblem.atlas == hordeAtlas)
local fullVictory = assert(FindRegion(card, "texture", addon.swordsIconPath)).parent
local fullOutcome = fullVictory.parent
assert(fullOutcome.anchor[4] == 0 and FindText(fullOutcome, addon.L.winTooltip))
assert(fullVictory.width == 56 and fullVictory.height == 56)
assert(not FindRegion(fullVictory, "atlas", "UI-HUD-UnitFrame-SmallCircle"))
assert(not FindRegion(fullVictory, "texture", addon.levelBadgePath))
assert(not fullVictory.scripts.OnEnter)
card:SetSkirmish({ allies = finished.allies, enemies = finished.enemies,
    personalOutcome = { lifecycle = "finalized", outcome = "loss" }, events = {} })
assert(CheckRewards(card, "0", "0", 463450) == rewardIcon)
assert(not FindText(card, addon.L.finishingBlows) and not FindText(card, "0:11"))
assert(not GameTooltip.shown and not fullVictory.shown)
local fullDefeat = assert(FindRegion(card, "texture", addon.defeatShieldPath)).parent
assert(FindText(fullOutcome, addon.L.lossTooltip))
assert(fullDefeat.width == fullVictory.width and fullDefeat.height == fullVictory.height)
local shieldArt = assert(FindRegion(fullDefeat, "texture", addon.defeatShieldPath))
assert(not FindRegion(fullDefeat, "atlas", "UI-HUD-UnitFrame-SmallCircle"))
assert(not FindRegion(fullDefeat, "texture", addon.levelBadgePath))
assert(shieldArt.width >= 0.9 * fullDefeat.width and not fullDefeat.scripts.OnEnter)
card:SetSkirmish({ allies = finished.allies, enemies = finished.enemies, outcome = "win", events = {} })
assert(FindText(fullOutcome, addon.L.legacyResult) and not FindText(fullOutcome, addon.L.winTooltip))
fullVictory.scripts.OnEnter(fullVictory)
assert(GameTooltip.shown and GameTooltip.title:find(addon.L.winTooltip, 1, true))
card:SetSkirmish(directBattle)
assert(FindText(fullOutcome, addon.L.drawOutcome) and FindText(fullOutcome, "="))
assert(FindRegion(FindText(fullOutcome, "=").parent, "atlas", "UI-HUD-UnitFrame-SmallCircle"))
assert(not GameTooltip.shown)
directBattle.personalOutcome = { lifecycle = "awaiting", outcome = "win" }
card:SetSkirmish(directBattle)
assert(FindText(fullOutcome, addon.L.ongoingOutcome) and FindText(fullOutcome, "…"))
directBattle.personalOutcome = { lifecycle = "active" }
card:SetSkirmish(directBattle)
assert(FindText(fullOutcome, addon.L.ongoingOutcome))
directBattle.personalOutcome = { lifecycle = "finalized", outcome = "unknown" }
card:SetSkirmish(directBattle)
assert(FindText(fullOutcome, addon.L.shortUnknownOutcome) and FindText(fullOutcome, "?"))
assert(FindRegion(FindText(fullOutcome, "?").parent, "atlas", "UI-HUD-UnitFrame-SmallCircle"))
card:SetSkirmish({ allies = { allies[1] }, enemies = { enemies[1] }, events = {} })
assert(not GameTooltip.shown and not fullDefeat.shown and FindText(card, "?"))
assert(not name.parent.highlightLocked)
local partialCount = assert(FindText(card, "1 × 1"))
assert(card.height < largeHeight and not FindText(card, addon.L.partialRoster))
assert(not journalMap.shown)
assert(not FindText(card, "Ally Warrior") and not FindText(card, "Other Rival") and not FindText(card, "0:11"))
assert(not FindRegion(card, "template", "UIPanelInfoButton"))
card:SetSkirmish({ allies = { allies[1] }, enemies = { enemies[1] }, events = {
    { kind = "kill", actorID = "Player-missing", targetID = allies[1].id },
} })
local rosterHint = assert(FindRegion(card, "template", "UIPanelInfoButton"))
assert(rosterHint.anchor[2] == partialCount and rosterHint.anchor[4] > 0)
rosterHint.scripts.OnEnter(rosterHint)
assert(GameTooltip.shown and GameTooltip.title == addon.L.partialRoster)
assert(tooltipLines[#tooltipLines] == addon.L.partialRosterHint)
card:SetSkirmish({ allies = { allies[1] }, enemies = { enemies[2] }, events = {} })
assert(not rosterHint.shown and not GameTooltip.shown)
assert(FindText(card, "Other Rival") == name)
assert(name.color[1] == 1 and name.color[2] == 1 and name.color[3] == 1)
card:SetSkirmish(nil)
assert(not card.shown and not GameTooltip.shown)
print("Skirmish card roster, faction emblems, outcomes and recycling checks passed")

local function CheckPortraitCenter(label)
    local tile = label.parent
    local rim = tile.avatar.rim
    assert(rim.anchor[2] == tile and label.anchor[2] == rim)
    local spaceAbove = -rim.anchor[5]
    local groupHeight = rim.height - label.anchor[5] + label:GetStringHeight()
    assert(spaceAbove == tile.height - spaceAbove - groupHeight)
    return spaceAbove
end

local patterns = { { 1 }, { 2 }, { 2, 1 }, { 2, 2 }, { 3, 2 }, { 3, 3 }, { 3, 2, 2 },
    { 3, 3, 2 }, { 3, 3, 3 }, { 3, 3, 2, 2 } }
local roster = {}
for i = 1, #patterns do roster[i] = { id = "ally:" .. i, name = "Ally " .. i } end
for count = #patterns, 1, -1 do
    local battle = { allies = { unpack(roster, 1, count) }, enemies = enemies, events = {} }
    card:SetSkirmish(battle)
    assert(card.height == addon.SkirmishCardHeight(battle))
    local i, priorY = 0, 0
    for _, slots in ipairs(patterns[count]) do
        local center, y, priorX = 0, nil, -math.huge
        for _ = 1, slots do
            i = i + 1
            local label = assert(FindText(card, roster[i].name))
            CheckPortraitCenter(label)
            local tile = label.parent
            local x, rowY = tile.anchor[4], tile.anchor[5]
            assert(x > priorX and (not y or y == rowY))
            y, priorX, center = rowY, x, center + x
            assert(not tile.avatar.death.shown)
        end
        assert(center == 0 and y < priorY)
        priorY = y
    end
    assert(i == count and not FindText(card, "Ally " .. (count + 1)))
end
print("Skirmish portraits use balanced, centered rows and clear recycled casualties")

local openedSkirmish, openedMap, mapped
local compact = addon.CreateCompactEncounterCard(MockRegion(), 442, function() openedMap = true end,
    function(id) openedSkirmish = id end)
local compactLine = assert(FindDivider(compact))
for _, line in ipairs({ headerLine, blowsLine, compactLine }) do
    assert(line.height == 2 * pixelFactor / dividerScale and line.anchor[2] == -14)
    assert(line.roundToPixel and line.snapToGrid == false and line.texelBias == 0)
end
pixelFactor, dividerScale = 0.5, 0.9
DisplayChanged()
for _, line in ipairs({ headerLine, blowsLine, compactLine }) do
    assert(line.height == 2 * pixelFactor / dividerScale)
end
local first = { skirmishID = "battle-one", contributionWins = 1, opponentDeathIndex = 1, mapID = 1424, x = 0.45, y = 0.51,
    zone = "Hillsbrad Foothills", time = 100, player = allies[1], opponent = enemies[1],
    playerLevel = 51, rivalLevel = 42 }
first.player.race, first.player.sex = "orc", 2
first.opponent.race, first.opponent.sex, first.opponent.classLabel = "human", 3, "Mage"
function GetRaceAtlas(race, gender) return race .. "-" .. gender end
compact:SetEncounter(first)
local shortLabel = assert(FindText(compact, allies[1].name))
local shortPadding = CheckPortraitCenter(shortLabel)
local shortName = allies[1].name
allies[1].name = "Длинное локализованное имя персонажа"
compact:SetEncounter(first)
local longLabel = assert(FindText(compact, allies[1].name))
assert(longLabel == shortLabel and longLabel.maxLines == 2 and CheckPortraitCenter(longLabel) < shortPadding)
allies[1].name = shortName
compact:SetEncounter(first)
assert(CheckPortraitCenter(shortLabel) == shortPadding)
assert(CheckRewards(compact, "0", "0", 463450).anchor[1] == "BOTTOMRIGHT")
addon.db.skirmishes[first.skirmishID] = large
compact:SetEncounter(first)
CheckRewards(compact, "3", "4010", 463450)
addon.db.skirmishes[first.skirmishID] = nil
assert(FindText(compact, "Hillsbrad Foothills") and FindText(compact, date("%x", first.time)))
assert(FindText(compact, "Hillsbrad Foothills").anchor[1] == "LEFT")
assert(FindText(compact, "My Character") and FindText(compact, "Test Rival"))
local myBadge = CheckLevelLabel(assert(FindText(compact, 51)))
local opponentBadge = CheckLevelLabel(assert(FindText(compact, 42)))
assert(myBadge.anchor[1] == "BOTTOMLEFT" and myBadge.anchor[3] == "BOTTOMLEFT")
assert(opponentBadge.anchor[1] == "BOTTOMRIGHT" and opponentBadge.anchor[3] == "BOTTOMRIGHT")
assert(#myBadge.anchor == 3 and #opponentBadge.anchor == 3 and myBadge.width == opponentBadge.width)
local myName, opponentName = FindText(compact, "My Character"), FindText(compact, "Test Rival")
assert(opponentName.color[1] == 0.25 and opponentName.color[2] == 0.78 and opponentName.color[3] == 0.92)
local myRim, opponentRim = myName.parent.avatar.rim, opponentName.parent.avatar.rim
assert(myRim.width == 64 and opponentRim.width == myRim.width)
assert(myName.font == "GameFontHighlight_NoShadow" and opponentName.font == myName.font)
local opponentClass = CheckClassBadge(opponentName.parent, "MAGE", "Mage", "BOTTOMLEFT")
assert(opponentClass.width == opponentBadge.width and not FindText(opponentName.parent, "Mage"))
assert(myName.parent.highlight.bounds == myRim and opponentName.parent.highlight.bounds == opponentRim)
local playerPortrait = assert(FindRegion(compact, "atlas", "orc-male"))
local rivalPortrait = assert(FindRegion(compact, "atlas", "human-female"))
local function AssertFullPortrait(portrait, mirrored)
    local left, right, top, bottom = unpack(portrait.texcoords)
    assert(left == (mirrored and 1 or 0) and right == (mirrored and 0 or 1))
    assert(top == 0 and bottom == 1)
end
AssertFullPortrait(playerPortrait, false)
AssertFullPortrait(rivalPortrait, true)
local profile = MockRegion()
local profileAvatar = addon.CreateParticipantPortrait(profile)
profileAvatar:SetParticipant(first.opponent, nil, 58)
AssertFullPortrait(assert(FindRegion(profile, "atlas", "human-female")), false)
local profileBadge = CheckLevelLabel(assert(FindText(profile, 58)))
assert(profileBadge.anchor[2] == profileAvatar.rim and profileBadge.anchor[3] == "BOTTOMLEFT")
assert(profileAvatar.rim.width == myRim.width and myBadge.width == profileBadge.width)
assert(name.parent.avatar.rim.width == profileAvatar.rim.width)
assert(not profileAvatar.death and not profileAvatar.classBadge)
profileAvatar:SetParticipant(first.opponent, nil, 9)
assert(CheckLevelLabel(assert(FindText(profile, 9))) == profileBadge)
local previousWidth = profileBadge.width
pixelFactor, dividerScale = 0.8, 0.7
DisplayChanged()
assert(profileBadge.width ~= previousWidth)
CheckLevelLabel(assert(FindText(profile, 9)))
CheckLevelLabel(assert(FindText(compact, 51)))
CheckLevelLabel(assert(FindText(compact, 42)))
local function PortraitMarker(anchor, texture)
    for _, tile in ipairs({ myName.parent, opponentName.parent }) do
        local death = tile.avatar.death
        if death.shown and death.anchor[2] == anchor and FindRegion(death, "texture", texture) then
            return death
        end
    end
end
local function CenterMarker(texture)
    local icon = FindRegion(compact, "texture", texture)
    local marker = icon and icon.parent
    if marker and marker.parent.parent == compact and marker.anchor[1] == "TOP" then return marker end
end
local function CheckPortraitMarker(rim, texture, corner)
    local marker = assert(PortraitMarker(rim, texture))
    local x = corner == "TOPRIGHT" and -10 or 10
    assert(marker.anchor[3] == corner and marker.anchor[4] == x and marker.anchor[5] == -10)
    return marker
end
local swords, skull, shield = addon.swordsIconPath, addon.smallSkullIconPath, addon.defeatShieldPath
local victory = assert(CenterMarker(swords))
assert(victory.width == fullVictory.width and victory.parent.anchor[4] == 0 and not CenterMarker(shield))
assert(not FindRegion(victory, "atlas", "UI-HUD-UnitFrame-SmallCircle"))
local caption = assert(FindText(victory.parent, addon.L.winTooltip))
assert(victory.parent.height == -caption.anchor[3] + caption:GetStringHeight() and not victory.scripts.OnEnter)
assert(rivalPortrait.desaturated and not playerPortrait.desaturated)
local portraitDeath = CheckPortraitMarker(opponentRim, skull, "TOPLEFT")
assert(FindRegion(portraitDeath, "atlas", "UI-HUD-UnitFrame-SmallCircle"))
assert(portraitDeath.width == 20 and FindRegion(portraitDeath, "texture", skull).width == 14)
first.opponentRevived = true
compact:SetEncounter(first)
assert(portraitDeath.shown and not rivalPortrait.desaturated)
first.opponentRevived = nil
compact:SetEncounter(first)
assert(portraitDeath.shown and rivalPortrait.desaturated)
assert(not PortraitMarker(myRim, skull) and not PortraitMarker(opponentRim, swords))
faction = "Horde"
compact:SetEncounter(first)
AssertFullPortrait(rivalPortrait, true)
compact:SetEncounter(first)
AssertFullPortrait(rivalPortrait, true)
faction = "Alliance"
local open = assert(FindRegion(compact, "title", addon.L.openSkirmish))
local map = assert(FindRegion(compact, "title", addon.L.showOnMap))
assert(not FindText(compact, addon.L.openSkirmish) and not FindText(compact, addon.L.showOnMap))
assert(map.Icon.atlas == "Waypoint-MapPin-Untracked" and map.Icon.atlas == journalMap.Icon.atlas)
assert(map.anchor[1] == journalMap.anchor[1] and map.anchor[3] == journalMap.anchor[3])
local function CheckActions(...)
    for _, button in ipairs({ ... }) do
        assert(button.width == 32 and button.height == 32 and button.Icon.width == 16 and button.Icon.height == 16)
        assert(button.Icon.snapToGrid == false and button.Icon.texelBias == 0 and button.insets[1] == 4)
        assert(button.Icon.anchor[2] == button and button.Icon.anchor[4] == 0 and button.Icon.anchor[5] == 0)
        button.scripts.OnMouseDown(button)
        assert(button.Icon.anchor[4] == -2 and button.Icon.anchor[5] == -1)
        button.scripts.OnMouseUp(button)
        assert(button.Icon.anchor[4] == 0 and button.Icon.anchor[5] == 0)
    end
end
local inset = map.insets[1]
local mapToInfo = open.anchor[4] - open.width + inset - (map.anchor[4] - inset)
local dateToMap = map.anchor[4] - map.width + inset - FindText(compact, date("%x", first.time)).anchor[2]
assert(mapToInfo == dateToMap and mapToInfo == 6)
local reportAction = assert(FindRegion(compact, "title", addon.L.reportIssue))
local reportID
function addon.OpenIssueReport(id) reportID = id end
assert(reportAction.shown and reportAction.anchor[4] - reportAction.width + inset - (open.anchor[4] - inset) == 6)
reportAction.scripts.OnClick()
assert(reportID == first.skirmishID)
card:SetSkirmish(large, "Player-test", true, first.skirmishID)
local fullReport = assert(FindRegion(card, "title", addon.L.reportIssue))
CheckActions(map, journalMap, open, reportAction, fullReport)
reportID = nil
fullReport.scripts.OnClick()
assert(reportID == first.skirmishID)
card:SetSkirmish(large, "Player-test", true, "rebound")
fullReport.scripts.OnClick()
assert(reportID == "rebound")
card:SetSkirmish(nil)
fullReport.scripts.OnClick()
assert(reportID == "rebound")
open.scripts.OnClick()
assert(openedSkirmish == "battle-one")
addon.ShowEncounterWaypoint = function(encounter) mapped = encounter; return true end
map.scripts.OnClick()
assert(openedMap and mapped == first)

compact:SetEncounter({ skirmishID = "battle-loss", contributionLosses = 1, playerDeathIndex = 1 })
assert(not GameTooltip.shown and not CenterMarker(swords))
local defeat = assert(CenterMarker(shield))
assert(not FindRegion(defeat, "atlas", "UI-HUD-UnitFrame-SmallCircle"))
assert(not CenterMarker(skull))
assert(FindText(defeat.parent, addon.L.lossTooltip) and not defeat.scripts.OnEnter)
CheckPortraitMarker(myRim, skull, "TOPRIGHT")
assert(not PortraitMarker(opponentRim, swords) and defeat.parent.anchor[4] == 0)
compact:SetEncounter({ skirmishID = "win-while-dead", contributionWins = 1, playerDeathIndex = 1, opponentDeathIndex = 2 })
assert(not GameTooltip.shown and CenterMarker(swords) and not CenterMarker(shield))
CheckPortraitMarker(myRim, skull, "TOPRIGHT")
CheckPortraitMarker(opponentRim, skull, "TOPLEFT")
portraitDeath.scripts.OnEnter(portraitDeath)
assert(GameTooltip.shown and GameTooltip.title == addon.L.portraitDeath)
compact:SetEncounter({ skirmishID = "player-casualty", playerDeathIndex = 1 })
assert(not GameTooltip.shown and not CenterMarker(swords) and not CenterMarker(shield))
assert(PortraitMarker(myRim, skull) and not PortraitMarker(opponentRim, skull))
local noCreditMark = assert(FindText(compact, "–"))
assert(noCreditMark.parent.shown and FindText(noCreditMark.parent.parent, addon.L.noRivalCredit))
noCreditMark.parent.scripts.OnEnter(noCreditMark.parent)
assert(GameTooltip.shown and GameTooltip.title == addon.L.noRivalCreditHint)
compact:SetEncounter({ skirmishID = "battle-two" })
assert(not GameTooltip.shown and noCreditMark.parent.shown)
assert(not PortraitMarker(myRim, skull) and not PortraitMarker(opponentRim, skull))
assert(not FindText(compact, 51) and not FindText(compact, 42) and not map.shown)
open.scripts.OnClick()
assert(openedSkirmish == "battle-two")
reportAction.scripts.OnClick()
assert(reportID == "battle-two")
compact:SetEncounter({ skirmishID = "bg:22", origin = "battleground", zone = "Warsong Gulch" })
local warsong = "Warsong Gulch  |cffc9b8a2· " .. addon.L.battleground .. "|r"
assert(FindText(compact, warsong))
card:SetSkirmish({ allies = large.allies, enemies = large.enemies, events = {},
    origin = "battleground", zone = "Warsong Gulch" }, "Player-test", false, "bg:22")
assert(FindText(card, warsong))
fullReport.scripts.OnClick()
assert(reportID == "bg:22")
local loadedSelfPortrait
function SetPortraitTexture(_, unit, disableMasking)
    assert(unit == "player" and disableMasking)
    loadedSelfPortrait = true
end
local unitRace = UnitRace
UnitRace = nil
compact:SetEncounter({ direction = "killsAgainstThem", honorableKills = 1 }, { displayName = "Legacy Rival" })
CheckRewards(compact, "1", "0", 463450)
assert(FindText(compact, "Legacy Rival") and loadedSelfPortrait and not open.shown)
UnitRace = unitRace
assert(rivalPortrait.texture == "Interface\\Icons\\INV_Misc_QuestionMark")
assert(rivalPortrait.texcoords[1] < rivalPortrait.texcoords[2])
assert(not CenterMarker(swords) and noCreditMark.parent.shown)
local rivalSummary = assert(addon.Ledger.RivalSkirmishes(addon.db, duelGUID)[1])
compact:SetEncounter(rivalSummary, nil, duelGUID)
assert(FindText(compact, addon.FormatRivalCounters(2, 1, false, 0)))
assert(not CenterMarker(swords) and not CenterMarker(shield))
compact:SetEncounter({ contributionLosses = 2 })
assert(FindText(compact, addon.L.resultCount:format(addon.L.lossTooltip, 2)) and CenterMarker(shield))
compact:SetEncounter({ manual = true, direction = "killsAgainstThem" })
assert(FindText(compact, addon.L.qualifiedOutcome:format(addon.L.manual, addon.L.winTooltip)))
compact:SetEncounter({ outcome = "loss" })
assert(FindText(compact, addon.L.legacyResult) and CenterMarker(shield))
compact:SetEncounter(first)
AssertFullPortrait(rivalPortrait, true)
compact:SetEncounter(nil)
assert(not compact.shown)
print("Compact skirmish factions, team outcomes, casualties and actions checks passed")

local rivalID = "Player-sparse"
local knownRival = addon.Ledger.Add(addon.db, rivalID, "Sparse Rival")
knownRival.class, knownRival.classLabel, knownRival.race, knownRival.sex = "ROGUE", "Rogue", "scourge", 2
local self = { id = "Player-self", name = "Local Player", isSelf = true, level = 31 }
local opponent = { id = rivalID, rivalID = rivalID, name = knownRival.displayName }
local older = { time = 10, allies = { self }, enemies = { opponent }, events = {
    { kind = "kill", actorID = rivalID, targetID = self.id },
} }
local observed = { time = 20, allies = { self }, enemies = {
    { id = rivalID, rivalID = rivalID, name = knownRival.displayName, level = 32, class = "WARRIOR", classLabel = "Warrior" },
}, events = {} }
addon.Ledger.SaveSkirmish(addon.db, "sparse", older)
addon.Ledger.SaveSkirmish(addon.db, "observed", observed)
card:SetSkirmish(older)
local fullRival = assert(FindText(card, "Sparse Rival")).parent
local classBadge = CheckClassBadge(fullRival, "ROGUE", "Rogue", "BOTTOMLEFT")
assert(not FindText(card, "Rogue") and not FindText(card, "Mage"))
assert(FindRegion(fullRival, "atlas", "scourge-male") and not FindText(fullRival, 32) and not fullRival.avatar.death.shown)
local history = addon.RivalEncounters(addon.db, rivalID)
compact:SetEncounter(history[2], knownRival, rivalID)
assert(FindRegion(compact, "atlas", "human-female") and FindRegion(compact, "atlas", "scourge-male"))
assert(not FindText(compact, 32) and not FindText(compact, "~32") and not history[2].rivalLevel and not opponent.level)
compact:SetEncounter(history[1], knownRival, rivalID)
assert(FindText(compact, 32) and not FindText(compact, "~32"))
card:SetSkirmish(observed)
assert(CheckClassBadge(fullRival, "WARRIOR", "Warrior", "BOTTOMLEFT") == classBadge)
assert(not FindText(card, "Warrior") and not FindText(card, "~32"))
local unclassified = { id = "unclassified", name = "Longname Extraordinarilylongsurname", level = 54 }
card:SetSkirmish({ allies = older.allies, enemies = { unclassified }, events = {} })
assert(FindText(fullRival, unclassified.name).maxLines == 2 and not classBadge.shown)
local allyTile = assert(FindText(card, "Local Player")).parent
local allyIcon = CheckClassBadge(allyTile, "MAGE", "Mage", "BOTTOMRIGHT")
assert(allyIcon.anchor[3] == "BOTTOMRIGHT")
print("Sparse histories use known identity and display recorded levels only")

local skullLevelAtlas = "ui-hud-nameplates-levelindicator-skull"
observed.enemies[1].level = -1
card:SetSkirmish(observed)
assert(FindRegion(fullRival, "atlas", skullLevelAtlas) and not FindText(fullRival, -1))
compact:SetEncounter({ rivalLevel = -1 }, knownRival, rivalID)
assert(FindRegion(compact, "atlas", skullLevelAtlas) and not FindText(compact, -1))
compact:SetEncounter({ rivalLevel = 53 }, knownRival, rivalID)
assert(FindText(compact, 53) and not FindRegion(compact, "atlas", skullLevelAtlas))
compact:SetEncounter({}, knownRival, rivalID)
assert(not FindText(compact, 53) and not FindRegion(compact, "atlas", skullLevelAtlas))
print("Numeric, skull-level, and unknown badges survive card recycling")

-- Drive both journal entry points, then exercise the profile's stats and
-- latest card after late evidence, removal and data reset.
local function CheckBookLifecycle()
    local createFrame = CreateFrame
    local book, shortcut, openProfile, sideTabs, rivalList, query, profileTabs
    local scrollFrames, reveals, opened, closed, settingsOpened = {}, 0, 0, 0, 0
    local rankProgress, lifetime = { renownLevel = 0, maxLevel = 14, renownReputationEarned = 40,
        renownLevelThreshold = 100 }, 121
    PVP_RANK_0_NAME = "Unranked"
    C_MajorFactions = { GetMajorFactionProgressionInfo = function() return rankProgress end }
    function GetPVPLifetimeStats() return lifetime end
    local played, matchWins, reordered, skipWins = "12", "5", false, false
    function GetStatisticsCategoryList() return { [2] = 77, [5] = 88, [7] = 77 } end
    function GetCategoryNumAchievements(category) return category == 77 and 3 or 1 end
    function GetStatistic(category, index)
        if category == 88 then error("temporarily unavailable") end
        if index == 1 then return "1000", false, 841 end
        if (index == 2) ~= reordered then return played, false, 839 end
        return matchWins, skipWins, 840
    end
    ColoredProgressBarMixin = {}
    local originalFaction = UnitFactionGroup
    local faction
    function UnitFactionGroup() return faction end
    UIParent, Minimap = MockRegion(), MockRegion()
    Minimap:SetSize(120, 120)
    function Minimap:GetFrameLevel() return 1 end
    function Minimap:GetWidth() return self.width end
    function Minimap:GetHeight() return self.height end
    UISpecialFrames, StaticPopupDialogs = {}, {}
    SOUNDKIT = { UI_PROFESSIONS_WINDOW_OPEN = 1, UI_PROFESSIONS_WINDOW_CLOSE = 2 }
    sideTabs = {}
    tinsert, BACK = table.insert, "Back"
    function PlaySound(sound)
        if sound == SOUNDKIT.UI_PROFESSIONS_WINDOW_OPEN then opened = opened + 1 end
        if sound == SOUNDKIT.UI_PROFESSIONS_WINDOW_CLOSE then closed = closed + 1 end
    end
    function PanelTemplates_SetNumTabs(parent)
        parent.Tabs = {}
        profileTabs = parent.Tabs
        for _, child in ipairs(parent.children) do
            if child.template == "PanelTopTabButtonTemplate" then table.insert(parent.Tabs, child) end
        end
    end
    function PanelTemplates_SetTab(parent, id) parent.selectedTab = id end
    function PanelTemplates_GetSelectedTab(parent) return parent.selectedTab end
    function PanelTemplates_TabResize(tab, _, _, _, maximum)
        tab:SetWidth(math.min(tab:GetStringWidth() + 20, maximum or math.huge))
    end
    function StaticPopup_Hide() end
    function addon.OpenSettings() settingsOpened = settingsOpened + 1 end
    function addon.CreateRivalList(parent, selectRival)
        openProfile = selectRival
        rivalList = MockRegion(parent)
        function rivalList:SetRivals(entries, selected)
            self.entries, self.selected = entries, selected
        end
        function rivalList:ScrollToRival(id)
            assert(self.selected == id and book:IsShown())
            for index, entry in ipairs(self.entries) do
                if entry.id == id then
                    self.scroll = index
                    reveals = reveals + 1
                    return
                end
            end
            error("Reveal requires a rival in the visible list")
        end
        function rivalList:ScrollToBegin() self.scroll = 0 end
        return rivalList, MockRegion(parent)
    end
    function CreateFrame(frameType, frameName, parent, template)
        local frame = createFrame(frameType, frameName, parent, template)
        function frame:GetName() return frameName end
        function frame:GetWidth() return self.width or 0 end
        function frame:GetHeight() return self.height or 0 end
        function frame:GetFrameLevel() return 1 end
        function frame:IsShown() return self.shown end
        function frame:IsVisible()
            local current = self
            while current do
                if not current.shown then return false end
                current = current.parent
            end
            return true
        end
        function frame:SetID(id) self.id = id end
        function frame:GetID() return self.id end
        function frame:GetVerticalScroll() return self.scroll or 0 end
        function frame:SetVerticalScroll(value) self.scroll = value end
        if template == "SearchBoxTemplate" then
            query = frame
            frame:SetText("")
            local setText = frame.SetText
            function frame:SetText(value)
                local changed = self:GetText() ~= value
                setText(self, value)
                if changed and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end
            end
        end
        if template == "ScrollFrameTemplate" then
            frame.ScrollBar = MockRegion(frame)
            function frame:SetScrollChild(content) self.content = content end
            scrollFrames[#scrollFrames + 1] = frame
        end
        if template == "PanelTopTabButtonTemplate" then
            frame.LeftActive, frame.MiddleActive, frame.RightActive = MockRegion(), MockRegion(), MockRegion()
        end
        if template == "LargeSideTabButtonTemplate" then
            frame.Icon = MockRegion(frame)
            frame.SetCustomOnMouseUpHandler = frame.SetOnClickHandler
            function frame:SetChecked(checked) self.checked = checked end
            sideTabs[#sideTabs + 1] = frame
        end
        if template == "ColoredProgressBarTemplate" then
            function frame:SetFillPercent(fill) self.fill = fill end
        end
        if frameName == "NamesInRedMinimapButton" then shortcut = frame end
        if frameName == "NamesInRedRivalBook" then
            book = frame
            local portrait = MockRegion(frame)
            function frame:GetPortrait() return portrait end
            function frame:SetShown(shown)
                if self.shown == shown then return end
                self.shown = shown
                local handler = self.scripts[shown and "OnShow" or "OnHide"]
                if handler then handler(self) end
            end
            frame.PortraitContainer = MockRegion(frame)
            frame.Bg, frame.TopTileStreaks = MockRegion(frame), MockRegion(frame)
        end
        return frame
    end

    directBattle.rewards = { [duelGUID] = { honorableKills = 1, honor = 5 } }
    addon.RecordSkirmish(duelRef, directBattle)
    for index = 1, 40 do
        addon.Ledger.Add(addon.db, "Player-test-row" .. index, ("Alpha Row %02d"):format(index))
    end
    local rawHistory = {}
    for index = 1, 8 do rawHistory[index] = { time = index } end
    addon.db.rivals[duelGUID].encounters = rawHistory
    bookLogin({ UnregisterEvent = function() end })
    assert(SLASH_NAMESINREDOPEN1 == "/nir")
    local slash = assert(SlashCmdList.NAMESINREDOPEN)
    slash("")
    local openedBook = book
    assert(book:IsShown() and opened == 1 and closed == 0)
    assert(#sideTabs == 5 and sideTabs[1].checked and sideTabs[1].tooltipText == addon.L.overviewView)
    assert(sideTabs[1].Icon.texture == "Interface\\Icons\\Achievement_General")
    assert(sideTabs[2].tooltipText == addon.L.rivalsView and sideTabs[3].tooltipText == addon.L.recentView)
    assert(sideTabs[4].tooltipText == addon.L.battlegroundJournal and sideTabs[4].anchor[2] == sideTabs[3])
    assert(sideTabs[5].tooltipText == addon.L.battlegroundHistory and sideTabs[5].anchor[2] == sideTabs[4])
    assert(sideTabs[2].anchor[2] == sideTabs[1] and sideTabs[3].anchor[2] == sideTabs[2])
    assert(reveals == 0 and FindText(book, addon.L.overviewTotal).parent:IsVisible())
    local overview = FindText(book, addon.L.overviewTotal).parent.parent.parent
    assert(book:GetWidth() == 812 and book:GetHeight() == 670)
    assert(overview:GetWidth() == 800 and overview:GetHeight() == 600)
    assert(overview.anchor[2] == 5 and overview.anchor[3] == -65)
    assert(FindText(overview, "Unranked") and FindText(overview, "121"))
    addon.db.recordedHonor = 54321
    addon.RefreshBook()
    local honorMetric = FindText(overview, addon.L.overviewHonor).parent
    assert(FindText(honorMetric, "54321"))
    honorMetric.scripts.OnEnter(honorMetric)
    assert(tooltipLines[#tooltipLines] == addon.L.overviewRecordedHonor)
    honorMetric.scripts.OnLeave(honorMetric)
    local progress = assert(FindRegion(overview, "template", "ColoredProgressBarTemplate"))
    assert(progress.fill == 0.4 and not progress.text)
    progress.scripts.OnEnter(progress)
    assert(GameTooltip.title == addon.L.overviewRankProgress and tooltipLines[#tooltipLines] == "40 / 100")
    progress.scripts.OnLeave(progress)
    lifetime, rankProgress.maxLevel, rankProgress.renownLevel = 122, 14, 14
    overview.scripts.OnEvent(overview, "PLAYER_PVP_KILLS_CHANGED", "target")
    assert(FindText(overview, "121"))
    overview.scripts.OnEvent(overview, "PLAYER_PVP_KILLS_CHANGED", "player")
    assert(FindText(overview, "122") and progress.fill == 1)
    progress.scripts.OnEnter(progress)
    assert(tooltipLines[#tooltipLines] == addon.L.overviewMaxRank)
    progress.scripts.OnLeave(progress)
    local wins = FindText(overview, addon.L.wins).parent
    local playedMetric = FindText(overview, addon.L.overviewTotal).parent
    local losses = FindText(overview, addon.L.losses).parent
    assert(FindText(wins, "5") and FindText(playedMetric, "12") and FindText(losses, "7"))
    wins.scripts.OnEnter(wins)
    assert(tooltipLines[#tooltipLines] == addon.L.overviewWinRate:format(100 * 5 / 12))
    wins.scripts.OnLeave(wins)
    losses.scripts.OnEnter(losses)
    assert(tooltipLines[#tooltipLines] == addon.L.overviewLossesHint)
    losses.scripts.OnLeave(losses)
    assert(loadfile("NamesInRed/BattlegroundArchive.lua"))("NamesInRed", addon)
    -- Local results must not override or supplement client-counted non-wins.
    do
        local archive, summary = addon.db.battlegroundArchive, addon.db.battlegroundSummary
        addon.db.battlegroundArchive = { saved = { map = 489, localTeam = 1, winner = 0 } }
        local cache = addon.RebuildBattlegroundSummary(addon.db)
        assert(cache.maps[489].losses == 1)
        played, matchWins = 8, 4
        overview.scripts.OnEvent(overview, "CRITERIA_UPDATE")
        assert(FindText(wins, "4") and FindText(playedMetric, "8") and FindText(losses, "4"))
        wins.scripts.OnEnter(wins)
        assert(tooltipLines[#tooltipLines] == addon.L.overviewWinRate:format(50))
        wins.scripts.OnLeave(wins)
        played, matchWins = 0, 0
        overview.scripts.OnEvent(overview, "CRITERIA_UPDATE")
        assert(FindText(wins, "0") and FindText(playedMetric, "0") and FindText(losses, "0"))
        for _, case in ipairs({
            { 4, 4, "0" }, { 4, 0, "4" }, { 4, -1, "—" }, { 4.5, 2, "—" },
            { math.huge, 2, "—" }, { 4, secret, "—" },
        }) do
            played, matchWins = case[1], case[2]
            overview.scripts.OnEvent(overview, "CRITERIA_UPDATE")
            assert(FindText(losses, case[3]))
        end
        played, matchWins = nil, secret
        overview.scripts.OnEvent(overview, "CRITERIA_UPDATE")
        assert(FindText(wins, "—") and FindText(playedMetric, "—") and FindText(losses, "—"))
        addon.db.battlegroundArchive, addon.db.battlegroundSummary = archive, summary
    end
    played, matchWins, reordered = "13", "6", true
    overview.scripts.OnEvent(overview, "CRITERIA_UPDATE")
    assert(FindText(wins, "6") and FindText(playedMetric, "13") and FindText(losses, "7"))
    played, matchWins = "--", "0"
    overview.scripts.OnEvent(overview, "CRITERIA_UPDATE")
    assert(FindText(wins, "0") and FindText(playedMetric, "—") and FindText(losses, "—"))
    played, matchWins = secret, "7"
    overview.scripts.OnEvent(overview, "CRITERIA_UPDATE")
    assert(FindText(wins, "7") and FindText(playedMetric, "—") and FindText(losses, "—"))
    played, matchWins = "4", "5"
    overview.scripts.OnEvent(overview, "CRITERIA_UPDATE")
    assert(FindText(losses, "0"))
    wins.scripts.OnEnter(wins)
    assert(tooltipLines[#tooltipLines] == addon.L.overviewWinRateUnavailable)
    wins.scripts.OnLeave(wins)
    played, matchWins, skipWins = "14", "7", true
    overview.scripts.OnEvent(overview, "CRITERIA_UPDATE")
    assert(FindText(wins, "—") and FindText(playedMetric, "14") and FindText(losses, "—"))
    book:Hide()
    played, matchWins, skipWins = "15", "8", false
    slash("")
    assert(FindText(wins, "8") and FindText(playedMetric, "15") and FindText(losses, "7"))
    wins.scripts.OnEnter(wins)
    assert(tooltipLines[#tooltipLines] == addon.L.overviewWinRate:format(100 * 8 / 15))
    wins.scripts.OnLeave(wins)
    -- Keep the window lifecycle counters used below relative to first open.
    opened, closed = opened - 1, closed - 1
    faction, rankProgress.renownLevel = "Alliance", 0
    local oldAtlasInfo = C_Texture.GetAtlasInfo
    local rankAtlas = "UI-Character-Info-Honor-Icon-Alliance"
    C_Texture.GetAtlasInfo = function(atlas)
        if atlas == rankAtlas then return { width = 72, height = 84 } end
        return oldAtlasInfo(atlas)
    end
    overview.scripts.OnEvent(overview, "UPDATE_FACTION")
    assert(sideTabs[1].Icon.texture == "Interface/ICONS/INV_SideTab_Honor_Alliance_c60")
    local art = assert(FindRegion(overview, "texture", "Interface\\AddOns\\NamesInRed\\Art\\AllianceOverview.tga"))
    assert(art.parent.bounds == overview and art.parent.parent == overview)
    assert(art.texcoords[2] == 1448 / 2048 and art.texcoords[4] == 1086 / 2048)
    assert(FindText(art.parent, addon.L.overviewBattlegroundStats))
    local allianceTitle = assert(FindText(art.parent, "Unranked"))
    assert(allianceTitle.font == "GameFontNormalLarge2" and allianceTitle.maxLines == 2)
    assert(math.abs(-allianceTitle.anchor[5] + allianceTitle.height / 2 - (434 * (800 / 1448) + 1.5)) < 0.001)
    for label, amount in pairs({ [addon.L.overviewHonor] = "54321", [addon.L.honorableKills] = "122" }) do
        local heading = assert(FindText(art.parent, label))
        local number = assert(FindText(heading.parent, amount))
        assert(heading.maxLines == 2 and heading.anchor[1] == "TOP" and not heading.anchor[2])
        assert(number.anchor[2] == heading and number.anchor[3] == "BOTTOM" and number.anchor[5] == 2)
    end
    local rankBadge = assert(FindRegion(art.parent, "atlas", rankAtlas))
    assert(math.abs(rankBadge.width / rankBadge.height - 72 / 84) < 0.00001)
    assert(not FindRegion(overview, "template", "ColoredProgressBarTemplate"))
    assert(not FindRegion(art.parent, "texture", addon.swordsIconPath) and not FindRegion(art.parent, "texture", addon.defeatStatIconPath))
    for label, x in pairs({ [addon.L.wins] = 286, [addon.L.overviewTotal] = 724, [addon.L.losses] = 1163 }) do
        local heading = assert(FindText(art.parent, label))
        local anchor = heading.parent.anchor
        assert(anchor[2] == art.parent and math.abs(anchor[4] - x * 800 / 1448) < 0.00001)
        local number = assert(FindRegion(heading.parent, "font", "GameFontHighlightHuge2"))
        assert(heading.font == "GameFontNormal" and number.anchor[2] == heading and number.anchor[5] == 0)
    end
    local fill = assert(FindRegion(art.parent, "texture", "Interface\\AddOns\\NamesInRed\\Art\\AllianceProgressFill.tga"))
    local artProgress, mask = fill.parent, assert(fill.mask)
    assert(mask.texture == "Interface\\AddOns\\NamesInRed\\Art\\AllianceProgressMask.tga")
    local glint = assert(FindRegion(artProgress, "texture", "Interface\\AddOns\\NamesInRed\\Art\\OverviewProgressGlint.tga"))
    assert(glint.mask.bounds == fill and glint.mask.texture == fill.texture)
    local originalFillAnchor, originalFillWidth, originalFillUV = fill.anchor, fill.width, fill.texcoords
    local function CheckFill(percent, tip)
        assert(fill.shown == (percent > 0) and fill.anchor == originalFillAnchor
            and fill.width == originalFillWidth and fill.texcoords == originalFillUV)
        assert(glint.shown == fill.shown)
        if percent > 0 then
            assert(mask.anchor[1] == "TOPRIGHT" and mask.anchor[2] == fill and mask.anchor[3] == "TOPLEFT")
            assert(math.abs(mask.anchor[4] - fill.width * percent / 100) < 0.00001 and mask.width > fill.width)
            assert(glint.anchor[1] == "TOPRIGHT" and glint.anchor[2] == fill and glint.anchor[3] == "TOPLEFT")
            assert(glint.anchor[4] == mask.anchor[4])
            assert(math.abs(glint.alpha - math.min(1, mask.anchor[4] / glint.width)) < 0.00001)
        end
        assert(GameTooltip.title == addon.L.overviewRankProgress and tooltipLines[#tooltipLines] == tip)
    end
    artProgress.scripts.OnEnter(artProgress)
    CheckFill(40, "40 / 100")
    local longTitle = "Верховный главнокомандующий объединёнными силами Альянса"
    local originalGetText, originalSex, originalRanks = GetText, UnitSex, Enum.PvPRanks
    Enum.PvPRanks = { Rank_1 = 10 }
    function UnitSex() return 3 end
    function GetText(key, sex)
        assert(sex == 3)
        return key == "PVP_RANK_23_1" and longTitle or ("Localized " .. key)
    end
    C_Texture.GetAtlasInfo = function() return { width = 72, height = 84 } end
    for rank = 0, 14 do
        addon.SetOverviewDebugValue("rank", rank)
        local expectedTitle = rank == 0 and "Unranked"
            or rank == 14 and longTitle or ("Localized PVP_RANK_%d_1"):format(9 + rank)
        local expectedAtlas = rank == 0 and rankAtlas or ("UI-Character-Info-Honor-Icon-%d"):format(rank)
        assert(allianceTitle.text == expectedTitle and rankBadge.atlas == expectedAtlas)
        CheckFill(40, "40 / 100")
    end
    for _, percent in ipairs({ 0, 1, 10, 25, 50, 75, 99, 100 }) do
        addon.SetOverviewDebugValue("rankprogress", percent)
        CheckFill(percent, addon.L.overviewTestProgress:format(percent))
        assert(allianceTitle.text == longTitle and allianceTitle.wordWrap and allianceTitle.maxLines == 2)
    end
    overview.scripts.OnEvent(overview, "PLAYER_PVP_RANK_CHANGED")
    CheckFill(100, addon.L.overviewTestProgress:format(100))
    assert(allianceTitle.text == longTitle)
    addon.SetOverviewDebugValue("rank", nil)
    assert(allianceTitle.text == "Unranked" and rankBadge.atlas == rankAtlas)
    CheckFill(100, addon.L.overviewTestProgress:format(100))
    addon.SetOverviewDebugValue("rank", 14)
    addon.SetOverviewDebugValue("rankprogress", nil)
    assert(allianceTitle.text == longTitle and rankProgress.renownLevel == 0)
    CheckFill(40, "40 / 100")
    rankProgress.renownLevel = 14
    overview.scripts.OnEvent(overview, "PLAYER_PVP_RANK_CHANGED")
    CheckFill(100, addon.L.overviewMaxRank)
    rankProgress.renownLevel, rankProgress.renownLevelThreshold = 0, nil
    overview.scripts.OnEvent(overview, "PLAYER_PVP_RANK_CHANGED")
    CheckFill(0, addon.L.overviewUnavailable)
    rankProgress.renownLevelThreshold = 100
    addon.SetOverviewDebugValue("rank", nil)
    overview:Hide()
    addon.SetOverviewDebugValue("rankprogress", 25)
    CheckFill(40, "40 / 100")
    overview:Show()
    overview:RefreshCharacter()
    CheckFill(25, addon.L.overviewTestProgress:format(25))
    addon.SetOverviewDebugValue("rankprogress", nil)
    local hordeTitle = "Верховный вождь Орды"
    local allianceTotal = FindText(art.parent, addon.L.overviewTotal)
    local hordeArt = "Interface\\AddOns\\NamesInRed\\Art\\HordeOverview.tga"
    local hordeFill = "Interface\\AddOns\\NamesInRed\\Art\\HordeProgressFill.tga"
    function GetText(key, sex)
        assert(sex == 3)
        if key == "PVP_RANK_22_0" or key == "PVP_RANK_23_0" then return hordeTitle end
        return "Alliance Rank"
    end
    addon.SetOverviewDebugValue("overviewfaction", "Horde")
    assert(sideTabs[1].Icon.texture == "Interface/ICONS/INV_SideTab_Honor_Horde_c60")
    assert(FindRegion(overview, "texture", hordeArt) == art and FindRegion(overview, "texture", hordeFill) == fill)
    assert(FindText(art.parent, addon.L.overviewTotal) == allianceTotal and fill.mask == mask)
    assert(FindRegion(art.parent, "atlas", "UI-Character-Info-Honor-Icon-Horde") == rankBadge)
    rankProgress.renownLevel = 13
    overview.scripts.OnEvent(overview, "PLAYER_PVP_RANK_CHANGED")
    assert(allianceTitle.text == hordeTitle and UnitFactionGroup("player") == "Alliance")
    assert(addon.ReadOverviewCharacter().rankTitle == "Alliance Rank")
    addon.SetOverviewDebugValue("rank", 14)
    CheckFill(40, "40 / 100")
    assert(FindText(art.parent, hordeTitle) == allianceTitle and rankBadge.atlas == "UI-Character-Info-Honor-Icon-14")
    addon.SetOverviewDebugValue("rankprogress", 0)
    CheckFill(0, addon.L.overviewTestProgress:format(0))
    addon.SetOverviewDebugValue("rankprogress", 75)
    CheckFill(75, addon.L.overviewTestProgress:format(75))
    addon.SetOverviewDebugValue("rank", nil)
    addon.SetOverviewDebugValue("overviewfaction", nil)
    assert(sideTabs[1].Icon.texture == "Interface/ICONS/INV_SideTab_Honor_Alliance_c60")
    assert(allianceTitle.text == "Alliance Rank" and art.texture:match("AllianceOverview%.tga$"))
    CheckFill(75, addon.L.overviewTestProgress:format(75))
    addon.SetOverviewDebugValue("rankprogress", nil)
    rankProgress.renownLevel = 0
    artProgress.scripts.OnLeave(artProgress)

    for _, missing in ipairs({ hordeArt, hordeFill }) do
        faction = nil
        overview.scripts.OnEvent(overview, "UPDATE_FACTION")
        unavailableTexture, faction = missing, "Horde"
        overview.scripts.OnEvent(overview, "UPDATE_FACTION")
        assert(FindRegion(overview, "template", "ColoredProgressBarTemplate") == progress)
        assert(progress.fill == 0.4 and not art.parent:IsVisible())
        unavailableTexture = nil
    end
    faction = "Alliance"
    GetText, UnitSex, Enum.PvPRanks = originalGetText, originalSex, originalRanks
    PVP_RANK_0_NAME = longTitle
    addon.db.recordedHonor = 1234567890123456
    overview.scripts.OnEvent(overview, "UPDATE_FACTION")
    assert(FindRegion(overview, "texture", "Interface\\AddOns\\NamesInRed\\Art\\AllianceOverview.tga") == art)
    assert(FindRegion(overview, "texture", "Interface\\AddOns\\NamesInRed\\Art\\AllianceProgressFill.tga") == fill)
    assert(FindText(art.parent, longTitle).wordWrap)
    assert(FindText(art.parent, "1234567890123456"))
    addon.db.recordedHonor = 54321
    PVP_RANK_0_NAME = "Unranked"
    C_Texture.GetAtlasInfo = oldAtlasInfo
    faction = nil
    overview.scripts.OnEvent(overview, "UPDATE_FACTION")
    assert(FindRegion(overview, "template", "ColoredProgressBarTemplate") and not art.parent:IsVisible())
    UnitFactionGroup = originalFaction
    slash("")
    assert(sideTabs[1].checked and reveals == 0 and opened == 1)
    sideTabs[2].scripts.OnClick(sideTabs[2], "LeftButton", true)
    assert(rivalList.selected == duelGUID and reveals == 1 and rivalList.scroll > 40)
    assert(rivalList.entries[1].name == "Alpha Row 01" and FindText(book, "Reciprocal Rival"))
    slash("")
    assert(book == openedBook and opened == 1 and closed == 0 and reveals == 1)

    query:SetText("Reciprocal")
    profileTabs[2].scripts.OnClick(profileTabs[2])
    local details = scrollFrames[1]
    assert(details:GetHeight() == 542 and scrollFrames[2]:GetHeight() == 542)
    assert(scrollFrames[3]:GetHeight() == 544 and scrollFrames[4]:GetHeight() == 544)
    assert(scrollFrames[3]:GetWidth() == 738 and scrollFrames[4]:GetWidth() == 738)
    assert(#profileTabs == 3 and profileTabs[3]:GetText() == addon.L.rivalBattlesTab)
    do
        assert(not FindText(details, addon.L.personalScore))
        local firstCard = details.content.children[1]
        local content = firstCard.parent
        local count = #addon.RivalEncounters(addon.db, duelGUID)
        local height, gap = firstCard:GetHeight(), 8
        assert(height == addon.compactEncounterCardHeight)
        assert(content:GetHeight() == count * (height + gap) - gap)
        assert(content.children[2].anchor[3] == -(height + gap))
        details:SetVerticalScroll(content:GetHeight())
        addon.RefreshBook()
        assert(details:GetVerticalScroll() == content:GetHeight() - details:GetHeight())
        local lastY = -(count - 1) * (height + gap)
        local lastVisible
        for _, child in ipairs(content.children) do
            if child:IsShown() and child.anchor[3] == lastY then lastVisible = child end
        end
        assert(lastVisible and lastVisible:GetHeight() == height)
    end
    details:SetVerticalScroll(160)
    local chosenTab = profileTabs[2]
    shortcut.scripts.OnClick(shortcut, "LeftButton")
    assert(not book:IsShown() and closed == 1)
    local newer = "Player-newer"
    addon.RecordEncounter(newer, "Newer Rival", "killsAgainstThem", { time = 200 })
    shortcut.scripts.OnClick(shortcut, "LeftButton")
    assert(book == openedBook and book:IsShown() and opened == 2 and reveals == 1)
    assert(query:GetText() == "Reciprocal" and chosenTab.SelectedHighlight.shown)
    assert(details:IsVisible() and details:GetVerticalScroll() == 160 and rivalList.selected == duelGUID)
    shortcut.scripts.OnClick(shortcut, "RightButton")
    assert(settingsOpened == 1 and book:IsShown())

    profileTabs[1].scripts.OnClick(profileTabs[1])
    local openFight = assert(FindRegion(book, "title", addon.L.openSkirmish))
    openFight.scripts.OnClick(openFight)
    local linkedBattle = assert(FindRegion(book, "skirmish", directBattle))
    assert(linkedBattle.reportRef == duelRef)
    shortcut.scripts.OnClick(shortcut, "LeftButton")
    slash("")
    slash("")
    assert(book == openedBook and opened == 3 and closed == 2 and reveals == 1)
    assert(FindRegion(book, "skirmish", directBattle) == linkedBattle and query:GetText() == "Reciprocal")
    local backButton = assert(FindText(book, BACK))
    backButton.scripts.OnClick(backButton)
    query:SetText("")
    assert(rivalList.selected == duelGUID)
    rivalList.scroll = 33
    addon.RecordEncounter(newer, "Newer Rival", "deathsToThem", { time = 201 })
    slash("")
    assert(rivalList.selected == duelGUID and rivalList.scroll == 33 and reveals == 1)
    addon.db.unassignedRewards = { honorableKills = 1, honor = 4 }
    local journalTab = sideTabs[3]
    journalTab.scripts.OnClick(journalTab, "LeftButton", true)
    local legacyHeading = "Rewards without a skirmish"
    local function HasLegacyHeading(region)
        if type(region.text) == "string" and region.text:find(legacyHeading, 1, true) then return true end
        for _, child in ipairs(region.children) do if HasLegacyHeading(child) then return true end end
    end
    assert(not HasLegacyHeading(book) and addon.L.unassignedRewards == nil)
    local totals = addon.Ledger.JournalRewards(addon.db)
    assert(totals.unassignedHK == 1 and totals.unassignedHonor == 4)
    addon.db.unassignedRewards = nil
    sideTabs[1].scripts.OnClick(sideTabs[1], "LeftButton", true)
    assert(sideTabs[1].checked and not rivalList:IsVisible())
    sideTabs[2].scripts.OnClick(sideTabs[2], "LeftButton", true)
    openProfile(duelGUID)
    local function ProfileStat(label, value)
        assert(FindText(book, addon.L.statValue:format(label, value)))
    end
    ProfileStat(addon.L.wins, 2)
    ProfileStat(addon.L.losses, 1)
    ProfileStat(addon.L.honorableKills, 1)
    ProfileStat(addon.L.honor, 5)
    assert(FindText(book, addon.FormatRivalCounters(2, 1, false, 0)))

    directBattle.observation.segments[1].contributionLinks = {}
    addon.RecordSkirmish(duelRef, directBattle)
    ProfileStat(addon.L.wins, 1)
    ProfileStat(addon.L.losses, 1)
    ProfileStat(addon.L.honorableKills, 1)
    ProfileStat(addon.L.honor, 5)
    assert(FindText(book, addon.FormatRivalCounters(1, 1, false, 0)))

    openProfile("Player-target")
    ProfileStat(addon.L.wins, 1)
    ProfileStat(addon.L.losses, 0)
    ProfileStat(addon.L.honorableKills, 0)
    ProfileStat(addon.L.honor, 0)
    assert(FindText(book, addon.L.qualifiedOutcome:format(addon.L.manual, addon.L.winTooltip)))

    assert(addon.AddManualEncounter("Reciprocal Rival", "deathsToThem") == duelGUID)
    addon.RecordEncounter(duelGUID, "Reciprocal Rival", "killsAgainstThem", { outcome = "win" })
    openProfile(duelGUID)
    ProfileStat(addon.L.wins, 1)
    ProfileStat(addon.L.losses, 2)
    ProfileStat(addon.L.honorableKills, 1)
    ProfileStat(addon.L.honor, 5)
    local worldHeading = assert(FindText(book, addon.L.personalScore))
    local bgHeading = assert(FindText(book, addon.L.rivalBattlegroundStats))
    local latestHeading = assert(FindText(book, addon.L.latestEncounter))
    assert(worldHeading.anchor[2] == bgHeading.anchor[2] and bgHeading.anchor[2] == latestHeading.anchor[2])
    assert(worldHeading.anchor[3] - bgHeading.anchor[3] == bgHeading.anchor[3] - latestHeading.anchor[3])
    local latestCard = assert(FindRegion(latestHeading.parent, "encounter", addon.RivalEncounters(addon.db, duelGUID)[1]))
    local bottom = 3 - latestHeading.anchor[3] + latestHeading.height - latestCard.anchor[5] + latestCard:GetHeight()
    assert(bottom < latestHeading.parent.parent:GetHeight())

    local absentKills = assert(FindText(book, addon.L.statValue:format(addon.L.rivalBGKills, 0)))
    local absentDeaths = assert(FindText(book, addon.L.statValue:format(addon.L.battlegroundDeaths, 0)))
    local absentMatches = assert(FindText(book, addon.L.statValue:format(addon.L.rivalBGMatches, 0)))
    local function SameSlot(worldLabel, bgLabel, worldIcon, bgIcon)
        local world, bg = worldLabel.parent, bgLabel.parent
        assert(world.height == bg.height and world.width == bg.width)
        assert(world.anchor[2] == worldHeading and bg.anchor[2] == bgHeading)
        assert(world.anchor[4] == bg.anchor[4] and world.anchor[5] == bg.anchor[5])
        local a = assert(FindRegion(world, "texture", worldIcon))
        local b = assert(FindRegion(bg, "texture", bgIcon))
        assert(a.width == b.width and a.height == b.height)
        assert(worldLabel.width == bgLabel.width and worldLabel.font == bgLabel.font)
    end
    SameSlot(assert(FindText(book, addon.L.statValue:format(addon.L.wins, 1))), absentKills,
        addon.swordsIconPath, "Interface\\AddOns\\NamesInRed\\Art\\BattlegroundFinishingBlow.tga")
    SameSlot(assert(FindText(book, addon.L.statValue:format(addon.L.losses, 2))), absentDeaths,
        addon.defeatStatIconPath, addon.smallSkullIconPath)
    SameSlot(assert(FindText(book, addon.L.statValue:format(addon.L.honorableKills, 1))), absentMatches,
        addon.honorableKillIconPath, "Interface\\Icons\\Achievement_BG_winWSG")
    local bgSlots = 0
    for _, child in ipairs(bgHeading.parent.children) do
        if child.anchor and child.anchor[2] == bgHeading then bgSlots = bgSlots + 1 end
    end
    assert(bgSlots == 3)

    local bgOnly, emptyProfile = "Player-battleground-only", "Player-empty-mode"
    addon.Ledger.Add(addon.db, bgOnly, "Battleground Only")
    addon.Ledger.Add(addon.db, emptyProfile, "No Score")
    local shared = { players = { { isSelf = true, faction = 1 },
        { guid = bgOnly, faction = 0, killingBlows = 2 }, { guid = duelGUID, faction = 0 } } }
    addon.db.battlegroundArchive = { mixed = shared }
    openProfile(bgOnly)
    assert(not FindText(book, addon.L.latestEncounter) and not FindText(book, addon.L.noSkirmishes))
    ProfileStat(addon.L.wins, 0)
    ProfileStat(addon.L.rivalBGKills, 0)
    ProfileStat(addon.L.battlegroundDeaths, 0)
    ProfileStat(addon.L.rivalBGMatches, 1)
    shared.players[1].killingBlows = 0
    addon.RefreshRivalModeSummary()
    ProfileStat(addon.L.rivalBGKills, 0)
    local bgRecord = { origin = "battleground", allies = { { id = "Player-me", isSelf = true } },
        enemies = { { id = bgOnly, rivalID = bgOnly } },
        events = { { kind = "kill", source = "party-kill", actorID = "Player-me", targetID = bgOnly },
            { kind = "kill", source = "death-recap", actorID = bgOnly, targetID = "Player-me", recapTimestamp = 5000 } } }
    assert(addon.Ledger.SaveSkirmish(addon.db, "bg:900", bgRecord))
    addon.RefreshRivalModeSummary()
    ProfileStat(addon.L.wins, 0)
    ProfileStat(addon.L.rivalBGKills, 1)
    ProfileStat(addon.L.battlegroundDeaths, 1)
    addon.Ledger.RemoveSkirmish(addon.db, "bg:900")
    openProfile(emptyProfile)
    assert(not FindText(book, addon.L.latestEncounter) and not FindText(book, addon.L.noSkirmishes))
    profileTabs[2].scripts.OnClick(profileTabs[2])
    assert(FindText(book, addon.L.noRivalWorldSkirmishes) and not FindText(book, addon.L.noSkirmishes))
    profileTabs[3].scripts.OnClick(profileTabs[3])
    assert(FindText(book, addon.L.noRivalBattles) and not FindText(book, addon.L.noRivalWorldSkirmishes))
    profileTabs[1].scripts.OnClick(profileTabs[1])
    ProfileStat(addon.L.wins, 0)
    ProfileStat(addon.L.rivalBGKills, 0)
    ProfileStat(addon.L.battlegroundDeaths, 0)
    ProfileStat(addon.L.rivalBGMatches, 0)
    openProfile(duelGUID)
    assert(FindText(book, addon.L.latestEncounter))
    ProfileStat(addon.L.wins, 1)
    ProfileStat(addon.L.rivalBGKills, 0)
    ProfileStat(addon.L.rivalBGMatches, 1)
    for _, metric in ipairs({
        { addon.L.statValue:format(addon.L.rivalBGKills, 0), addon.L.rivalBGKillsHint },
        { addon.L.statValue:format(addon.L.battlegroundDeaths, 0), addon.L.rivalBGDeathsHint },
        { addon.L.statValue:format(addon.L.rivalBGMatches, 1), addon.L.rivalBGMatchesHint },
    }) do
        local holder = assert(FindText(book, metric[1])).parent
        local slot
        for _, child in ipairs(holder.children) do
            if child.scripts.OnEnter then slot = child; break end
        end
        assert(slot)
        slot.scripts.OnEnter(slot)
        assert(GameTooltip.title == metric[2] and tooltipLines[#tooltipLines] == addon.L.rivalRecordedHint)
        slot.scripts.OnLeave(slot)
    end
    addon.Ledger.Remove(addon.db, emptyProfile)
    profileTabs[2].scripts.OnClick(profileTabs[2])
    assert(not FindText(book, addon.L.personalScore) and not FindText(book, addon.L.rivalBattlegroundStats))
    profileTabs[1].scripts.OnClick(profileTabs[1])
    addon.db.battlegroundArchive = nil
    addon.RefreshBook()
    local beforeMixed = #tooltipLines
    callback(GameTooltip, { guid = duelGUID })
    assert(#tooltipLines == beforeMixed + 3 and tooltipLines[#tooltipLines] == addon.FormatRivalCounters(1, 2, false))

    for _, stat in ipairs({
        { addon.L.wins, 1, addon.L.rivalWinsHint, true },
        { addon.L.losses, 2, addon.L.rivalLossesHint, true },
        { addon.L.honorableKills, 1, addon.L.honorableKills },
        { addon.L.honor, 5, addon.L.honor },
    }) do
        local label = assert(FindText(book, addon.L.statValue:format(stat[1], stat[2])))
        local beforeHint = #tooltipLines
        local checked
        for _, child in ipairs(label.parent.children) do
            if child.scripts.OnEnter then
                child.scripts.OnEnter(child)
                assert(GameTooltip.title == stat[3] and GameTooltip.titleWrap == true)
                checked = true
                child.scripts.OnLeave(child)
                break
            end
        end
        assert(checked)
        if stat[4] then
            assert(#tooltipLines == beforeHint + 3)
            assert(tooltipLines[beforeHint + 1] == addon.L.historyPair:format(addon.L.manual, 0, 1))
            assert(tooltipLines[beforeHint + 2] == addon.L.historyPair:format(addon.L.legacyResult, 1, 0))
            assert(tooltipWrap[beforeHint + 1] and tooltipWrap[beforeHint + 2])
        else
            assert(#tooltipLines == beforeHint + 1)
        end
        assert(tooltipLines[#tooltipLines] == addon.L.rivalRecordedHint)
    end

    local saved, log = dofile("tests/fixtures/world16-anonymized.lua")
    local archiveBattle = saved.skirmishes["world:16"]
    local archiveRival = archiveBattle.enemies[1].rivalID
    local record = saved.rivals[archiveRival]
    addon.db.skirmishes["world:16"], addon.db.rivals[archiveRival] = archiveBattle, record
    bit = { band = function(flags, mask)
        if mask == 0xFFF0 then return flags - flags % 16 end
        return flags == 66888 and 0x440 or 0
    end }
    assert(loadfile("NamesInRed/Deaths.lua"))("NamesInRed", addon)
    addon.Ledger.Open(addon.db, log)
    assert(archiveBattle.recoveredDeathRecaps[1].petFinisher.sourceID == "Pet-1")
    openProfile(archiveRival)
    ProfileStat(addon.L.wins, 0)
    ProfileStat(addon.L.losses, 1)
    ProfileStat(addon.L.honorableKills, 0)
    ProfileStat(addon.L.honor, 0)
    compact:SetEncounter(addon.RivalEncounters(addon.db, archiveRival)[1], record, archiveRival)
    assert(CenterMarker(shield) and FindText(compact, addon.L.lossTooltip))
    local petProof = archiveBattle.recoveredDeathRecaps[1].petFinisher
    assert(petProof.sourceName == "Fixture Pet")
    card:SetSkirmish(archiveBattle, archiveRival, true)
    assert(FindText(card, addon.L.unknownPlayer) and not FindText(card, petProof.sourceName))
    petProof.ownerID = archiveRival -- test the separately verified owner projection
    card:SetSkirmish(archiveBattle, archiveRival, true)
    local timeline = assert(FindText(card, "0:25")).parent
    assert(FindText(timeline, archiveBattle.enemies[1].name) and not FindText(timeline, addon.L.unknownPlayer))
    petProof.ownerID = nil
    assert(FindText(card, addon.L.lossTooltip) and not FindText(card, addon.L.shortUnknownOutcome))
    callback(GameTooltip, { guid = archiveRival })
    assert(tooltipLines[#tooltipLines] == addon.FormatRivalCounters(0, 1, false))

    for _, file in ipairs({ "SkirmishOutcomes", "SkirmishEvidence", "MeterSourceTotals", "WorldSkirmishes", "SkirmishGapHistory" }) do
        assert(loadfile("NamesInRed/" .. file .. ".lua"))("NamesInRed", addon)
    end
    do
        local savedPursuit, pursuitLog, pursuer = dofile("tests/fixtures/pursuit-npc-anonymized.lua")
        addon.Ledger.Open(savedPursuit, pursuitLog)
        local fight = assert(savedPursuit.skirmishes["world:2"])
        assert(not savedPursuit.skirmishes["world:3"])
        card:SetSkirmish(fight, pursuer, true)
        local details = assert(FindText(card, "0:28")).parent
        assert(FindText(card, addon.L.lossTooltip) and FindText(details, "Fixture Scorpid"))
        assert(FindText(details, "Fixture Hunter") and not FindText(details, "Fixture Druid"))
        assert(FindText(details, 1) and #fight.enemies == 1 and not savedPursuit.rivals["Creature-pursuit-fixture"])
        local proof = addon.SkirmishDeathEvidence.EventRecap(fight, fight.events[1], 1)
        proof.nonPvPFinisher.sourceName = nil
        card:SetSkirmish(fight, pursuer, true)
        assert(FindText(details, addon.L.unknownCreature))
        card:SetSkirmish(fight, pursuer, false)
        assert(not FindText(details, addon.L.unknownCreature) and FindText(details, 1))
    end
    local joined, meterLog = dofile("tests/fixtures/world19-21-anonymized.lua")
    for id, battle in pairs(joined.skirmishes) do addon.db.skirmishes[id] = battle end
    for id, profile in pairs(joined.rivals) do addon.db.rivals[id] = profile end
    addon.Ledger.Open(addon.db, meterLog)
    for number = 19, 21 do
        local fight = joined.skirmishes["world:" .. number]
        local opponent = fight.enemies[1].rivalID
        card:SetSkirmish(fight, opponent, true)
        assert(FindText(card, addon.L.winTooltip) and FindText(card, fight.allies[2].name))
        openProfile(opponent)
        ProfileStat(addon.L.wins, 1)
        ProfileStat(addon.L.losses, 0)
        compact:SetEncounter(addon.RivalEncounters(addon.db, opponent)[1], addon.db.rivals[opponent], opponent)
        assert(CenterMarker(swords) and FindText(compact, addon.L.winTooltip))
        local beforeTooltip = #tooltipLines
        callback(GameTooltip, { guid = opponent })
        assert(tooltipLines[beforeTooltip + 3] == addon.FormatRivalCounters(1, 0, false))
    end

    local previous = addon.db
    local split, splitLog = dofile("tests/fixtures/world22-24-anonymized.lua")
    addon.db = addon.Ledger.Open(split, splitLog)
    local recovered = addon.db.skirmishes["world:23"]
    local opponent = recovered.enemies[1].rivalID
    local encounters = addon.RivalEncounters(addon.db, opponent)
    assert(#encounters == 2 and encounters[1].skirmishID == "world:23" and encounters[2].skirmishID == "world:22")
    card:SetSkirmish(recovered, opponent, true)
    assert(FindText(card, addon.L.lossTooltip) and not FindText(card, addon.L.shortUnknownOutcome))
    card:SetSkirmish(addon.db.skirmishes["world:22"], opponent, true)
    assert(FindText(card, addon.L.winTooltip))
    openProfile(opponent)
    ProfileStat(addon.L.wins, 1)
    ProfileStat(addon.L.losses, 1)
    ProfileStat(addon.L.honorableKills, 1)
    ProfileStat(addon.L.honor, 6)
    compact:SetEncounter(encounters[1], addon.db.rivals[opponent], opponent)
    assert(CenterMarker(shield) and FindText(compact, addon.L.lossTooltip))
    callback(GameTooltip, { guid = opponent })
    assert(tooltipLines[#tooltipLines] == addon.FormatRivalCounters(1, 1, false))

    assert(loadfile("NamesInRed/Honor.lua"))("NamesInRed", addon)
    assert(loadfile("NamesInRed/IssueReport.lua"))("NamesInRed", addon)
    local outgoing, outgoingLog = dofile("tests/fixtures/outgoing-only-anonymized.lua")
    addon.db = addon.Ledger.Open(outgoing, outgoingLog)
    local assisted = addon.db.skirmishes["world:26"]
    local druid = assisted.enemies[1].rivalID
    card:SetSkirmish(assisted, druid, true)
    assert(FindText(card, addon.L.winTooltip) and FindText(card, assisted.allies[2].name))
    assert(not FindRegion(card, "atlas", "Waypoint-MapPin-Untracked"))
    CheckRewards(card, "1", "4", 463450)
    openProfile(druid)
    ProfileStat(addon.L.wins, 1)
    ProfileStat(addon.L.losses, 0)
    ProfileStat(addon.L.honorableKills, 1)
    ProfileStat(addon.L.honor, 4)
    compact:SetEncounter(addon.RivalEncounters(addon.db, druid)[1], addon.db.rivals[druid], druid)
    assert(CenterMarker(swords) and FindText(compact, addon.L.winTooltip))
    callback(GameTooltip, { guid = druid })
    assert(tooltipLines[#tooltipLines] == addon.FormatRivalCounters(1, 0, false))

    local mapped, mappedLog = dofile("tests/fixtures/outgoing-only-anonymized.lua")
    local start = mappedLog.rows[1]
    start.mapID, start.x, start.y = 1431, 0.45, 0.67
    addon.db = addon.Ledger.Open(mapped, mappedLog)
    card:SetSkirmish(addon.db.skirmishes["world:26"], druid, true)
    assert(FindRegion(card, "atlas", "Waypoint-MapPin-Untracked"))
    addon.db = previous
    openProfile(duelGUID)

    local before = refreshes
    StaticPopupDialogs.NAMES_IN_RED_DELETE_RIVAL.OnAccept(nil, duelGUID)
    assert(not addon.db.rivals[duelGUID] and refreshes == before + 1)
    assert(not FindText(book, addon.FormatRivalCounters(1, 1, false, 0)))
    local beforeDeleted = #tooltipLines
    callback(GameTooltip, { guid = duelGUID })
    assert(#tooltipLines == beforeDeleted)
    addon.ResetData()
    assert(not next(addon.db.rivals) and refreshes == before + 2)

    local function Rebuild()
        book:Hide()
        sideTabs = {}
        assert(loadfile("NamesInRed/Book.lua"))("NamesInRed", addon)
        SlashCmdList.NAMESINREDOPEN("")
    end
    addon.SetOverviewDebugValue("rank", 14)
    addon.SetOverviewDebugValue("rankprogress", 0)
    addon.SetOverviewDebugValue("overviewfaction", "Horde")
    assert(loadfile("NamesInRed/Overview.lua"))("NamesInRed", addon)
    Rebuild()
    assert(book ~= openedBook and book:IsShown() and sideTabs[1].checked and reveals == 1)
    assert(FindText(book, "Unranked"))
    assert(not FindRegion(book, "texture", hordeArt))
    local reloadedProgress = FindRegion(book, "template", "ColoredProgressBarTemplate")
    if reloadedProgress then
        assert(reloadedProgress.fill == 0.4)
    else
        local reloadedFill = assert(FindRegion(book, "texture", fill.texture))
        assert(reloadedFill.mask.anchor[4] == reloadedFill.width * 0.4)
    end
    assert(FindText(FindText(book, addon.L.overviewTotal).parent, "15"))
    played, matchWins = "0", nil
    local activeOverview = FindText(book, addon.L.overviewTotal).parent.parent.parent
    activeOverview.scripts.OnEvent(activeOverview, "CRITERIA_UPDATE")
    local noWins = FindText(book, addon.L.wins).parent
    noWins.scripts.OnEnter(noWins)
    assert(tooltipLines[#tooltipLines] == addon.L.overviewWinRateUnavailable)
    noWins.scripts.OnLeave(noWins)
    sideTabs[2].scripts.OnClick(sideTabs[2], "LeftButton", true)
    assert(FindText(book, addon.L.empty))
    addon.Ledger.Add(addon.db, "Player-a", "Alpha Rival")
    local last = addon.Ledger.Add(addon.db, "manual:typed rival", "Typed Rival")
    last.encounters = { { recordedAt = 123, manual = true, outcome = "win" } }
    Rebuild()
    assert(sideTabs[1].checked and reveals == 1)
    sideTabs[2].scripts.OnClick(sideTabs[2], "LeftButton", true)
    assert(book:IsShown() and rivalList.selected == "manual:typed rival" and FindText(book, "Typed Rival"))
    assert(reveals == 2 and rivalList.entries[1].name == "Alpha Rival")

    function GetServerTime() return 100000 end
    assert(loadfile("NamesInRed/BattlegroundAppearance.lua"))("NamesInRed", addon)
    local archiveScrolls, results
    archiveScrolls = {}
    local newFrame = CreateFrame
    local callbacks = {}
    C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end }
    UIParent:SetWidth(1320)
    local function CloseEscape()
        for _, name in ipairs(UISpecialFrames) do
            if name == results:GetName() and results:IsShown() then results:Hide() end
            if name == book:GetName() and book:IsShown() then book:Hide() end
        end
        for _, callback in ipairs(callbacks) do callback() end
        callbacks = {}
    end
    function CreateFrame(kind, name, parent, template)
        local frame = newFrame(kind, name, parent, template)
        if name == "NamesInRedBattlegroundResults" then
            results = frame
            function frame:GetPortrait() return self.portrait end
            frame.portrait, frame.PortraitContainer = MockRegion(frame), MockRegion(frame)
            frame.Bg, frame.TopTileStreaks = MockRegion(frame), MockRegion(frame)
            function frame:SetShown(shown)
                if self.shown == shown then return end
                self.shown = shown
                local handler = self.scripts[shown and "OnShow" or "OnHide"]
                if handler then handler(self) end
            end
        end
        return frame
    end
    function CreateScrollBoxListLinearView()
        return {
            SetElementExtent = function(self, extent) self.extent = extent end,
            SetElementInitializer = function(self, template, bind) self.template, self.bind = template, bind end,
        }
    end
    BaseScrollBoxEvents = { OnScroll = "OnScroll" }
    function ScrollUtil.InitScrollBoxListWithScrollBar(scroll, _, view)
        archiveScrolls[view.extent] = scroll
        scroll.rows = {}
        function scroll:RegisterCallback(event, handler) self.scripts[event] = handler end
        function scroll:SetDataProvider(entries)
            self.entries = entries
            for index, entry in ipairs(entries) do
                local row = self.rows[index] or MockRegion(self)
                self.rows[index] = row
                view.bind(row, entry)
                row:Show()
            end
            for index = #entries + 1, #self.rows do self.rows[index]:Hide() end
        end
        function scroll:ForEachFrame(callback)
            for index in ipairs(self.entries) do callback(self.rows[index]) end
        end
    end
    do
        local enemyID = "Player-rival-battle"
        addon.Ledger.Add(addon.db, enemyID, "Rival Battle")
        openProfile(enemyID)
        local archive = {}
        local otherID = "Player-other"
        addon.Ledger.Add(addon.db, otherID, "Other Rival")
        local function Match(index, winner)
            local id = "battle:" .. index
            local match = { id = id, name = "Battlefield " .. index, finishedAt = 90000 + index, duration = 895,
                map = 489, winner = winner, localTeam = 1, hasScoreboard = true, objectives = {}, players = {
                    { isSelf = true, guid = "Player-self", name = "Local-Realm", faction = 1,
                        killingBlows = 0, deaths = 2, damageDone = 1001, healingDone = 7 },
                    { guid = enemyID, name = "Rival-Realm", faction = 0, killingBlows = 123, deaths = 1,
                        damageDone = 12345678000 },
                    { guid = otherID, name = "Other-Realm", faction = 0, killingBlows = 3 },
                } }
            archive[id] = match
            return match
        end
        Match(1, 0)
        Match(2, 1)
        Match(3, 2)
        local fourth = Match(4)
        local allied = Match(5, 1)
        allied.players[2].faction = 1
        addon.db.battlegroundArchive = archive
        local historical = { origin = "battleground", allies = { { id = "Player-self", isSelf = true } },
            enemies = { { id = enemyID, rivalID = enemyID } }, events = {} }
        for _, stamp in ipairs({ 85000, 86000 }) do
            historical.events[#historical.events + 1] = { kind = "kill", source = "death-recap",
                actorID = enemyID, targetID = "Player-self", recapTimestamp = stamp }
        end
        assert(addon.Ledger.SaveSkirmish(addon.db, "bg:historic-recaps", historical))
        addon.RefreshRivalModeSummary()
        ProfileStat(addon.L.rivalBGMatches, 4)
        ProfileStat(addon.L.battlegroundDeaths, 2)
        local deathLabel = assert(FindText(book, addon.L.statValue:format(addon.L.battlegroundDeaths, 2)))
        local deathSlot = assert(FindRegion(deathLabel.parent, "texture", addon.smallSkullIconPath)).parent
        deathSlot.scripts.OnEnter(deathSlot)
        assert(tooltipLines[#tooltipLines] == addon.L.rivalBGUnassigned:format(2))
        deathSlot.scripts.OnLeave(deathSlot)
        profileTabs[3].scripts.OnClick(profileTabs[3])
        local scroll = scrollFrames[#scrollFrames - 2]
        assert(scroll:IsVisible() and profileTabs[3].SelectedHighlight.shown)
        local top = assert(FindText(scroll, fourth.name)).parent
        assert(top.entry.match == fourth and top.width == scroll:GetWidth())
        assert(top:GetHeight() == addon.rivalBattlegroundCardHeight)
        assert(FindText(top, addon.L.rivalBattleTeamResult) and FindText(top, addon.L.shortUnknownOutcome))
        assert(FindText(top, "Local-Realm") and FindText(top, "Rival-Realm") and not FindText(top, "Other-Realm"))
        assert(FindText(top, "0") and FindText(top, addon.L.battlegroundThousands:format(1)))
        local function CheckComparisonMetrics(card, rightName)
            local tiles = { assert(FindText(card, "Local-Realm")).parent, assert(FindText(card, rightName)).parent }
            local keys = { "killingBlows", "deaths", "damageDone", "healingDone" }
            local cells = {}
            for _, child in ipairs(card.children) do
                if child.stat and child.stat.key then cells[#cells + 1] = child end
            end
            assert(#cells == 8 and tiles[1]:GetWidth() == tiles[2]:GetWidth())
            for index, cell in ipairs(cells) do
                local tile = tiles[math.ceil(index / 4)]
                local column = (index - 1) % 2
                assert(cell.stat.key == keys[(index - 1) % 4 + 1])
                assert(cell:GetWidth() == tile:GetWidth() / 2)
                assert(cell.anchor[1] == "CENTER" and cell.anchor[4] == tile.anchor[4] + (column + 0.5) * cell:GetWidth())
                assert(cell.anchor[5] == cells[(index - 1) % 4 + 1].anchor[5])
                local icon, label = unpack(cell.children)
                assert(icon.anchor[3] == "CENTER" and icon.anchor[5] == 0)
                assert(label.anchor[2] == icon and label.anchor[3] == "RIGHT" and label.anchor[5] == 0)
                local left = icon.anchor[4] - icon:GetWidth() / 2
                local textWidth = math.min(label:GetWidth(), label:GetUnboundedStringWidth())
                local right = icon.anchor[4] + icon:GetWidth() / 2 + label.anchor[4] + textWidth
                assert(math.abs(left + right) < 1 and right <= cell:GetWidth() / 2)
            end
        end
        CheckComparisonMetrics(top, "Rival-Realm")
        local _, dateStamp = addon.JournalDate({ time = fourth.finishedAt })
        local hasStamp, missingHealing, personalDeaths = false, false, nil
        for _, child in ipairs(top.children) do
            if child.text and child.text:find(dateStamp, 1, true) and child.text:find("14:55", 1, true) then hasStamp = true end
            if child.stat and child.stat.key == "healingDone" and FindText(child, "-") then missingHealing = true end
            if child.stat and child.stat.title == addon.L.rivalBGDeathsHint then personalDeaths = child end
        end
        assert(hasStamp and missingHealing and FindText(top, addon.L.rivalBattlePersonalScore))
        assert(personalDeaths and personalDeaths.value == nil and FindText(personalDeaths, "0"))
        local personal = assert(FindRegion(top, "texture", addon.battlegroundFinishingBlowIconPath)).parent
        assert(FindText(personal, "0") and personal.children[1].anchor[3] == "LEFT")
        personalDeaths.scripts.OnEnter(personalDeaths)
        assert(GameTooltip.title == addon.L.rivalBGDeathsHint
            and tooltipLines[#tooltipLines] == addon.L.rivalRecordedHint)
        personalDeaths.scripts.OnLeave(personalDeaths)
        assert(not FindText(scroll, allied.name))
        local updated = Match(6, 1)
        updated.finishedAt = 100000
        updated.players[1].killingBlows = 1
        historical.instanceMapID = 489
        for index, event in ipairs(historical.events) do
            event.time = 99500 + index
            event.recapTimestamp = event.time + 0.1
        end
        historical.events[3] = { kind = "kill", source = "party-kill", actorID = "Player-self", targetID = enemyID,
            time = 99700 }
        addon.RefreshRivalModeSummary()
        local updatedCard = assert(FindText(scroll, updated.name)).parent
        assert(updatedCard == top and updatedCard.anchor[3] == 0 and FindText(updatedCard, addon.L.winTooltip))
        assert(personal.value == 1 and personalDeaths.value == 2)
        local tooltipLineCount = #tooltipLines
        personalDeaths.scripts.OnEnter(personalDeaths)
        assert(GameTooltip.title == addon.L.rivalBGDeathsHint and #tooltipLines == tooltipLineCount + 1
            and tooltipLines[#tooltipLines] == addon.L.rivalRecordedHint)
        personalDeaths.scripts.OnLeave(personalDeaths)
        openProfile(otherID)
        assert(FindText(scroll, updated.name).parent == updatedCard)
        assert(personal.value == nil and personalDeaths.value == nil
            and FindText(personal, "0") and FindText(personalDeaths, "0"))
        CheckComparisonMetrics(updatedCard, "Other-Realm")
        openProfile(enemyID)
        assert(personal.value == 1 and personalDeaths.value == 2)
        scroll:SetVerticalScroll(44)
        local action = assert(FindRegion(updatedCard, "title", addon.L.battlegroundResults))
        action.scripts.OnClick(action)
        assert(results:IsShown() and book:IsShown())
        local scoreboard = archiveScrolls[24]
        local opacities = {}
        for index, row in ipairs(scoreboard.entries) do opacities[row.guid] = scoreboard.rows[index].background.fillOpacity end
        assert(opacities[enemyID] == 0.52 and opacities["Player-self"] == 0.71 and opacities["Player-other"] == 0.34)
        CloseEscape()
        assert(not results:IsShown() and book:IsShown() and scroll:GetVerticalScroll() == 44
            and profileTabs[3].SelectedHighlight.shown and rivalList.selected == enemyID)
        profileTabs[1].scripts.OnClick(profileTabs[1])
        ProfileStat(addon.L.rivalBGMatches, 5)
        ProfileStat(addon.L.rivalBGKills, 1)
        ProfileStat(addon.L.battlegroundDeaths, 2)
        profileTabs[3].scripts.OnClick(profileTabs[3])
        assert(scroll:GetVerticalScroll() == 44)

        table.remove(updated.players, 2)
        openProfile(enemyID)
        assert(FindText(scroll, updated.name).parent == updatedCard)
        assert(personal.value == 1 and personalDeaths.value == 2)
        assert(FindText(updatedCard, "Rival Battle"))
        assert(not FindText(updatedCard, "123") and FindText(updatedCard, "-"))
        action.scripts.OnClick(action)
        assert(#scoreboard.entries == 2)
        for _, row in ipairs(scoreboard.entries) do assert(row.guid ~= enemyID) end
        CloseEscape()
        profileTabs[1].scripts.OnClick(profileTabs[1])
        ProfileStat(addon.L.rivalBGMatches, 5)
        profileTabs[3].scripts.OnClick(profileTabs[3])

        addon.db.battlegroundArchive = nil
        addon.RefreshRivalModeSummary()
        assert(FindText(book, addon.L.noRivalBattles))
    end
    do
        local nativeText, previousFaction = GetText, UnitFactionGroup
        local faction = "Alliance"
        UnitFactionGroup = function() return faction end
        GetText = function(key) return key == "FACTION_STANDING_LABEL5" and "Friendly fixture" or nil end
        local standing, current, minimum, maximum = 5, 1000, 0, 4000
        C_Reputation = { GetFactionDataByID = function(id)
            return { factionID = id, name = "Faction fixture", reaction = standing, currentStanding = current,
                currentReactionThreshold = minimum, nextReactionThreshold = maximum }
        end }
        addon.db.battlegroundSummary = nil
        local scrollCount = #scrollFrames
        sideTabs[4].scripts.OnClick(sideTabs[4], "LeftButton", true)
        assert(sideTabs[4].checked and not FindText(book, addon.L.battlegroundJournal))
        local first = assert(FindText(book, addon.L.battlegroundWarsong)).parent.parent
        assert(#scrollFrames == scrollCount)
        local canvas = first.parent
        assert(canvas:GetWidth() == 800 and canvas:GetHeight() == 600 and first.bounds == canvas)
        assert(canvas.anchor[2] == 5 and canvas.anchor[3] == -65)
        local bgTabs = assert(FindText(book, addon.L.battlegroundWarsongTab)).parent
        assert(bgTabs.parent == canvas and bgTabs.anchor[1] == "BOTTOMLEFT" and bgTabs.anchor[4] + canvas.anchor[2] == 76
            and bgTabs.anchor[5] == 5)
        assert(#bgTabs.Tabs == 4 and bgTabs.selectedTab == 1 and bgTabs.Tabs[1].SelectedHighlight.shown)
        local report = assert(FindRegion(book, "template", "SharedButtonSmallTemplate"))
        local hint = assert(FindText(book, addon.L.issuePrompt))
        assert(76 + bgTabs:GetWidth() + 20 + 24 + report:GetWidth() + 8 + hint:GetStringWidth() == 812)
        assert(bgTabs.maxTabWidth == nil)
        local labels = { addon.L.battlegroundWarsongTab, addon.L.battlegroundArathiTab,
            addon.L.battlegroundDarkspearTab, addon.L.battlegroundAlteracTab }
        local fullNames = { addon.L.battlegroundWarsong, addon.L.battlegroundArathi,
            addon.L.battlegroundDarkspear, addon.L.battlegroundAlterac }
        for index, tab in ipairs(bgTabs.Tabs) do
            assert(tab.template == "PanelTopTabButtonTemplate" and tab:GetText() == labels[index])
            tab.scripts.OnEnter(tab)
            assert(GameTooltip.title == fullNames[index])
            tab.scripts.OnLeave(tab)
        end
        local texture = assert(FindRegion(first, "texture", "Interface\\AddOns\\NamesInRed\\Art\\BattlegroundWarsong.tga"))
        assert(texture.bounds == texture.parent and texture.parent.scale == 1)
        assert(texture.parent:GetWidth() == 800 and texture.parent:GetHeight() == 600)
        assert(texture.texcoords[2] == 1448 / 2048 and texture.texcoords[4] == 1086 / 2048)
        for index = 2, #fullNames do assert(not FindText(book, fullNames[index])) end
        assert(FindText(first, "0"))
        local honor = assert(FindText(first, addon.L.honor)).parent
        local battles = assert(FindText(first, addon.L.overviewTotal)).parent
        local hk = assert(FindText(first, addon.L.honorableKills)).parent
        assert(honor.width == battles.width and battles.width == hk.width)
        assert(FindText(first, addon.L.honor).font == "GameFontNormal")
        assert(FindText(honor, "0").font == "GameFontHighlightHuge")
        assert(FindText(assert(FindText(first, addon.L.wins)).parent, "0").font == "GameFontHighlightHuge2")
        assert(math.abs(2 * battles.anchor[4] - honor.anchor[4] - hk.anchor[4]) < 0.001)
        assert(honor.anchor[5] == battles.anchor[5] and battles.anchor[5] == hk.anchor[5])
        assert(not first.scripts.OnMouseUp and sideTabs[4].checked)
        local standingLabel = assert(FindText(first, "Friendly fixture"))
        assert(standingLabel.font == "GameFontNormalLarge2")
        assert(math.abs(-standingLabel.anchor[5] + standingLabel.height / 2 - 561 * (800 / 1448)) < 0.001)
        local wins = assert(FindText(first, addon.L.wins)).parent
        local losses = assert(FindText(first, addon.L.losses)).parent
        assert(wins.anchor[4] == 410 * (800 / 1448) and losses.anchor[4] == 1038 * (800 / 1448))
        assert(honor.anchor[5] == -863 * (800 / 1448))
        assert(not FindRegion(canvas, "atlas", "common-insideframe"))
        assert(not FindRegion(canvas, "texture", addon.battlefieldArtPath))
        local emblem = assert(FindRegion(first, "texture", "Interface\\AddOns\\NamesInRed\\Art\\SilverwingReputation5.tga"))
        local scale = 800 / 1448
        assert(emblem.anchor[4] == 724 * scale and emblem.anchor[5] == -233 * scale)
        assert(emblem.width == 240 * scale and emblem.height == emblem.width)
        assert(emblem.mask.bounds == emblem and emblem.mask.texture:match("WarsongMedallionMask%.tga$"))
        for _, metric in ipairs({ wins, losses, honor, battles, hk }) do
            assert(not metric.scripts.OnEnter and not metric.scripts.OnLeave and not metric.scripts.OnHide)
        end
        for _, choice in ipairs({ { "Alliance", "Silverwing" }, { "Horde", "WarsongOutriders" } }) do
            faction = choice[1]
            for reaction = 4, 8 do
                standing = reaction
                addon.RebuildBattlegroundSummary(addon.db)
                addon.RefreshBattlegroundSummary()
                assert(emblem.shown and emblem.texture ==
                    ("Interface\\AddOns\\NamesInRed\\Art\\%sReputation%d.tga"):format(choice[2], reaction))
            end
        end
        for _, reaction in ipairs({ 1, 2, 3, 0 }) do
            standing = reaction
            addon.RebuildBattlegroundSummary(addon.db)
            addon.RefreshBattlegroundSummary()
            assert(not emblem.shown)
        end
        standing, faction = 5, "Alliance"
        addon.RebuildBattlegroundSummary(addon.db)
        addon.RefreshBattlegroundSummary()
        unavailableTexture = emblem.texture
        addon.RefreshBattlegroundSummary()
        assert(not emblem.shown)
        unavailableTexture = nil
        addon.RefreshBattlegroundSummary()
        assert(emblem.shown)
        assert(FindRegion(first, "texture", addon.swordsIconPath))
        assert(FindRegion(first, "texture", addon.defeatShieldPath))
        local fill = assert(FindRegion(first, "texture", "Interface\\AddOns\\NamesInRed\\Art\\BattlegroundWarsongFill.tga"))
        local track = fill.parent
        track.scripts.OnEnter(track)
        assert(GameTooltip.title == "Faction fixture" and tooltipLines[#tooltipLines] == "1000 / 4000")
        track.scripts.OnLeave(track)
        local openingWidth, openingHeight = 754 * scale, 46 * scale
        local reveal = assert(fill.mask)
        assert(reveal.texture == "Interface\\AddOns\\NamesInRed\\Art\\AllianceProgressMask.tga")
        local glint = assert(FindRegion(fill.parent, "texture", "Interface\\AddOns\\NamesInRed\\Art\\BattlegroundWarsongGlint.tga"))
        assert(glint.mask.bounds == fill and glint.mask.texture == fill.texture)
        assert(glint.blend == "ADD" and not glint.color)
        local title = assert(FindText(first, addon.L.battlegroundWarsong))
        assert(title.anchor[4] == 724 * scale and title.anchor[5] == -62 * scale
            and title.maxLines == 1 and not title.wordWrap)
        function title:GetUnboundedStringWidth()
            local _, size = self:GetFont()
            return self:GetStringWidth() * size / 10
        end
        title:SetFont("ClientFont", 10, "OUTLINE")
        addon.RefreshBattlegroundSummary()
        local _, startingSize = title:GetFont()
        for _ = 1, 4 do
            addon.RefreshBattlegroundSummary()
            local _, refreshedSize = title:GetFont()
            assert(refreshedSize == startingSize, "Warsong title size drifted after refresh")
        end
        local longTitle = string.rep("W", 70)
        local summaryName = addon.BattlegroundSummaryName
        addon.BattlegroundSummaryName = function(entry)
            return entry.map == 489 and longTitle or summaryName(entry)
        end
        addon.RefreshBattlegroundSummary()
        assert(title:GetText() == longTitle and title.textStyle and title.textStyle[2] < 10)
        addon.BattlegroundSummaryName = summaryName
        addon.RefreshBattlegroundSummary()
        assert(title:GetText() == addon.L.battlegroundWarsong and title.font == "GameFontNormal")
        assert(title.textStyle[2] == 10 * 1.25)
        assert(fill.anchor[1] == "TOPLEFT" and fill.anchor[2] == title.parent
            and fill.anchor[4] == 346 * scale and fill.anchor[5] == -647 * scale and fill.height == openingHeight)
        assert(fill:GetWidth() == openingWidth)

        local saved = addon.db.battlegroundSummary
        local reads, hideOtherFaction = 0, true
        local getFaction = C_Reputation.GetFactionDataByID
        C_Reputation.GetFactionDataByID = function(id)
            reads = reads + 1
            if hideOtherFaction and id == 889 then return nil end
            local data = getFaction(id)
            data.name = "Faction " .. id
            if id == 889 then data.reaction = 6 end
            return data
        end
        CloseEscape()
        addon.SetOverviewDebugValue("overviewfaction", "Horde")
        addon.SetBattlegroundReputationDebug(2)
        assert(not book:IsShown() and reads == 0)
        SlashCmdList.NAMESINREDOPEN("")
        assert(book:IsShown() and sideTabs[4].checked and bgTabs.selectedTab == 1)
        assert(emblem.texture:match("WarsongOutridersReputation5%.tga$"))
        assert(title.textStyle[2] == 10 * 1.25)
        addon.SetBattlegroundReputationDebug(0)
        assert(emblem.shown and emblem.texture:match("WarsongOutridersReputation4%.tga$"))
        assert(fill.shown and math.abs(reveal.anchor[4] - openingWidth / 2) < 0.001)
        track.scripts.OnEnter(track)
        assert(tooltipLines[#tooltipLines] == addon.L.overviewTestProgress:format(50))
        track.scripts.OnLeave(track)
        addon.SetOverviewDebugValue("overviewfaction", nil)
        assert(emblem.shown and emblem.texture:match("SilverwingReputation5%.tga$"))
        assert(math.abs(reveal.anchor[4] - openingWidth / 4) < 0.001)
        hideOtherFaction = false
        for _, factionAndFamily in ipairs({ { "Alliance", "Silverwing" }, { "Horde", "WarsongOutriders" } }) do
            addon.SetOverviewDebugValue("overviewfaction", factionAndFamily[1])
            for level = 1, 5 do
                addon.SetBattlegroundReputationDebug(level)
                addon.RefreshBook()
                assert(emblem.texture:match(factionAndFamily[2] .. "Reputation" .. (level + 3) .. "%.tga$"))
                track.scripts.OnEnter(track)
                local percent = level == 5 and 100 or 50
                assert(tooltipLines[#tooltipLines] == addon.L.overviewTestProgress:format(percent))
                local edge = openingWidth * percent / 100 + (level == 5 and openingHeight or 0)
                assert(math.abs(reveal.anchor[4] - edge) < 0.001)
                track.scripts.OnLeave(track)
            end
        end
        local function FillPath(map)
            return "Interface\\AddOns\\NamesInRed\\Art\\Battleground" .. map .. "Fill.tga"
        end
        local mapKeys = { "Warsong", "Arathi", "Darkspear", "Alterac" }
        addon.SetBattlegroundReputationDebug(3)
        for index, id in ipairs({ 889, 510, 2798, 729 }) do
            bgTabs.Tabs[index].scripts.OnClick(bgTabs.Tabs[index])
            local activeCard = assert(FindText(book, fullNames[index])).parent.parent
            local activeFill = assert(FindRegion(activeCard, "texture", FillPath(mapKeys[index])))
            local activeTrack = activeFill.parent
            activeTrack.scripts.OnEnter(activeTrack)
            assert(GameTooltip.title == "Faction " .. id)
            assert(tooltipLines[#tooltipLines] == addon.L.overviewTestProgress:format(50))
            activeTrack.scripts.OnLeave(activeTrack)
            local family = ({ "WarsongOutriders", "Defilers", "DarkspearRaiders", "Frostwolf" })[index]
            assert(FindRegion(activeCard, "texture",
                "Interface\\AddOns\\NamesInRed\\Art\\" .. family .. "Reputation6.tga"))
        end
        bgTabs.Tabs[1].scripts.OnClick(bgTabs.Tabs[1])
        addon.SetBattlegroundReputationDebug(0)
        assert(emblem.texture:match("WarsongOutridersReputation6%.tga$"))
        track.scripts.OnEnter(track)
        assert(tooltipLines[#tooltipLines] == "1000 / 4000")
        addon.SetBattlegroundReputationDebug(5)
        addon.SetOverviewDebugValue("overviewfaction", nil)
        assert(emblem.texture:match("SilverwingReputation8%.tga$"))
        addon.SetBattlegroundReputationDebug(nil)
        assert(emblem.texture:match("SilverwingReputation5%.tga$"))
        assert(addon.db.battlegroundSummary == saved
            and saved.reputation[489].factionID == 890
            and saved.reputation[489].standing == 5 and saved.reputation[489].current == 1000)
        C_Reputation.GetFactionDataByID = getFaction
        for _, percent in ipairs({ 0, 1, 25, 50, 75, 99, 100 }) do
            current = minimum + (maximum - minimum) * percent / 100
            addon.RebuildBattlegroundSummary(addon.db)
            addon.RefreshBattlegroundSummary()
            assert(fill:GetWidth() == openingWidth and fill.shown == (percent > 0))
            assert(glint.shown == fill.shown)
            if percent > 0 then
                local edge = openingWidth * percent / 100
                local revealEdge = edge + (percent == 100 and openingHeight or 0)
                assert(reveal.anchor[2] == fill and math.abs(reveal.anchor[4] - revealEdge) < 0.001)
                assert(glint.anchor[2] == fill and math.abs(glint.anchor[4] - edge) < 0.001)
                assert(math.abs(glint.alpha - math.min(1, edge / glint.width)) < 0.001)
            end
        end
        current, minimum, maximum = -5500, -6000, -4000
        addon.RebuildBattlegroundSummary(addon.db)
        addon.RefreshBattlegroundSummary()
        assert(fill.shown and math.abs(reveal.anchor[4] - openingWidth / 4) < 0.001)
        standing, maximum = 8, nil
        addon.RebuildBattlegroundSummary(addon.db)
        addon.RefreshBattlegroundSummary()
        assert(fill.shown and reveal.anchor[4] == openingWidth + openingHeight)
        standing = 5
        addon.RebuildBattlegroundSummary(addon.db)
        addon.RefreshBattlegroundSummary()
        assert(not fill.shown and not glint.shown)
        current, minimum, maximum = 1000, 0, 4000
        addon.RebuildBattlegroundSummary(addon.db)
        bgTabs.Tabs[2].scripts.OnClick(bgTabs.Tabs[2])
        local arathiCard = assert(FindText(book, addon.L.battlegroundArathi)).parent.parent
        local arathiArt = assert(FindRegion(arathiCard, "texture",
            "Interface\\AddOns\\NamesInRed\\Art\\BattlegroundArathi.tga"))
        local arathiFill = assert(FindRegion(arathiCard, "texture", FillPath("Arathi")))
        local arathiTrack = arathiFill.parent
        local arathiGlint = assert(FindRegion(arathiTrack, "texture", glint.texture))
        local arathiWidth, arathiHeight = openingWidth, openingHeight
        local function SameGeometry(expected, actual)
            assert(actual.width == expected.width and actual.height == expected.height and actual.font == expected.font)
            for _, index in ipairs({ 1, 3, 4, 5 }) do
                assert(actual.anchor[index] == expected.anchor[index])
            end
        end
        assert(arathiArt.texcoords[2] == texture.texcoords[2] and arathiArt.texcoords[4] == texture.texcoords[4])
        SameGeometry(fill, arathiFill)
        SameGeometry(track, arathiTrack)
        assert(arathiGlint.width == glint.width and arathiGlint.height == glint.height)
        SameGeometry(title, assert(FindText(arathiCard, addon.L.battlegroundArathi)))
        SameGeometry(standingLabel, assert(FindText(arathiCard, "Friendly fixture")))
        for _, sample in ipairs({
            { wins, addon.L.wins }, { losses, addon.L.losses }, { honor, addon.L.honor },
            { battles, addon.L.overviewTotal }, { hk, addon.L.honorableKills },
        }) do
            local label = assert(FindText(arathiCard, sample[2]))
            SameGeometry(sample[1], label.parent)
            SameGeometry(assert(FindText(sample[1], sample[2])), label)
        end
        assert(arathiFill.mask.texture == reveal.texture and arathiGlint.mask.texture == arathiFill.texture)
        assert(arathiGlint.blend == glint.blend)
        local function CheckIllustratedFill(subjectFill, subjectGlint)
            for _, percent in ipairs({ 0, 1, 17, 50, 75, 99, 100 }) do
                current = maximum * percent / 100
                addon.RebuildBattlegroundSummary(addon.db)
                addon.RefreshBattlegroundSummary()
                assert(subjectFill:GetWidth() == arathiWidth and subjectFill.height == arathiHeight)
                assert(subjectFill.shown == (percent > 0) and subjectGlint.shown == subjectFill.shown)
                if percent > 0 then
                    local edge = arathiWidth * percent / 100
                    assert(math.abs(subjectGlint.anchor[4] - edge) < 0.001)
                    assert(math.abs(subjectFill.mask.anchor[4] - edge - (percent == 100 and arathiHeight or 0)) < 0.001)
                end
            end
        end
        CheckIllustratedFill(arathiFill, arathiGlint)
        local originalSnapshot = addon.db.battlegroundSummary.reputation[529]
        local emblemPath = "Interface\\AddOns\\NamesInRed\\Art\\"
        local arathiEmblem = assert(FindRegion(arathiCard, "texture", emblemPath .. "ArathorReputation5.tga"))
        SameGeometry(emblem, arathiEmblem)
        assert(arathiEmblem.mask.bounds == arathiEmblem and arathiEmblem.mask.texture == emblem.mask.texture)
        for _, sample in ipairs({ { "Alliance", 509, "Arathor" }, { "Horde", 510, "Defilers" } }) do
            addon.SetOverviewDebugValue("overviewfaction", sample[1])
            for level = 1, 5 do
                addon.SetBattlegroundReputationDebug(level)
                local iconPath = ("%s%sReputation%d.tga"):format(emblemPath, sample[3], level + 3)
                assert(arathiEmblem.shown and arathiEmblem.texture == iconPath)
                arathiTrack.scripts.OnEnter(arathiTrack)
                assert(tooltipLines[#tooltipLines] == addon.L.overviewTestProgress:format(level == 5 and 100 or 50))
                assert(arathiArt.parent.reputation.factionID == sample[2])
                arathiTrack.scripts.OnLeave(arathiTrack)
            end
        end
        addon.SetOverviewDebugValue("overviewfaction", nil)
        addon.SetBattlegroundReputationDebug(0)
        arathiTrack.scripts.OnEnter(arathiTrack)
        assert(GameTooltip.title == "Faction fixture" and tooltipLines[#tooltipLines] == "4000 / 4000")
        arathiTrack.scripts.OnLeave(arathiTrack)
        assert(addon.db.battlegroundSummary.reputation[529] == originalSnapshot)
        assert(arathiEmblem.shown and arathiEmblem.texture == emblemPath .. "ArathorReputation5.tga")
        for _, reaction in ipairs({ 1, 2, 3, 0 }) do
            standing = reaction
            addon.RebuildBattlegroundSummary(addon.db)
            addon.RefreshBattlegroundSummary()
            assert(not arathiEmblem.shown)
        end
        standing = 5
        addon.RebuildBattlegroundSummary(addon.db)
        bgTabs.Tabs[1].scripts.OnClick(bgTabs.Tabs[1])
        assert(emblem.shown and emblem.texture == emblemPath .. "SilverwingReputation5.tga")
        for _, fixture in ipairs({
            { 3, "Darkspear", 2997, 2799, "Theramore", 2798, "DarkspearRaiders" },
            { 4, "Alterac", 30, 730, "Stormpike", 729, "Frostwolf" },
        }) do
            local index, key, map, allianceID, allianceArt, hordeID, hordeArt = unpack(fixture)
            local tab = bgTabs.Tabs[index]
            tab.scripts.OnClick(tab)
            local name = fullNames[index]
            local allianceEmblem = emblemPath .. allianceArt .. "Reputation5.tga"
            local mapCard = assert(FindText(book, name)).parent.parent
            local mapEmblem = assert(FindRegion(mapCard, "texture", allianceEmblem))
            assert(mapEmblem.width == 264 * scale and mapEmblem.height == mapEmblem.width)
            assert(mapEmblem.anchor[4] == emblem.anchor[4])
            assert(math.abs(mapEmblem.anchor[5] - mapEmblem.height / 2
                - (emblem.anchor[5] - emblem.height / 2)) < 0.001)
            assert(mapEmblem.mask.bounds == mapEmblem and mapEmblem.mask.texture ==
                emblemPath .. "Battleground" .. key .. "MedallionMask.tga")
            local mapArt = assert(FindRegion(mapCard, "texture", emblemPath .. "Battleground" .. key .. ".tga"))
            assert(mapArt.texcoords[2] == texture.texcoords[2] and mapArt.texcoords[4] == texture.texcoords[4])
            SameGeometry(title, assert(FindText(mapCard, name)))
            SameGeometry(standingLabel, assert(FindText(mapCard, "Friendly fixture")))
            for _, sample in ipairs({
                { wins, addon.L.wins }, { losses, addon.L.losses }, { honor, addon.L.honor },
                { battles, addon.L.overviewTotal }, { hk, addon.L.honorableKills },
            }) do
                local label = assert(FindText(mapCard, sample[2]))
                SameGeometry(sample[1], label.parent)
                SameGeometry(assert(FindText(sample[1], sample[2])), label)
            end
            local mapFill = assert(FindRegion(mapCard, "texture", FillPath(key)))
            local mapGlint = assert(FindRegion(mapFill.parent, "texture", glint.texture))
            SameGeometry(fill, mapFill)
            SameGeometry(track, mapFill.parent)
            assert(mapFill.mask.texture == reveal.texture and mapGlint.mask.texture == FillPath(key))
            CheckIllustratedFill(mapFill, mapGlint)
            local saved = addon.db.battlegroundSummary.reputation[map]
            for _, sample in ipairs({ { "Alliance", allianceID, allianceArt }, { "Horde", hordeID, hordeArt } }) do
                addon.SetOverviewDebugValue("overviewfaction", sample[1])
                for level = 1, 5 do
                    addon.SetBattlegroundReputationDebug(level)
                    assert(mapEmblem.shown and mapEmblem.texture ==
                        ("%s%sReputation%d.tga"):format(emblemPath, sample[3], level + 3))
                    mapFill.parent.scripts.OnEnter(mapFill.parent)
                    assert(tooltipLines[#tooltipLines] == addon.L.overviewTestProgress:format(level == 5 and 100 or 50))
                    assert(mapEmblem.parent.reputation.factionID == sample[2])
                    mapFill.parent.scripts.OnLeave(mapFill.parent)
                end
            end
            addon.SetOverviewDebugValue("overviewfaction", nil)
            addon.SetBattlegroundReputationDebug(0)
            assert(addon.db.battlegroundSummary.reputation[map] == saved)
            assert(mapEmblem.texture == allianceEmblem)
            mapFill.parent.scripts.OnEnter(mapFill.parent)
            assert(tooltipLines[#tooltipLines] == "4000 / 4000")
            mapFill.parent.scripts.OnLeave(mapFill.parent)
            for _, reaction in ipairs({ 3, 0 }) do
                standing = reaction
                addon.RebuildBattlegroundSummary(addon.db)
                addon.RefreshBattlegroundSummary()
                assert(not mapEmblem.shown)
            end
            standing = 5
            addon.RebuildBattlegroundSummary(addon.db)
            bgTabs.Tabs[2].scripts.OnClick(bgTabs.Tabs[2])
            assert(arathiEmblem.shown and arathiEmblem.texture == emblemPath .. "ArathorReputation5.tga")
            bgTabs.Tabs[1].scripts.OnClick(bgTabs.Tabs[1])
            assert(emblem.shown and emblem.texture == emblemPath .. "SilverwingReputation5.tga")
        end
        local archive = {}
        local function Save(id, map, name, honor)
            local match = { id = id, map = map, name = name, localTeam = 1, winner = 1,
                duration = 895, finishedAt = #id + 90000, objectives = {},
                players = { { isSelf = true, honorableKills = 13, honorGained = honor } } }
            archive[id] = match
        end
        Save("w1", 489, "Warsong Fixture", 15)
        Save("w22", 489, "Warsong Fixture", 0)
        Save("a1", 529, "Arathi Fixture")
        Save("v1", 30, "Valley Fixture", 7)
        for index = 1, 4 do Save("z" .. index, 1000 + index, "Zulu Fixture " .. index, 0) end
        addon.db.battlegroundArchive = archive
        addon.RebuildBattlegroundSummary(addon.db)
        addon.RefreshBattlegroundSummary()
        assert(FindText(first, "26") and FindText(first, "15"))
        for index, key in ipairs({ "Warsong", "Arathi", "Darkspear", "Alterac" }) do
            local tab = bgTabs.Tabs[index]
            tab.scripts.OnClick(tab)
            assert(sideTabs[4].checked and bgTabs.selectedTab == index and tab.SelectedHighlight.shown)
            for other, name in ipairs(fullNames) do assert((FindText(book, name) ~= nil) == (other == index)) end
            local card = assert(FindText(book, fullNames[index])).parent.parent
            local bg = assert(FindRegion(card, "texture", "Interface\\AddOns\\NamesInRed\\Art\\Battleground" .. key .. ".tga"))
            assert(card.bounds == canvas and bg.parent.scale == 1 and not card.scripts.OnMouseUp)
            if index == 2 then assert(FindText(card, "13") and FindText(card, "-")) end
        end
        assert(#scrollFrames == scrollCount)
        sideTabs[1].scripts.OnClick(sideTabs[1], "LeftButton", true)
        assert(not bgTabs:IsVisible() and not FindText(book, addon.L.battlegroundAlteracTab))
        sideTabs[4].scripts.OnClick(sideTabs[4], "LeftButton", true)
        assert(bgTabs.selectedTab == 4 and FindText(book, addon.L.battlegroundAlterac))
        sideTabs[5].scripts.OnClick(sideTabs[5], "LeftButton", true)
        assert(sideTabs[5].checked and FindText(book, addon.L.battlegroundHistory))
        assert(FindText(book, "Warsong Fixture") and FindText(book, "Arathi Fixture"))
        addon.db.battlegroundArchive, addon.db.battlegroundSummary = nil, nil
        GetText, C_Reputation, UnitFactionGroup = nativeText, nil, previousFaction
        addon.RefreshBattlegroundArchive()
    end
    sideTabs[5].scripts.OnClick(sideTabs[5], "LeftButton", true)
    assert(sideTabs[5].checked and FindText(book, addon.L.noBattlegroundMatches))
    addon.SetBattlegroundDemo(true)
    assert(FindText(book, addon.L.battlegroundDemo) and not addon.db.battlegroundArchive and not results:IsShown())
    local list = scrollFrames[#scrollFrames]
    local first = assert(FindText(book, addon.L.battlegroundDemoWarsong)).parent
    local second = assert(FindText(book, addon.L.battlegroundDemoAlterac)).parent
    local third = assert(FindText(book, addon.L.battlegroundDemoArathi)).parent
    assert(first.match.finishedAt > second.match.finishedAt and second.match.finishedAt > third.match.finishedAt)
    assert(first:GetWidth() > 700 and first:GetHeight() < second:GetHeight())
    local victory = assert(FindText(first, addon.L.winTooltip))
    assert(victory.font == "GameFontNormal" and victory.parent:GetHeight() == 69)
    assert(victory.parent.anchor[5] == -(34 + first:GetHeight()) / 2)
    assert(FindText(second, addon.L.lossTooltip))
    assert(FindText(third, addon.L.drawOutcome) and FindText(book, addon.L.shortUnknownOutcome))
    local horde = "Interface\\Icons\\INV_BannerPVP_01"
    local alliance = "Interface\\Icons\\INV_BannerPVP_02"
    local neutralFlag = "Interface\\Icons\\INV_BannerPVP_03"
    assert(sideTabs[4].Icon.texture == "Interface\\Icons\\Achievement_BG_winWSG")
    local capture = assert(FindRegion(first, "texture", horde)).parent
    local returns = assert(FindRegion(first, "texture", neutralFlag)).parent
    capture.scripts.OnEnter(capture)
    assert(GameTooltip.title == addon.L.battlegroundDemoCaptures and GameTooltip.anchor == "ANCHOR_TOP")
    local lineCount = #tooltipLines
    returns.scripts.OnEnter(returns)
    assert(#tooltipLines == lineCount)
    assert(GameTooltip.title == addon.L.battlegroundDemoReturns and not FindText(first, addon.L.battlegroundDemoReturns))
    returns.scripts.OnLeave(returns)
    local damage = assert(FindRegion(first, "texture", "Interface\\Icons\\Ability_Warrior_Cleave")).parent
    local healing = assert(FindRegion(first, "texture", "Interface\\Icons\\Spell_Holy_Heal")).parent
    assert(FindText(damage, addon.L.battlegroundThousands:format(59)))
    assert(FindText(healing, addon.L.battlegroundThousands:format(4)))
    for _, sample in ipairs({ { 999, 999 }, { 1000, 1 }, { 3898, 4 }, { 59489, 59 }, { 124780, 125 } }) do
        local player = { isSelf = true, damageDone = sample[1], objectives = {} }
        local probe = addon.CreateBattlegroundCard(MockRegion(), 738)
        probe:SetMatch({ players = { player }, objectives = {}, finishedAt = 900 })
        local counter = assert(FindRegion(probe, "texture", "Interface\\Icons\\Ability_Warrior_Cleave")).parent
        assert(FindText(counter, sample[1] >= 1000 and addon.L.battlegroundThousands:format(sample[2]) or "999"))
        local beforeTooltip = #tooltipLines
        counter.scripts.OnEnter(counter)
        assert(GameTooltip.anchor == "ANCHOR_TOP")
        if sample[1] >= 1000 then
            assert(tooltipLines[#tooltipLines] == tostring(sample[1]) and #tooltipLines == beforeTooltip + 1)
        else
            assert(#tooltipLines == beforeTooltip)
        end
        probe:SetMatch({ players = {}, objectives = {}, finishedAt = 900 })
        assert(not GameTooltip:IsOwned(counter) and FindText(counter, "-"))
    end
    local originalMatch = first.match
    local match = { map = 489, localTeam = 0, players = {{ isSelf = true, faction = 1, objectives = {} }},
        objectives = { [42] = { id = 42, name = "Localized name" } }, finishedAt = 900 }
    first:SetMatch(match)
    assert(FindRegion(first, "texture", alliance) and not FindRegion(first, "texture", horde))
    assert(FindRegion(first, "texture", alliance).texcoords[1] == 0.08)
    match.map, match.objectives[42].iconName = nil, "custom-objective"
    first:SetMatch(match)
    local atlas = assert(FindRegion(first, "atlas", "custom-objective"))
    assert(atlas.texcoords[1] == 0)
    match.map, match.localTeam, match.players = 489, nil, {}
    first:SetMatch(match)
    assert(FindRegion(first, "texture", neutralFlag) and not FindRegion(first, "texture", alliance))
    first:SetMatch(originalMatch)
    assert(FindText(first, "-") and FindText(first, "0"))
    assert(not FindText(first, "Demo10-Preview"))
    SCORE_KILLING_BLOWS = "Außergewöhnlich lange lokalisierte Beschriftung für Todesstöße"
    local action = assert(FindRegion(first, "template", "CommonSquareIconButtonTemplate"))
    assert(action.Icon.texture == "Interface\\FriendsFrame\\InformationIcon" and action.tooltipAnchor == "ANCHOR_TOP")
    assert(FindText(first, addon.L.battlegroundDemoWarsong).anchor[5] == action.anchor[5])
    list:SetVerticalScroll(70)
    local openedBefore, closedBefore = opened, closed
    action.scripts.OnClick(action)
    local scoreboard = archiveScrolls[24]
    assert(results:IsShown() and results:GetWidth() > book:GetWidth() and #scoreboard.entries == 20)
    assert(scoreboard.entries[1].killingBlows == 20 and opened == openedBefore + 1 and closed == closedBefore)
    assert(not scoreboard.rows[1].scripts.OnEnter)
    assert(FindRegion(results, "atlas", "common-insideframe"))
    assert(FindText(results, "59K") and FindText(results, "4K"))
    assert(not FindText(results, "59489") and not FindText(results, "3898"))
    addon.RefreshBattlegroundArchive()
    assert(opened == openedBefore + 1 and closed == closedBefore)
    local sort = assert(FindText(results, SCORE_KILLING_BLOWS)).parent
    assert(sort.label.maxLines == 3 and sort.label.wordWrap and sort:GetWidth() >= 72)
    sort.scripts.OnEnter(sort)
    assert(GameTooltip.title == addon.L.battlegroundKillingBlows and GameTooltip.anchor == "ANCHOR_TOP")
    scoreboard.scripts.OnScroll()
    assert(not GameTooltip:IsOwned(sort))
    assert(sort.arrow.texture == "Interface\\Buttons\\UI-SortArrow" and sort.arrow.texcoords[3] == 0)
    sort.scripts.OnClick(sort)
    assert(scoreboard.entries[1].killingBlows == 1 and sort.arrow.texcoords[3] == 1)
    local flag = assert(FindText(results, addon.L.battlegroundDemoCaptures)).parent
    flag.scripts.OnClick(flag)
    assert(scoreboard.entries[1].objectives[42] == 1 and flag.arrow.shown)
    local damageHeader = assert(FindText(results, addon.L.battlegroundDamage)).parent
    assert(scoreboard.rows[1].values[6].anchor[4] == damageHeader.anchor[4])
    assert(damageHeader.arrow.anchor[1] == "BOTTOM")
    local visibleWidth = flag.parent.parent:GetWidth()
    local headersWidth = 0
    for _, header in ipairs(flag.parent.children) do
        if header.shown then headersWidth = headersWidth + header:GetWidth() end
    end
    assert(math.abs(visibleWidth - headersWidth) < 0.001)
    flag.scripts.OnEnter(flag)
    CloseEscape()
    assert(not GameTooltip:IsOwned(flag))
    assert(not results:IsShown() and book:IsShown() and list:GetVerticalScroll() == 70)
    assert(closed == closedBefore + 1)
    local secondAction = assert(FindRegion(second, "template", "CommonSquareIconButtonTemplate"))
    secondAction.scripts.OnClick(secondAction)
    assert(#scoreboard.entries == 80 and sort.arrow.texcoords[3] == 0)
    assert(FindText(results, addon.L.battlegroundDemoObjective:format(10))
        and not FindText(results, addon.L.battlegroundDemoCaptures))
    results.onCloseCallback()
    assert(not results:IsShown() and list:GetVerticalScroll() == 70)
    secondAction.scripts.OnClick(secondAction)
    addon.SetBattlegroundDemo(false)
    assert(not results:IsShown())
    assert(FindText(book, addon.L.noBattlegroundMatches) and not addon.db.battlegroundArchive)

    local unresolved = {
        id = "unresolved", name = "Unresolved local character", finishedAt = 99999,
        objectives = { [91] = { id = 91, name = "Verified objective metadata", iconName = "worldquest-icon-flag" } },
        players = { { name = "Enemy-Realm", faction = 0, killingBlows = 99, objectives = { [91] = 4 } } },
    }
    addon.db.battlegroundArchive = { unresolved = unresolved }
    addon.RefreshBattlegroundArchive()
    local partial = assert(FindText(book, unresolved.name)).parent
    assert(FindText(partial, "-") and not FindText(partial, "99"))
    local nativeObjective = assert(FindRegion(partial, "atlas", "worldquest-icon-flag")).parent
    assert(nativeObjective.children[1].anchor[3] == "LEFT")
    nativeObjective.scripts.OnEnter(nativeObjective)
    assert(GameTooltip.title == "Verified objective metadata" and GameTooltip.anchor == "ANCHOR_TOP")

    local raceRows = {
        { name = "First", raceName = "Ночная эльфийка", gender = 3, classToken = "HUNTER", killingBlows = 5, damageDone = 1001 },
        { name = "Second", raceName = "Гномка", gender = 3, classToken = "rogue", killingBlows = 4, damageDone = 1000 },
        { name = "Third", raceName = "Гном", gender = 2, classToken = "MAGE", killingBlows = 3, damageDone = 1002 },
        { name = "Fourth", raceName = "Небеснорожденная из Ваятелей ветра", gender = 3, killingBlows = 2 },
        { name = "Fifth", raceID = 34, gender = 2, killingBlows = 1 },
        { name = "Sixth", raceName = "Unverified", gender = 2 },
    }
    CLASS_ICON_TCOORDS = { HUNTER = {0, 0.25, 0, 0.25}, ROGUE = {0, 0.25, 0, 0.25}, MAGE = {0, 0.25, 0, 0.25} }
    GetRaceAtlas = function(race, sex, high) return (high and "raceicon128-" or "raceicon-") .. race .. "-" .. sex end
    local atlasLookup = C_Texture.GetAtlasInfo
    C_Texture.GetAtlasInfo = function(atlas)
        if atlas:match("^raceicon") then
            if atlas:match("skyborne") then return atlas:match("-c60$") and {} end
            return not atlas:match("-c60$") and {}
        end
        return atlasLookup(atlas)
    end
    unresolved.players = raceRows
    addon.OpenBattlegroundResults(unresolved)
    assert(scoreboard.rows[1].race.atlas == "raceicon128-nightelf-female")
    assert(scoreboard.rows[2].race.atlas == "raceicon128-gnome-female" and scoreboard.rows[2].class.shown)
    assert(scoreboard.rows[3].race.atlas == "raceicon128-gnome-male")
    assert(scoreboard.rows[4].race.atlas == "raceicon128-skyborne-female-c60")
    assert(scoreboard.rows[5].race.atlas == "raceicon128-darkirondwarf-male")
    assert(not scoreboard.rows[6].race.shown and not scoreboard.rows[6].class.shown)
    damageHeader.scripts.OnClick(damageHeader)
    assert(scoreboard.entries[1] == raceRows[3] and scoreboard.entries[2] == raceRows[1])
    unresolved.players = { raceRows[6] }
    addon.OpenBattlegroundResults(unresolved)
    assert(not scoreboard.rows[1].race.shown and not scoreboard.rows[1].class.shown)
    assert(scoreboard.rows[1].race.texcoords[1] == 0 and scoreboard.rows[1].race.texcoords[2] == 1)
    assert(addon.BattlegroundRaceToken("地精") == nil and addon.BattlegroundRaceToken("地精", "zhCN") == "goblin"
        and addon.BattlegroundRaceToken("地精", "zhTW") == "gnome")
    assert(addon.BattlegroundRaceToken("Nachtelfe") == "nightelf")
    C_AlliedRaces = { GetRaceInfoByID = function(id)
        if id == 95 then return { femaleName = "Localized client-only female form" } end
    end }
    assert(addon.BattlegroundRaceToken("Localized client-only female form") == "skyborne")
    addon.db.rivals["Player-verified"] = { race = "orc", sex = 3, class = "SHAMAN" }
    local knownRace, knownSex, knownClass = addon.BattlegroundPlayerAppearance({ guid = "Player-verified" })
    assert(knownRace == "orc" and knownSex == 3 and knownClass == "SHAMAN")

    assert(loadfile("NamesInRed/DebugSeeds.lua"))("NamesInRed", addon)
    local real, realArchive = addon.db, addon.db.battlegroundArchive
    for _, faction in ipairs({ "Alliance", "Horde" }) do
        local sample = addon.BuildGallerySeed(1000000000, faction)
        local rival = sample.rivals[1]
        local fights, maps = {}, {}
        for _, entry in ipairs(addon.RivalEncounters(sample.db, rival)) do
            if entry.origin == "world" then fights[#fights + 1] = entry end
        end
        assert(#fights == 7 and fights[1].zone == "Winterspring" and fights[3].zone == "Un'Goro Crater")
        local group = sample.db.skirmishes[fights[3].skirmishID]
        assert(#group.allies == 3 and #group.enemies == 3 and #group.events == 4)
        assert(addon.Ledger.JournalOutcome(group) == "win")
        local hk, honor = addon.Ledger.SkirmishRewards(group)
        assert(hk == 3 and honor == 24)
        local identities, counts = {}, 0
        for _, match in pairs(sample.db.battlegroundArchive) do
            local sideKills, sideDeaths, seen = { [0] = 0, [1] = 0 }, { [0] = 0, [1] = 0 }, {}
            for _, row in ipairs(match.players) do
                assert(not seen[row.guid] and row.honorableKills >= row.killingBlows)
                seen[row.guid] = true
                sideKills[row.faction] = sideKills[row.faction] + row.killingBlows
                sideDeaths[row.faction] = sideDeaths[row.faction] + row.deaths
                local identity = table.concat({ row.name, row.faction, row.gender, row.raceFile, row.classToken }, ":")
                assert(not identities[row.guid] or identities[row.guid] == identity)
                identities[row.guid] = identity
            end
            assert(sideKills[0] == sideDeaths[1] and sideKills[1] == sideDeaths[0])
            assert(#match.players == match.expectedCount and addon.BattlegroundLocalPlayer(match))
            maps[match.map], counts = true, counts + 1
        end
        assert(maps[489] and maps[529] and maps[2997] and maps[30] and counts == 19)
        assert(sample.matches.played == 19 and sample.matches.wins == 13 and sample.matches.losses == 6)
        local copy = addon.BuildGallerySeed(1000000000, faction)
        assert(copy.honor == sample.honor and copy.hk == sample.hk)
        assert(copy.db.battlegroundArchive["gallery-489-1"].finishedAt ==
            sample.db.battlegroundArchive["gallery-489-1"].finishedAt)
    end
    local gallery = addon.BuildGallerySeed(1000000000, "Alliance")
    addon.gallery = gallery
    addon.RefreshGalleryBook()
    local featured = gallery.rivals[1]
    assert(FindText(book, "Dargun Ironjaw"))
    assert(addon.JournalDatabase() == gallery.db and addon.db == real)
    assert(#rivalList.entries == 12)
    local world, bg = addon.Ledger.WorldRivalStats(gallery.db, featured), addon.Ledger.BattlegroundRivalStats(gallery.db, featured)
    assert(world.wins == 5 and world.losses == 2 and world.honorableKills == 5 and world.honor == 48)
    assert(bg.matches == 6 and bg.kills == 5 and bg.deaths == 4)
    local galleryHistoryTab = assert(FindText(book, addon.L.historyTab))
    galleryHistoryTab.scripts.OnClick(galleryHistoryTab)
    assert(FindText(book, "Winterspring") and not FindText(book, addon.L.personalScore))
    local galleryBattlesTab = assert(FindText(book, addon.L.rivalBattlesTab))
    galleryBattlesTab.scripts.OnClick(galleryBattlesTab)
    assert(FindText(book, "Warsong Gulch") and not FindText(book, addon.L.noRivalBattles))
    sideTabs[3].scripts.OnClick(sideTabs[3], "LeftButton", true)
    assert(FindText(book, "Winterspring") and not FindText(book, "Warsong Gulch"))
    sideTabs[5].scripts.OnClick(sideTabs[5], "LeftButton", true)
    local showcase = assert(FindText(book, "Warsong Gulch")).parent
    assert(showcase.match == gallery.db.battlegroundArchive["gallery-489-1"])
    local detailsAction = assert(FindRegion(showcase, "template", "CommonSquareIconButtonTemplate"))
    detailsAction.scripts.OnClick(detailsAction)
    assert(#scoreboard.entries == 20 and FindText(results, "Flag Captures") and FindText(results, "Flag Returns"))
    assert(FindText(results, "Mara Dawnward") and FindText(results, "Dargun Ironjaw"))
    addon.CloseBattlegroundResults()

    sideTabs[1].scripts.OnClick(sideTabs[1], "LeftButton", true)
    assert(FindText(book, tostring(gallery.honor)) and FindText(book, tostring(gallery.hk)))
    assert(FindText(book, "19") and FindText(book, "6"))
    addon.SetOverviewDebugValue("overviewfaction", "Horde")
    assert(FindRegion(book, "texture", "Interface\\AddOns\\NamesInRed\\Art\\HordeOverview.tga"))
    sideTabs[4].scripts.OnClick(sideTabs[4], "LeftButton", true)
    local galleryTabs = assert(FindText(book, addon.L.battlegroundWarsongTab)).parent
    for index, expected in ipairs({
        { "WarsongOutriders", 7, 72 }, { "Defilers", 6, 58 },
        { "DarkspearRaiders", 5, 36 }, { "Frostwolf", 6, 29 },
    }) do
        galleryTabs.Tabs[index].scripts.OnClick(galleryTabs.Tabs[index])
        local path = ("Interface\\AddOns\\NamesInRed\\Art\\%sReputation%d.tga"):format(expected[1], expected[2])
        assert(FindRegion(book, "texture", path))
        local key = ({ "Warsong", "Arathi", "Darkspear", "Alterac" })[index]
        local fillPath = "Interface\\AddOns\\NamesInRed\\Art\\Battleground" .. key .. "Fill.tga"
        local track = assert(FindRegion(book, "texture", fillPath)).parent
        track.scripts.OnEnter(track)
        assert(tooltipLines[#tooltipLines] == addon.L.overviewTestProgress:format(expected[3]))
        track.scripts.OnLeave(track)
    end
    addon.SetOverviewDebugValue("overviewfaction", nil)
    addon.gallery = nil
    addon.RefreshGalleryBook()
    assert(addon.JournalDatabase() == real and addon.db.battlegroundArchive == realArchive)
    assert(not addon.db.rivals[featured] and not FindText(book, tostring(gallery.honor)))

end
CheckBookLifecycle()
print("Journal opening, retained view state, profile, tooltip refresh, removal and reset checks passed")
