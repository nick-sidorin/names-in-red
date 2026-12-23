# Changelog

## 2.1.2

- PvP Rank now checks your Honor Points balance on every login or UI reload. After pending rewards settle, a higher balance raises your recorded earned Honor. Spending Honor never lowers the total. A full statistics reset disables this recovery.
- PvP Rank now shows Defeats using the game's lifetime battleground totals. It subtracts victories from battles played, with a minimum of zero. Draws and early exits count only if the game records them as battles played without a victory. Battle History and individual battleground pages still use your saved battles.

## 2.1.1

- Fixed an issue where rival profiles and skirmish rewards could show the wrong Honor Points icon when the character's Honor currency was hidden in the currency list.

## 2.1.0

- **PvP Rank** is the journal's landing page. See your current rank, progress, earned Honor and lifetime Honorable Kills. Battlegrounds played and won use the game's lifetime statistics. Unavailable totals display a dash.
- **Battlegrounds** has four illustrated pages for Warsong Gulch, Arathi Basin, Darkspear Islands and Alterac Valley. See faction reputation, five standing emblems for each faction, map-themed progress bars and battle, victory, defeat, Honor and Honorable Kill totals from your saved history.
- **Battle History** archives completed battlegrounds. Browse personal results and open the saved, sortable scoreboard, including available rosters, combat statistics and map objectives. Team results and confirmed personal finishing blows are displayed separately. Unknown values stay unknown.
- Opponent profiles separate open-world skirmish statistics from battleground statistics. Review opposing battleground appearances and confirmed personal finishing blows and deaths. Historical events without a verified battle can still count in your opponent summary.
- Earned Honor now includes reliably identified non-combat grants, including quest rewards. Spending Honor does not reduce the earned total, and repeated evidence does not award it twice.
- World skirmishes better retain confirmed early and late allies and join supported pursuits across brief combat gaps. Historical recovery can restore sufficiently documented rosters, outcomes, rewards and battle segments without duplicating them after reload.
- Mixed PvE and PvP Damage Meter data now uses corroborated player activity. When a creature delivers the lethal blow, the timeline can retain the creature as the finisher and separately record verified hostile player pressure.
- Expanded battleground diagnostics and preview controls support testing without altering saved scores or reputation. Existing histories remain available. Client restrictions can still leave participants, finishing blows or outcomes unknown.
- Late harmful auras and repeated death notifications no longer create an extra world skirmish when combat ends.
- Repair saved duplicate skirmishes when the original death and combat window can be verified. Preserve the real fight, outcome and rewards without counting the death twice.
- Opponent Skirmishes cards are more compact. Overall skirmish statistics remain on the Information tab.


## 2.0.1

- Open the journal on your most recent rival after login or reload. The list stays alphabetical and scrolls to the selected rival. Reopening keeps your current view.
- Open Names in Red with `/nir` in chat or from an action-bar macro.
- Manual victories and defeats now count in the same personal score as recorded fights, without inventing killing blows or rewards.
- Adding a known rival manually reuses their profile when identity is unambiguous. Matching visible characters can supply available portrait and character details; existing duplicates are reconciled only when safe.
- Roster warnings now indicate concrete missing participant evidence or observation gaps, rather than appearing merely because a fight has multiple participants.
- Refine card alignment, level badges and action icons. Profile hints use natural wording and native text wrapping; unit tooltips show the score icons and numbers without duplicate lines.

## 2.0.0

**Character POV** for World of Warcraft: Forever 1.60.1.

- Full skirmish cards show the fight from your character's perspective. See **Victory**, **Defeat**, **Draw**, **In progress**, or **Unknown** when the ending could not be established.
- Your score against each rival now counts participation in confirmed defeats and deaths. Damage, relevant healing, protection, control and activity by a pet with an identified owner can count without a last hit. A fight can add more than one win or loss against the same rival after genuine revivals.
- See the same rival score in profiles, compact cards, nameplates and tooltips. Direct killing blows and deaths, Honorable Kills, and Honor Points keep their own counters.
- Related fighting can continue across a brief trap, retreat, or return after resurrection. A later rematch has its own card.
- Confirmed damage can create a skirmish when you join someone else's fight, even if nobody dies. If you help defeat an opponent and the finishing player is unknown, your contribution can still count as a win.
- Keep older fights, manual entries and rewards. The journal uses retained evidence to recover supported results and labels older side results separately.
- Skirmish cards and rival profiles show the HK and honor that can be linked to them, including reliably matched awards from assists. The journal header no longer shows unmatched rewards. Recovered fights can show a map waypoint when their original combat window saved a position.
- Copy one privacy-filtered diagnostic report from the smaller **Report an issue** window. **Select Report** highlights the entire report.

Forever can restrict player identities, pet ownership and combat details. Incomplete records show the evidence the client made available.

## 1.1.0

For **World of Warcraft: Forever 1.60.1**.

- Record connected skirmishes in the open world and on battlegrounds, including fights without a killing blow. Battleground recording is on by default and can be turned off while keeping existing history.
- Track the outcome of each local fight. Improve recognition of off-target finishing blows, connected allies, observed casualties and isolated lethal encounters. Fights with insufficient evidence remain **Unknown**.
- Keep rival and skirmish history indefinitely, including confirmed kills, deaths, revivals, rewards and linked Damage Meter samples for damage, healing and absorbs. The shared history view shows the latest 100 fights. Each rival's full history remains available.
- See personal finishing blows and deaths separately from skirmish wins and losses. Verified skull-level opponents display Blizzard's skull badge. Earned Honorable Kills and Honor Points remain visible even when an award cannot be linked to a rival or fight.
- Copy a privacy-filtered JSONL report from the journal, settings or a skirmish. The wider report window shows the SavedVariables path and offers extra pages for long reports.
- Save bounded combat diagnostics for each fight, including readable observations and Damage Meter aggregates. Reports retain available evidence after reload. Older detailed diagnostics can be compacted while the fight remains in the journal.

Participant reconstruction, automatic outcomes and battleground tracking are evolving. Forever can restrict access to combat data. Rosters, rewards and event histories can be incomplete.

## 1.0.0

The first complete Names in Red release for WoW: Forever, with the rival book, skirmish history, recorded fight details, and earned PvP rewards.

- Restore crossed swords for wins and the red skull for losses in rival scores on nameplates and in unit tooltips.
- Raise nameplate numbers by one screen pixel to align them with the score icons.

## 0.1.3

- Browse a searchable rival book, revisit each rival's skirmishes, and open the full record of a fight from either history view.
- See recorded participants, class and level badges, casualties, outcomes, finishing blows, and attributed PvP rewards. Faction emblems and Honor Points artwork follow the character's faction.
- Capture readable open-world fights, including multiple attackers and observed party participation. Incomplete records indicate when the roster or outcome is uncertain.
- Use the journal in the game client's language across all supported locales.
- Keep local PvP diagnostics and use `/nirdebug` to inspect the log or load and remove sample Alliance and Horde fights.

## 0.1.2

- Configure CurseForge source packaging for version tags, with the addon folder and its runtime assets at the ZIP root.

## 0.1.1

- Collect PvP diagnostics automatically in the standard addon. The last 1,000 diagnostic rows are saved locally per character for voluntary sharing when reporting an issue.

## 0.1.0

- First public release for World of Warcraft: Forever 1.60.1.
- Keep a per-character journal of confirmed personal killing blows and single-attacker deaths in open-world PvP.
- Browse individual rivals or the latest 100 skirmishes across all opponents.
- See encounter details and open the world map with a waypoint when the recorded location is available.
- Add a skirmish manually and see rival counters on nameplates and unit tooltips.
