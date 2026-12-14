local addonName, addon = ...
local artPath = "Interface\\AddOns\\NamesInRed\\Art\\"
addon.swordsIconPath = artPath .. "CrossedSwords.tga"
addon.smallSkullIconPath = artPath .. "TooltipSkull.tga"
addon.defeatShieldPath = artPath .. "DefeatShield.tga"
addon.defeatStatIconPath = artPath .. "DefeatStatIcon.tga"
addon.honorableKillIconPath = artPath .. "HonorableKill.tga"
addon.battlefieldArtPath = artPath .. "Battlefield.tga"
addon.levelBadgePath = artPath .. "LevelBadge.tga"
addon.smallSwordsInset = 22
addon.characterHonorCurrencyID = 1792

function addon.IsHonorCurrency(id)
    local currencies = Constants and Constants.CurrencyConsts
    return id == addon.characterHonorCurrencyID or (currencies and type(id) == "number" and (id == currencies.CLASSIC_HONOR_CURRENCY_ID
        or id == currencies.HONOR_CURRENCY_ID or id == currencies.ACCOUNT_WIDE_HONOR_CURRENCY_ID))
end

function addon.HonorIconTexture(faction)
    -- Use the faction banners instead of the currency wallet's artwork.
    -- INV_Misc_Tournaments_Banner_Human / INV_Misc_Tournaments_Banner_Orc
    return faction == "Horde" and 255132 or 255130
end

function addon.AreNameplateIconsEnabled()
    return not addon.db or addon.db.showNameplateIcons ~= false
end

function addon.IsUnitTooltipEnabled()
    return not addon.db or addon.db.showUnitTooltip ~= false
end

function addon.ResetData()
    if not addon.db then return end
    if addon.CancelPendingDeath then addon.CancelPendingDeath() end
    if addon.ResetWorldTracking then addon.ResetWorldTracking() end
    if addon.ResetHonorTracking then addon.ResetHonorTracking() end
    if addon.ResetEarnedHonorTracking then addon.ResetEarnedHonorTracking() end
    addon.Ledger.Clear(addon.db)
    if addon.ClearDiagnostics then addon.ClearDiagnostics() end
    if addon.RefreshBook then addon.RefreshBook(true) end
    if addon.RefreshNameplates then addon.RefreshNameplates() end
    if addon.RefreshUnitTooltip then addon.RefreshUnitTooltip() end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, loadedName)
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent(event)
        addon.ReconcileManualRivals(addon.db)
        return
    elseif event == "PLAYER_TARGET_CHANGED" then
        addon.ResolveRivalName("target")
        return
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        addon.ResolveRivalName("mouseover")
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        addon.ResolveRivalName("target")
        addon.ResolveRivalName("mouseover")
        return
    elseif loadedName ~= addonName then
        return
    end
    self:UnregisterEvent("ADDON_LOADED")

    local db = addon.Ledger.Open(NamesInRedDB, NamesInRedDebugDB)
    if db then
        if addon.RestoreDeathLevels then addon.RestoreDeathLevels(db, NamesInRedDebugDB) end
        NamesInRedDB = db
        addon.db = db
        self:RegisterEvent("PLAYER_LOGIN")
        self:RegisterEvent("PLAYER_TARGET_CHANGED")
        self:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end)
