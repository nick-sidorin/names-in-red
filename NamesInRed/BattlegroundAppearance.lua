local _, addon = ...
local Read, Value = addon.SafeRead, addon.Readable

-- Male and female scoreboard display names from the localized Forever
-- ChrRaces table (client file token and rows with a playable race bit).
local races = {
    bloodelf = {
        { 10 },
        {
            "Blood Elf", "Blutelf", "Elfe de sang", "Elfo Sangrento", "Elfo de sangre", "Эльф крови",
            "血精灵", "血精靈", "블러드 엘프",
        },
    },
    darkirondwarf = {
        { 34 },
        {
            "Anão Ferro Negro", "Dark Iron Dwarf", "Dunkeleisenzwerg", "Enano Hierro Negro",
            "Nain sombrefer", "Дворф из клана Черного Железа", "黑鐵矮人", "黑铁矮人", "검은무쇠 드워프",
        },
    },
    dracthyr = {
        { 52, 70 },
        {
            "Dracthyr", "Драктир", "半龍人", "龙希尔", "드랙티르",
        },
    },
    draenei = {
        { 11 },
        {
            "Draenei", "Draeneï", "Дреней", "德莱尼", "德萊尼", "드레나이",
        },
    },
    dwarf = {
        { 3 },
        {
            "Anã", "Anão", "Dwarf", "Enana", "Enano", "Nain", "Zwerg", "Zwergin", "Дворф",
            "Дворфийка", "矮人", "드워프",
        },
    },
    earthendwarf = {
        { 84, 85 },
        {
            "Earthen", "Irdene", "Irdener", "Terrana", "Terrano", "Terrestre", "Terránea",
            "Terráneo", "Земельник", "土灵", "土靈", "토석인",
        },
    },
    gnome = {
        { 7 },
        {
            "Gnom", "Gnoma", "Gnome", "Gnomida", "Gnomo", "Гном", "Гномка", "侏儒", "地精", "노움",
        },
    },
    goblin = {
        { 9 },
        {
            "Gobelin", "Goblin", "Goblina", "Гоблин", "哥布林", "地精", "고블린",
        },
    },
    harronir = {
        { 86 },
        {
            "Haranir", "Харанир", "哈拉尼爾", "哈籁尼尔", "하라니르",
        },
    },
    highmountaintauren = {
        { 28 },
        {
            "Highmountain Tauren", "Hochbergtauren", "Tauren Altamontês", "Tauren Monte Alto",
            "Tauren de Altamontaña", "Tauren de Haut-Roc", "Таурен Крутогорья", "至高岭牛头人", "高嶺牛頭人",
            "높은산 타우렌",
        },
    },
    human = {
        { 1 },
        {
            "Humain", "Human", "Humana", "Humano", "Mensch", "Человек", "人类", "人類", "인간",
        },
    },
    kultiran = {
        { 32 },
        {
            "Ciudadano de Kul Tiras", "Kul Tiran", "Kul Tiraner", "Kultirano", "Kultirassien",
            "Kultireno", "Култирасец", "库尔提拉斯人", "庫爾提拉斯人", "쿨 티란",
        },
    },
    lightforgeddraenei = {
        { 30 },
        {
            "Draenei Forjado a Luz", "Draenei forjado por la Luz", "Draenei templeluz",
            "Draeneï sancteforge", "Lichtgeschmiedeter Draenei", "Lightforged Draenei",
            "Озаренный дреней", "光鑄德萊尼", "光铸德莱尼", "빛벼림 드레나이",
        },
    },
    magharorc = {
        { 36 },
        {
            "Mag'har", "Mag'har Orc", "Orc Mag'har", "Orc mag’har", "Orco Mag'har", "Orco mag'har",
            "Маг'хар", "玛格汉兽人", "瑪格哈獸人", "마그하르 오크",
        },
    },
    mechagnome = {
        { 37 },
        {
            "Gnomecânico", "Mecagnomo", "Mechagnom", "Mechagnome", "Mécagnome", "Механогном", "机械侏儒",
            "機械地精", "기계노움",
        },
    },
    nightborne = {
        { 27 },
        {
            "Filho da Noite", "Nachtgeborener", "Natonocturno", "Nightborne", "Nocheterna",
            "Sacrenuit", "Ночнорожденный", "夜之子", "夜裔精靈", "나이트본",
        },
    },
    nightelf = {
        { 4 },
        {
            "Elfa Noturna", "Elfa de la noche", "Elfe de la nuit", "Elfo Noturno",
            "Elfo de la noche", "Nachtelf", "Nachtelfe", "Night Elf", "Ночная эльфийка",
            "Ночной эльф", "夜精靈", "暗夜精灵", "나이트 엘프",
        },
    },
    orc = {
        { 2 },
        {
            "Orc", "Orca", "Orco", "Orquisa", "Орк", "Орчиха", "兽人", "獸人", "오크",
        },
    },
    pandaren = {
        { 24, 25, 26 },
        {
            "Pandaren", "Пандарен", "熊猫人", "熊貓人", "판다렌",
        },
    },
    scourge = {
        { 5 },
        {
            "Mort-vivant", "Morta-viva", "Morto-vivo", "No-muerta", "No-muerto", "Undead", "Untote",
            "Untoter", "Нежить", "不死族", "亡灵", "언데드",
        },
    },
    skyborne = {
        { 95, 96 },
        {
            "Celonata Moldavento", "Celonata da Alta Ordem", "Celonato Moldavento",
            "Celonato da Alta Ordem", "Cielonata Formavientos", "Cielonata de la Orden Eminente",
            "Cielonata de la Suma Orden", "Cielonato Formavientos", "Cielonato de la Orden Eminente",
            "Cielonato de la Suma Orden", "High Order Skyborne", "Himmelsgeborene der Windformer",
            "Himmelsgeborene des Hohen Ordens", "Himmelsgeborener der Windformer",
            "Himmelsgeborener des Hohen Ordens", "Windshaper Skyborne", "Éolide de l’Ordre suprême",
            "Éolide sculpte-vents", "Небеснорожденная из Ваятелей ветра",
            "Небеснорожденная из Высшего ордена", "Небеснорожденный из Ваятелей ветра",
            "Небеснорожденный из Высшего ордена", "塑風者天裔精靈", "塑风者天裔", "高天盟天裔精靈", "高阶会天裔",
            "고등 마법원 스카이본", "바람구체자 스카이본",
        },
    },
    tauren = {
        { 6 },
        {
            "Tauren", "Taurena", "Таурен", "Тауренка", "牛头人", "牛頭人", "타우렌",
        },
    },
    troll = {
        { 8 },
        {
            "Trol", "Trolesa", "Troll", "Тролль", "巨魔", "食人妖", "트롤",
        },
    },
    voidelf = {
        { 29 },
        {
            "Elfe du Vide", "Elfo Caótico", "Elfo del Vacío", "Leerenelf", "Void Elf", "Эльф Бездны",
            "虚空精灵", "虛無精靈", "공허 엘프",
        },
    },
    vulpera = {
        { 35 },
        {
            "Vulpera", "Vulpérin", "Вульпера", "狐人", "狐狸人", "불페라",
        },
    },
    worgen = {
        { 22 },
        {
            "Huargen", "Worgen", "Ворген", "狼人", "늑대인간",
        },
    },
    zandalaritroll = {
        { 31 },
        {
            "Trol Zandalari", "Trol zandalari", "Troll Zandalari", "Troll zandalari",
            "Zandalari Troll", "Zandalaritroll", "Зандалар", "贊達拉食人妖", "赞达拉巨魔", "잔달라 트롤",
        },
    },
}
local raceByName, raceByID = {}, {}
for token, race in pairs(races) do
    for _, id in ipairs(race[1]) do raceByID[id] = token end
    for _, name in ipairs(race[2]) do
        if raceByName[name] == nil then
            raceByName[name] = token
        elseif raceByName[name] ~= token then
            raceByName[name] = false
        end
    end
