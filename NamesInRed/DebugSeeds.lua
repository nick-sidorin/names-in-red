local _, addon = ...

-- Each side can be played as the local faction. The first Alliance and Horde
-- characters are the recurring rivals in the first three battles.
local alliance = {
    { "Alden Dawnshield", 1, "human", "Human", 2, "WARRIOR", "Warrior", 55 },
    { "Mira Goldwhisper", 1, "human", "Human", 3, "PRIEST", "Priest", 54 },
    { "Daren Wildwood", 4, "nightelf", "Night Elf", 2, "HUNTER", "Hunter", 55 },
    { "Thoren Ironbrook", 3, "dwarf", "Dwarf", 2, "PALADIN", "Paladin", 56 },
    { "Lysa Starwind", 7, "gnome", "Gnome", 3, "MAGE", "Mage", 52 },
    { "Halea Mistwood", 4, "nightelf", "Night Elf", 3, "DRUID", "Druid", 57 },
    { "Kaela Thornwake", 4, "nightelf", "Night Elf", 3, "ROGUE", "Rogue", 53 },
    { "Perrin Emberwick", 7, "gnome", "Gnome", 2, "WARLOCK", "Warlock", 58 },
    { "Borin Flintforge", 3, "dwarf", "Dwarf", 2, "WARRIOR", "Warrior", 55 },
    { "Nara Brightstone", 3, "dwarf", "Dwarf", 3, "HUNTER", "Hunter", 54 },
    { "Elara Goldleaf", 1, "human", "Human", 3, "MAGE", "Mage", 56 },
    { "Arden Swiftbrook", 1, "human", "Human", 2, "ROGUE", "Rogue", 54 },
}
local horde = {
    { "Dargun Ironjaw", 2, "orc", "Orc", 2, "SHAMAN", "Shaman", 56 },
    { "Morga Duskwhisper", 5, "scourge", "Undead", 3, "PRIEST", "Priest", 54 },
    { "Ragor Ashspear", 8, "troll", "Troll", 2, "HUNTER", "Hunter", 55 },
    { "Brakka Bonewind", 6, "tauren", "Tauren", 2, "WARRIOR", "Warrior", 57 },
    { "Fenrik Coldwater", 8, "troll", "Troll", 2, "MAGE", "Mage", 55 },
    { "Vesha Reedthorn", 6, "tauren", "Tauren", 3, "DRUID", "Druid", 53 },
    { "Cressa Ashveil", 5, "scourge", "Undead", 3, "ROGUE", "Rogue", 54 },
    { "Ghash Emberfang", 2, "orc", "Orc", 2, "WARLOCK", "Warlock", 58 },
    { "Ograth Stormtusk", 2, "orc", "Orc", 2, "WARRIOR", "Warrior", 55 },
    { "Zekka Suncleft", 8, "troll", "Troll", 3, "HUNTER", "Hunter", 54 },
    { "Uldren Grimwatch", 5, "scourge", "Undead", 2, "MAGE", "Mage", 56 },
    { "Tavra Ironleaf", 2, "orc", "Orc", 3, "ROGUE", "Rogue", 54 },
}
local zones = {
    winter = { 1452, "Winterspring" },
    crater = { 1449, "Un'Goro Crater" },
    plaguelands = { 1423, "Eastern Plaguelands" },
    silithus = { 1451, "Silithus" },
    felwood = { 1448, "Felwood" },
    western = { 1422, "Western Plaguelands" },
}

