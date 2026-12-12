# Battleground name audit

The page and tab tooltip use `C_PvP.GetBattlegroundInfo(index).name` first.
`ReadMapNames` matches the exact Map and BattlemasterList IDs and rejects random entries.
Queue eligibility does not control tab visibility. The four short tab labels are addon copy.

| Battleground | Map ID | BattlemasterList ID | Wowhead Area ID |
| --- | ---: | ---: | ---: |
| Warsong Gulch | 489 | 2 | 3277 |
| Arathi Basin | 529 | 3 | 3358 |
| Darkspear Islands | 2997 | 1157 | |
| Alterac Valley | 30 | 1 | 2597 |

The English `BattlemasterList.db2` (FileDataID 1360265, extracted from the Forever CASC snapshot) contains all four names under the listed battle list IDs.
The English and Korean `Map.db2` records (FileDataID 1349477) independently confirm all four Map IDs and their actual localized map names.
The installed research UI dump is Forever 1.60.1.71091. The matching
[DB2 layout](https://github.com/wowdev/WoWDBDefs/blob/master/definitions/BattlemasterList.dbd)
and the native UI call in `HonorFrameSpecificList_Update` identify the fields used for the lookup.
The table distinguishes English client data, Forever announcements, and localized Wowhead zone records.
The announcements cover the Forever battleground itself. Wowhead zone records corroborate legacy-map fallbacks, but do not establish the exact Forever queue string.
The non-English queue strings were unavailable for direct comparison.

| Locale | Warsong full / tab | Arathi full / tab | Darkspear full / tab | Alterac full / tab | Evidence | Header room¹ |
| --- | --- | --- | --- | --- | --- | ---: |
| enUS | Warsong Gulch / Warsong | Arathi Basin / Arathi | Darkspear Islands / Darkspear | Alterac Valley / Alterac | English client data; [WG](https://www.wowhead.com/zone=3277), [AB](https://www.wowhead.com/zone=3358), [AV](https://www.wowhead.com/zone=2597); [Forever Darkspear](https://worldofwarcraft.blizzard.com/en-us/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) | 195 |
| enGB | Warsong Gulch / Warsong | Arathi Basin / Arathi | Darkspear Islands / Darkspear | Alterac Valley / Alterac | English client data; [WG](https://www.wowhead.com/zone=3277), [AB](https://www.wowhead.com/zone=3358), [AV](https://www.wowhead.com/zone=2597); [Forever Darkspear](https://worldofwarcraft.blizzard.com/en-gb/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) | 195 |
| ruRU | Ущелье Песни Войны / Ущелье | Низина Арати / Арати | Острова Чёрного Копья / Чёрное Копьё | Альтеракская долина / Альтерак | [WG](https://www.wowhead.com/ru/zone=3277), [AB](https://www.wowhead.com/ru/zone=3358), [AV](https://www.wowhead.com/ru/zone=2597); Darkspear fallback unverified | 113 |
| deDE | Die Kriegshymnenschlucht / Kriegshymne | Arathibecken / Arathi | Darkspear-Inseln / Darkspear | Alteractal / Alterac | [WG](https://www.wowhead.com/de/zone=3277), [AB](https://www.wowhead.com/de/zone=3358), [AV](https://www.wowhead.com/de/zone=2597); [Forever Darkspear](https://worldofwarcraft.blizzard.com/de-de/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) | 147 |
| frFR | Goulet des Chanteguerres / Chanteguerres | Bassin Arathi / Arathi | Îles des Sombrelances / Sombrelances | Vallée d’Alterac / Alterac | [WG](https://www.wowhead.com/fr/zone=3277), [AB](https://www.wowhead.com/fr/zone=3358), [AV](https://www.wowhead.com/fr/zone=2597); [Forever Darkspear](https://worldofwarcraft.blizzard.com/fr-fr/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) | 91 |
| esES | Garganta Grito de Guerra / Grito de Guerra | Cuenca de Arathi / Arathi | Islas Lanza Negra / Lanza Negra | Valle de Alterac / Alterac | [WG](https://www.wowhead.com/es/zone=3277), [AB](https://www.wowhead.com/es/zone=3358), [AV](https://www.wowhead.com/es/zone=2597); [Forever Darkspear](https://worldofwarcraft.blizzard.com/es-es/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) | 34 |
| esMX | Garganta Grito de Guerra / Grito de Guerra | Cuenca de Arathi / Arathi | Islas Lanza Negra / Lanza Negra | Valle de Alterac / Alterac | [WG](https://www.wowhead.com/mx/zone=3277), [AB](https://www.wowhead.com/mx/zone=3358), [AV](https://www.wowhead.com/mx/zone=2597); [Forever Darkspear](https://worldofwarcraft.blizzard.com/es-mx/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) | 34 |
| itIT | Forra dei Cantaguerra / Cantaguerra | Bacino d’Arathi / Arathi | Darkspear Islands / Darkspear | Valle d’Alterac / Alterac | [WG](https://www.wowhead.com/it/zone=3277), [AB](https://www.wowhead.com/it/zone=3358), [AV](https://www.wowhead.com/it/zone=2597); [Forever Darkspear](https://worldofwarcraft.blizzard.com/it-it/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) | 92 |
| ptBR | Ravina Brado Guerreiro / Brado Guerreiro | Bacia Arathi / Arathi | Ilhas Lançanegra / Lançanegra | Vale Alterac / Alterac | [WG](https://www.wowhead.com/pt/zone=3277), [AB](https://www.wowhead.com/pt/zone=3358), [AV](https://www.wowhead.com/pt/zone=2597); [Forever Darkspear](https://worldofwarcraft.blizzard.com/pt-br/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) | 81 |
| koKR | 전쟁노래 협곡 / 전쟁노래 | 아라시 분지 / 아라시 | 검은창 군도 / 검은창 | 알터랙 계곡 / 알터랙 | Korean client map data; [WG](https://www.wowhead.com/ko/zone=3277), [AB](https://www.wowhead.com/ko/zone=3358), [AV](https://www.wowhead.com/ko/zone=2597); [Forever Darkspear](https://worldofwarcraft.blizzard.com/ko-kr/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) | 216 |
| zhCN | 战歌峡谷 / 战歌 | 阿拉希盆地 / 阿拉希 | 暗矛群岛 / 暗矛 | 奥特兰克山谷 / 奥特兰克 | [WG](https://www.wowhead.com/cn/zone=3277), [AB](https://www.wowhead.com/cn/zone=3358), [AV](https://www.wowhead.com/cn/zone=2597); Darkspear fallback unverified | 194 |
| zhTW | 戰歌峽谷 / 戰歌 | 阿拉希盆地 / 阿拉希 | 暗矛島嶼 / 暗矛 | 奧特蘭克山谷 / 奧特蘭克 | [WG](https://www.wowhead.com/tw/zone=3277), [AB](https://www.wowhead.com/tw/zone=3358), [AV](https://www.wowhead.com/tw/zone=2597); [Forever Darkspear](https://worldofwarcraft.blizzard.com/zh-tw/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) | 194 |

¹ Offline width estimate in UI units after native tab padding, gaps, chrome overhang and report controls.
Latin, Cyrillic and Korean use extracted client fonts. Both Chinese locales use a 15 px CJK proxy for the tabs and conservative width estimates for the report button and title.
All four titles fit the shared niche with a 20 px offline trial font. The existing title fitter still handles longer native results.
The rendered header and Chinese font metrics still need live-client spot checks.

The German and French zone names differ between Wowhead editions. In particular,
[German Classic Warsong](https://www.wowhead.com/classic/de/zone=3277) uses “Warsongschlucht”,
[French Classic Warsong](https://www.wowhead.com/classic/fr/zone=3277) uses “Goulet des Warsong”,
and [French Classic Arathi](https://www.wowhead.com/classic/fr/zone=3358) uses “Bassin d’Arathi”.
The table shows the current zone-database fallback choices. Runtime client names win over all of them.
The Italian Forever announcement uses the English “Darkspear Islands” in the Italian copy.
For ruRU and zhCN the pre-existing Darkspear fallbacks are retained. The localized announcement endpoints did not return the article, and a similarly named non-Forever zone is not evidence.