end

local function Text(value)
    value = Value(value)
    if type(value) == "string" and value ~= "" then return value end
end

local function Sex(value)
    value = Value(value)
    if value == 2 or value == 3 then return value end
end

local nativeNames
local function RaceInfo(getter, id)
    local info = Read(getter, id)
    if type(info) == "table" and (not canaccesstable or canaccesstable(info)) then return info end
end

local function NativeRaceToken(name)
    if not name then return end
    if not nativeNames then
        local getRace = C_CreatureInfo and C_CreatureInfo.GetRaceInfo
        local getAlliedRace = C_AlliedRaces and C_AlliedRaces.GetRaceInfoByID
        if not (getRace or getAlliedRace) then return end
        local names = {}
        local function Add(label, token)
            label = Text(label)
            if not label then return end
            if names[label] == nil then names[label] = token
            elseif names[label] ~= token then names[label] = false end
        end
        for id, token in pairs(raceByID) do
            local race, allied = RaceInfo(getRace, id), RaceInfo(getAlliedRace, id)
            if race then Add(race.raceName, token) end
            if allied then
                Add(allied.maleName, token)
                Add(allied.femaleName, token)
            end
        end
        nativeNames = names
    end
    return nativeNames[name] or nil
end

function addon.BattlegroundRaceToken(name, captureLocale)
    name = Text(name)
    if name == "地精" then
        if captureLocale == "zhCN" then return "goblin" end
        if captureLocale == "zhTW" then return "gnome" end
        return
    end
    local token = raceByName[name]
    if token == nil then return NativeRaceToken(name) end
    return token or nil