-- Roster numbers select characters above. Blows use positions in the current
-- rosters, with "me" for the local player. Honor is the local player's award.
local fights = {
    { "winter-rematch", 9, "winter", 0.604, 0.377,
      allies = { 1, 2 }, enemies = { 1, 2 }, blows = {
          { 21, "me", "enemy2", 7 }, { 37, "enemy1", "me" }, { 73, "ally2", "enemy1", 9 },
      } },
    { "winter-road", 23, "winter", 0.575, 0.360,
      allies = { 1 }, enemies = { 1 }, blows = { { 44, "enemy1", "me" } } },
    { "crater-camp", 1127, "crater", 0.437, 0.089,
      allies = { 1, 2, 3 }, enemies = { 1, 4, 5 }, blows = {
          { 18, "me", "enemy3", 6 }, { 53, "enemy2", "ally3" },
          { 79, "ally2", "enemy2", 8 }, { 104, "me", "enemy1", 10 },
      } },
    { "chapel-road", 1241, "plaguelands", 0.742, 0.528,
      allies = { 1, 3, 4, 5, 6 }, enemies = { 3, 4, 6, 8, 9, 10 }, blows = {
          { 29, "ally2", "enemy4", 8 }, { 52, "enemy2", "ally5" }, { 60, "enemy6", "ally2" },
          { 86, "me", "enemy6", 7 }, { 104, "enemy5", "ally4" },
          { 129, "enemy1", "me" }, { 156, "enemy3", "ally3" },
      } },
    { "plaguelands-crossing", 1280, "western", 0.462, 0.714,
      allies = { 1, 3 }, enemies = { 8 }, incomplete = true, blows = { { 19, "enemy1", "me" } } },
    { "silithus-ridge", 2923, "silithus", 0.524, 0.367,
      allies = { 1, 2, 4, 5 }, enemies = { 2, 5, 9, 11 }, blows = {
          { 24, "ally3", "enemy2", 7 }, { 35, "enemy3", "ally4" }, { 62, "me", "enemy1", 6 },
          { 79, "enemy4", "ally3" }, { 91, "me", "enemy4", 8 }, { 138, "me", "enemy3", 9 },
      } },
    { "silithus-camp", 2987, "silithus", 0.497, 0.377,
      allies = { 1 }, enemies = { 11 }, blows = { { 31, "enemy1", "me" } } },
    { "felwood-fork", 4371, "felwood", 0.514, 0.830,
      allies = { 1, 2 }, enemies = { 7, 12 }, blows = {
          { 16, "enemy1", "ally2" }, { 32, "me", "enemy2", 8 }, { 58, "enemy1", "me" },
      } },
    { "felwood-path", 4380, "felwood", 0.513, 0.856,
      allies = { 1 }, enemies = { 7 }, blows = { { 17, "me", "enemy1", 10 } } },
    { "crater-trail", 5612, "crater", 0.691, 0.789,
      allies = { 1 }, enemies = { 3 }, blows = { { 26, "me", "enemy1", 7 } } },
    { "winter-bridge", 7198, "winter", 0.374, 0.374,
      allies = { 1, 2 }, enemies = { 6 }, blows = { { 54, "me", "enemy1", 5 } } },
    { "plaguelands-farm", 8654, "western", 0.408, 0.528,
      allies = { 1 }, enemies = { 12 }, blows = { { 38, "enemy1", "me" } } },
}

local function Appearance(profile, id)
    local name, raceID, race, englishRace, sex, class, englishClass, level = unpack(profile)
    local raceInfo = C_CreatureInfo and C_CreatureInfo.GetRaceInfo and C_CreatureInfo.GetRaceInfo(raceID)
    local classes = sex == 3 and LOCALIZED_CLASS_NAMES_FEMALE or LOCALIZED_CLASS_NAMES_MALE
    return { id = id, name = name, race = race, raceLabel = raceInfo and raceInfo.raceName or englishRace,
        sex = sex, class = class, classLabel = classes and classes[class] or englishClass, level = level }
end