end

local function RaceFromID(id)
    if type(id) ~= "number" then return end
    local getRace = C_CreatureInfo and C_CreatureInfo.GetRaceInfo
    local info = RaceInfo(getRace, id)
    if info then
        local token = Text(info.clientFileString)
        if token then return token:lower() end
    end
    return raceByID[id]
end

function addon.BattlegroundPlayerAppearance(row)
    local file, id = Text(row.raceFile), Value(row.raceID)
    local race = file and file:lower() or RaceFromID(id) or addon.BattlegroundRaceToken(row.raceName)
    local sex, class = Sex(row.gender), Text(row.classToken)
    local guid = Text(row.guid)
    if guid and guid:match("^Player%-") and not (race and sex and class) then
        local knownRace, knownSex, knownClass = addon.RivalAppearance(guid)
        if Read(UnitGUID, "player") == guid then
            local _, localRace = Read(UnitRace, "player")
            local _, localClass = Read(UnitClass, "player")
            knownRace, knownSex, knownClass = localRace or knownRace, Read(UnitSex, "player") or knownSex,
                localClass or knownClass
        end
        local rival = addon.db and addon.db.rivals and addon.db.rivals[guid]
        knownRace = Text(knownRace) or (rival and Text(rival.race))
        if knownRace then
            knownRace = knownRace:lower()
            if not race or race == knownRace then
                race = race or knownRace
                sex = sex or Sex(knownSex) or (rival and Text(rival.race)
                    and rival.race:lower() == race and Sex(rival.sex))
            end
        end
        class = class or Text(knownClass) or (rival and Text(rival.class))
    end
    return race, sex, class and class:upper()
end

function addon.SetBattlegroundRaceIcon(icon, race, sex)
    if race and (sex == 2 or sex == 3) and GetRaceAtlas then
        local gender = sex == 3 and "female" or "male"
        if addon.ApplyAtlas(icon, GetRaceAtlas(race, gender, true) .. "-c60", true)
            or addon.ApplyAtlas(icon, GetRaceAtlas(race, gender) .. "-c60", true) then return true end
    end
    return addon.SetRaceIcon(icon, race, sex)
end