local function SeedBattle(db, fight, now, friendly, opposing, faction, gallery)
    local key, minutesAgo, zone, x, y = unpack(fight)
    local mapID, englishZone = unpack(zones[zone])
    local map = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local time = now - minutesAgo * 60
    local startedAt = time - fight.blows[#fight.blows][1]
    local battle = { time = time, startedAt = startedAt, zone = map and map.name or englishZone, mapID = mapID,
        x = x, y = y, demoFaction = faction, rosterComplete = not fight.incomplete, allies = {}, enemies = {}, events = {}, rewards = {} }
    local participants = {}
    for i, profile in ipairs(fight.allies) do
        local token = i == 1 and "me" or "ally" .. i
        local useGalleryPlayer = i == 1 and gallery
        local player = Appearance(useGalleryPlayer and gallery.character or friendly[profile],
            useGalleryPlayer and gallery.playerID or token)
        player.isSelf = i == 1 or nil
        battle.allies[i], participants[token] = player, player
    end
    for i, profile in ipairs(fight.enemies) do
        local id = gallery and gallery.rivals[profile] or "seed:rival:" .. profile
        local enemy = Appearance(opposing[profile], id)
        enemy.rivalID = id
        battle.enemies[i], participants["enemy" .. i] = enemy, enemy

        local rival = addon.Ledger.Add(db, id, enemy.name)
        rival.demoFaction = faction
        rival.race, rival.sex, rival.class = enemy.race, enemy.sex, enemy.class
        rival.raceLabel, rival.classLabel = enemy.raceLabel, enemy.classLabel
    end
    local dead, actions = {}, {}
    for _, blow in ipairs(fight.blows) do
        local second, killer, victim, honor = unpack(blow)
        local actorID, targetID = participants[killer].id, participants[victim].id
        battle.events[#battle.events + 1] = { kind = "kill", actorID = actorID, targetID = targetID, time = startedAt + second }
        local event = battle.events[#battle.events]
        if honor then battle.rewards[targetID] = { honorableKills = 1, honor = honor } end
        if gallery then
            event.offset, event.segmentIndex = second, 1
            if honor and killer ~= "me" and not dead[gallery.playerID] then
                actions[#actions + 1] = { kind = "harmful-aura", actorID = gallery.playerID, targetID = targetID,
                    first = second - 2, last = second - 2, count = 1, targetIsPlayer = true }
            end
            dead[targetID] = true
        end
    end
    if gallery then
        battle.origin = "world"
        local duration = fight.blows[#fight.blows][1]
        local units = {}
        for _, participant in pairs(participants) do
            units[participant.id] = { dead = dead[participant.id] == true, combat = false }
        end
        battle.observation = {
            segments = { { offset = 0, duration = duration, actions = actions } },
            assessment = {},
            participation = { state = "finalized", boundary = "quiet-timeout",
                first = { offset = duration + 1, units = units }, last = { offset = duration + 2, units = units } },
        }
    end
    addon.Ledger.SaveSkirmish(db, "seed:battle:" .. key, battle)
end

function addon.ClearDebugSeeds()
    local removed = 0
    for id in pairs(addon.db.skirmishes or {}) do
        if id:match("^seed:") then addon.Ledger.RemoveSkirmish(addon.db, id) end
    end
    for id in pairs(addon.db.rivals) do
        if id:match("^seed:") then
            addon.Ledger.Remove(addon.db, id)
            removed = removed + 1
        end
    end
    return removed
end

function addon.AddDebugSeeds(now, faction)
    addon.ClearDebugSeeds()
    faction = faction or addon.PlayerFaction()
    faction = faction == "Horde" and "Horde" or "Alliance"
    local friendly, opposing = alliance, horde
    if faction == "Horde" then friendly, opposing = horde, alliance end
    for _, fight in ipairs(fights) do SeedBattle(addon.db, fight, now, friendly, opposing, faction) end
    return #opposing
end

local localCharacters = {
    Alliance = { "Mara Dawnward", 1, "human", "Human", 3, "PALADIN", "Paladin", 57 },
    Horde = { "Kargan Ashhide", 2, "orc", "Orc", 2, "WARRIOR", "Warrior", 57 },
}

-- These bouts fill out the featured rival's story alongside the seed's
-- Winterspring rematch and loss and the three-on-three Un'Goro fight.
local galleryRematch = {
    "winter-rematch", 9, "winter", 0.604, 0.377, allies = { 1, 2 }, enemies = { 1, 2 },
    blows = { { 21, "me", "enemy2", 7 }, { 37, "enemy1", "ally2" }, { 73, "me", "enemy1", 9 } },
}
local galleryFights = {
    { "felwood-ambush", 2206, "felwood", 0.411, 0.587,
        allies = { 1 }, enemies = { 1 }, blows = { { 27, "me", "enemy1", 10 } } },
    { "silithus-patrol", 3478, "silithus", 0.418, 0.381,
        allies = { 1, 6 }, enemies = { 1, 7 },
        blows = { { 31, "me", "enemy2", 7 }, { 47, "enemy1", "ally2" }, { 68, "enemy1", "me" } } },
    { "caer-darrow", 5723, "western", 0.671, 0.744,
        allies = { 1 }, enemies = { 1 }, blows = { { 62, "me", "enemy1", 8 } } },
    { "plaguewood-outskirts", 8213, "plaguelands", 0.306, 0.191,
        allies = { 1, 5 }, enemies = { 1, 10 },
        blows = { { 25, "enemy2", "ally2" }, { 40, "me", "enemy2", 6 }, { 79, "me", "enemy1", 11 } } },
}

-- Each signed duration specifies one completed match and its result from
-- the local side. The first Warsong match is the gallery scoreboard.
local galleryMaps = {
    { id = 489, name = "Warsong Gulch", teamSize = 10, standing = 7, progress = 72,
        schedule = { 1312, 1063, -1147, 913, -1008, 1510, 844 },
        objectives = { { 42, "Flag Captures" }, { 44, "Flag Returns" } } },
    { id = 529, name = "Arathi Basin", teamSize = 15, standing = 6, progress = 58,
        schedule = { -1256, 964, 1093, -1071, 887 },
        objectives = { { 122, "Bases Assaulted" }, { 123, "Bases Defended" } } },
    { id = 2997, name = "Darkspear Islands", teamSize = 15, standing = 5, progress = 36,
        schedule = { 889, -936, 1023, 813 } },
    { id = 30, name = "Alterac Valley", teamSize = 40, standing = 6, progress = 29,
        schedule = { 1972, -2341, 1763 } },
}

local reserves = {
    Alliance = {
        { "Edrin", "Sylva", "Aldric", "Lethia", "Brennan", "Talindra", "Garron" },
        { "Dawnfield", "Starbough", "Ashmere", "Frostgrove", "Oakwarden", "Embercrest" },
    },
    Horde = {
        { "Vekar", "Zulani", "Dreth", "Nerissa", "Mokar", "Tazri", "Rokan" },
        { "Stonehorn", "Ashstalker", "Bramblehide", "Duskfang", "Redtusk", "Stormhide" },
    },
}

local function GalleryPlayer(profile, id, team, position, battleIndex, minutes, won)
    local player = Appearance(profile, id)
    local class = player.class
    local healer = class == "PRIEST" or class == "DRUID"
    local pressure = (position * 11 + battleIndex * 7) % 17
    local kills = healer and pressure % 3 or math.floor(pressure * minutes / 20) + 1
    local hk = kills + math.floor((pressure + 5) * minutes / 14)
    return {
        guid = id, name = player.name, faction = team, gender = player.sex,
        raceFile = player.race, raceName = player.raceLabel, classToken = class, className = player.classLabel,
        killingBlows = kills, deaths = 0, honorableKills = hk,
        damageDone = math.floor((kills * 2410 + pressure * 886 + minutes * 335) * (healer and 0.4 or 1)),
        healingDone = healer and (pressure * 3246 + minutes * 1879)
            or ((class == "PALADIN" or class == "SHAMAN" or class == "WARLOCK") and pressure * 394 or 0),
        honorGained = (won and 134 or 62) + hk * 3, objectives = {},
    }
end

local function FillGalleryTeam(gallery, ownSide, faction, profiles, match, count, battleIndex, featured)
    local players = {}
    local team = ownSide and match.localTeam or 1 - match.localTeam
    for position = 1, count do
        local profileIndex = (position + battleIndex * 3 - 2) % #profiles + 1
        local profile = profiles[profileIndex]
        local id
        if position == 1 and ownSide then
            id, profile = gallery.playerID, gallery.character
        elseif position == 1 and featured and not ownSide then
            id, profile = gallery.rivals[1], profiles[1]
        elseif position <= #profiles and (ownSide or profileIndex ~= 1) then
            id = ownSide and ("Player-0-GalleryFriendly%02d"):format(profileIndex) or gallery.rivals[profileIndex]
        else
            profile = profiles[(position - 1) % #profiles + 1]
            local pool = reserves[faction]
            local reserve = position - 1
            local name = pool[1][reserve % #pool[1] + 1] .. " "
                .. pool[2][math.floor(reserve / #pool[1]) % #pool[2] + 1]
            profile = { name, unpack(profile, 2) }
            id = ("Player-0-Gallery%sReserve%d"):format(faction, position)
        end
        local row = GalleryPlayer(profile, id, team, position, battleIndex,
            math.floor(match.duration / 60), match.winner == team)
        row.isSelf = id == gallery.playerID or nil
        players[position] = row
        match.players[#match.players + 1] = row
    end
    return players
end

local function GalleryScoreboard(gallery, friendly, opposing, match, map, battleIndex, featured)
    local opposite = gallery.faction == "Alliance" and "Horde" or "Alliance"
    local myTeam = FillGalleryTeam(gallery, true, gallery.faction, friendly, match, map.teamSize, battleIndex, featured)
    local theirTeam = FillGalleryTeam(gallery, false, opposite, opposing, match, map.teamSize, battleIndex, featured)
    local function FinishTeam(attackers, defenders)
        local nextVictim = 0
        for _, player in ipairs(attackers) do
            for _ = 1, player.killingBlows do
                local victim = defenders[nextVictim % #defenders + 1]
                victim.deaths = victim.deaths + 1
                nextVictim = nextVictim + 1
            end
        end
        for index, objective in ipairs(map.objectives or {}) do
            local id = objective[1]
            match.objectives[id] = { id = id, name = objective[2], orderIndex = index }
            for _, row in ipairs(attackers) do row.objectives[id] = 0 end
            local points
            if map.id == 489 then
                points = index == 1 and (attackers[1].faction == match.winner and 3 or battleIndex % 3) or 5
            else
                points = attackers[1].faction == match.winner and 9 or 6
            end
            for point = 1, points do
                local row = attackers[(point * (index + 2) + battleIndex) % #attackers + 1]
                row.objectives[id] = row.objectives[id] + 1
            end
        end
    end
    FinishTeam(myTeam, theirTeam)
    FinishTeam(theirTeam, myTeam)
    return myTeam[1], theirTeam[1]
end

local function GalleryBattleEvidence(gallery, match, player, rival, scoredKill, scoredDeath)
    local time = match.finishedAt - math.floor(match.duration / 3)
    local battle = {
        time = time, origin = "battleground", instanceMapID = match.map,
        allies = { { id = player.guid, isSelf = true } },
        enemies = { { id = rival.guid, rivalID = rival.guid } }, events = {},
    }
    if scoredKill and player.killingBlows > 0 and rival.deaths > 0 then
        battle.events[#battle.events + 1] = { kind = "kill", source = "party-kill", time = time,
            actorID = player.guid, targetID = rival.guid }
    end
    if scoredDeath and rival.killingBlows > 0 and player.deaths > 0 then
        battle.events[#battle.events + 1] = { kind = "kill", source = "death-recap", time = time + 12,
            recapTimestamp = time + 12.25, actorID = rival.guid, targetID = player.guid }
    end
    addon.Ledger.SaveSkirmish(gallery.db, "seed:encounter:" .. match.id, battle)
end

function addon.BuildGallerySeed(now, faction)
    faction = faction or addon.PlayerFaction()
    faction = faction == "Horde" and "Horde" or "Alliance"
    local friendly, opposing = alliance, horde
    if faction == "Horde" then friendly, opposing = horde, alliance end
    local db = { version = 1, rivals = {}, battlegroundArchive = {} }
    local gallery = {
        anchor = now, db = db, faction = faction, playerID = "Player-0-GalleryLocal",
        character = localCharacters[faction], rivals = {}, reputation = {}, rank = 10, progress = 68,
        matches = { played = 0, wins = 0, losses = 0 },
    }
    for i in ipairs(opposing) do gallery.rivals[i] = ("Player-0-GalleryRival%02d"):format(i) end
    for index, fight in ipairs(fights) do
        SeedBattle(db, index == 1 and galleryRematch or fight, now, friendly, opposing, faction, gallery)
    end
    for _, fight in ipairs(galleryFights) do SeedBattle(db, fight, now, friendly, opposing, faction, gallery) end

    local awards = addon.Ledger.JournalRewards(db)
    local localTeam = faction == "Alliance" and 1 or 0
    for mapIndex, map in ipairs(galleryMaps) do
        local mapID = map.id
        gallery.reputation[mapID] = { standing = map.standing, progress = map.progress }
        for index, seconds in ipairs(map.schedule) do
            local finishedAt = now - (index - 1) * 86400 - mapIndex * 7200
            local id, won = ("gallery-%d-%d"):format(mapID, index), seconds > 0
            local match = { id = id, map = mapID, name = map.name, localTeam = localTeam, winner = won and localTeam or 1 - localTeam,
                duration = math.abs(seconds), finishedAt = finishedAt, expectedCount = map.teamSize * 2,
                players = {}, objectives = {}, hasScoreboard = true }
            local featured = index <= 2 and mapIndex <= 3
            local player, rival = GalleryScoreboard(gallery, friendly, opposing, match, map, index, featured)
            if featured then GalleryBattleEvidence(gallery, match, player, rival, won or index == 1, not won or index == 1) end
            db.battlegroundArchive[id] = match
            gallery.matches.played = gallery.matches.played + 1
            if won then gallery.matches.wins = gallery.matches.wins + 1
            else gallery.matches.losses = gallery.matches.losses + 1 end
            awards.honor = awards.honor + player.honorGained
            awards.honorableKills = awards.honorableKills + player.honorableKills
        end
    end
    gallery.honor, gallery.hk = awards.honor, awards.honorableKills
    return gallery
end
