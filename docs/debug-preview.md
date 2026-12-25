# PvP diagnostics and sample data

Versions 0.0.x were diagnostic previews. Version 0.1.0 shipped only the rival
journal. Starting with 0.1.1, the standard addon also collects diagnostic data
automatically. Starting with 0.1.3, the standard addon also includes commands
to load and remove fictional rivals and sample skirmishes.

Install the ZIP by extracting its `NamesInRed/` folder into
`_forever_/Interface/AddOns/`. Collection starts at addon load and works
during ordinary play.

- `/nirdebug` prints the retained record count and session number.
- `/nirdebug sample` adds a snapshot of the current target and mouseover,
  HK totals and, in an instanced PvP match, the local scoreboard row.
  Unit snapshots include the faction tag when readable.
- Log out normally or use `/reload` to flush SavedVariables. Open
  `_forever_/WTF/Account/<account>/<realm>/<character>/SavedVariables/NamesInRed.lua`
  and inspect `NamesInRedDebugDB`. The file contains the complete retained
  diagnostic data. The filename is shared with the regular ledger.
- Send the file to the project owner privately for analysis. The data can
  include character names, GUIDs and raw honor messages.

The last 1,000 diagnostic rows (individual events or snapshots) are retained independently per character. Each row has a
session and timestamp. The initial row records the client build, locale and
event registration results. The preview captures the honor channel, HK
changes, standalone PARTY_KILL, match completion, and the local death recap
immediately and after 0.3, 1 and 2 seconds. Local PvE deaths remain as controls. Party kills with a readable creature,
pet or vehicle victim GUID are filtered out. Prior rows remain available. Consecutive death
probes are scoped to their own sequence. Field status distinguishes
`readable`, `absent`, `secret`, restricted tables, and API failures.
Recap rows are bounded to 32 per sample and include the original event count.

The participant preview also keeps session/category update times, reset and
area-transition markers, ownership observations, and the read status of
post-combat spell details. A bounded row sample is saved alongside
resolution counts from all eligible sources. `meterEvidence` reports
category eligibility and `resolution` reports why rows could or could
not link to observed players. The journal uses full eligible links even
when a row falls beyond the saved sample. The preview samples incremental aura additions
on tracked units in open-world combat. See the
[participant test matrix](forever-validation.md#targeted-live-verification).

Record these scenarios when they happen:

1. Get hit by two enemies before dying. If a third enemy heals them, note that
   separately and sample the target while visible when practical.
2. Make an opposing player die with and without landing the finishing blow.
   Repeat on a battleground and note when two enemies die close together.
3. Try one PvE death as a control. Compare repeated recap reads to identify
   stale or delayed rows.

This preview also records personal killing blows in open-world PvP. It
requires readable PARTY_KILL GUIDs, a local player attacker, and a matching
attackable target or mouseover player of the opposing faction. The first
counter is stored under `NamesInRedDB.rivals[guid].killsAgainstThem` in the
same SavedVariables file. Assists, pet kills, and battleground kills remain diagnostic. Earlier debug rows are retained for analysis and are not
replayed into the ledger.

## Rival Book preview

The minimap crossed-swords icon toggles the Rival Book and can be dragged
around the minimap. Use `/nir` in chat or on its own line in a macro to
open the book. The first opening after login or reload reveals the most
recent eligible rival. Later openings preserve the session's current view.
Select a name to see totals and the last skirmish in Information.
Skirmishes shows all saved cards in newest-first order. Existing totals load
without needing saved encounter details. The standard GameTooltip gets a
history section for recognized rivals with nonzero counts.

The preview records single-attacker world deaths when the first recap row is
a fresh lethal hit from an identifiable hostile player and all other recap rows
identify the same player. A saved lethal-hit timestamp prevents double counts
from duplicate PLAYER_DEAD signals or the same recap after reload. Earlier
debug captures are preserved as evidence and left out of the live totals.

Encounter metadata uses the local character's map position and map ID at
capture time. Show on Map opens the world map with the native user waypoint.
Older records can also open the map when their saved zone name matches
exactly one localized Azeroth zone map. Coordinates remain in saved data
for waypoint placement.
The previous twenty-record cap cannot recover data already discarded.
The rival's level is included only when a readable target or mouseover GUID
matches. Party encounters and battlegrounds remain diagnostic.

## Book layout and manual entries

Drag the window by its title. The empty book keeps the roster pane and Add
button visible. Scrollbars appear when content overflows. The panes use
Blizzard profession list and recipe backgrounds. Selected and hovered names
use the same atlases as profession recipe rows.

Add opens a name field and two outcome choices. The native mail autocomplete
suggests names known to the client. Free-form names remain valid. Manual
entries are identified in the encounter details. Repeating a manual entry for the same name adds to
its totals. A matching selected target also supplies its readable level, race,
sex, class and faction when the form opens. Manual entries have no battle date,
zone or coordinates. A typed name without a matching target supplies no target
details.

## Sample roster for screenshots

Run `/nirdebug seed` to load 12 fictional rivals
and 12 battles across six zones over the past week. Both rosters match the
current character's faction, and the game supplies localized zone, race and
class names when available.

Use `/nirdebug faction alliance` or `/nirdebug faction horde` to rebuild the
demo roster, faction emblems and reward icons for either faction. Use
`/nirdebug faction auto` to rebuild the roster for your current character.
The selected faction is saved with the demo records and applies to those
records in the journal. Live capture continues to use the player's faction.

Open **Information** for Dargun Ironjaw on Alliance or Alden Dawnshield on
Horde. The profile shows a recurring opponent with wins, a loss, honorable
kills and honor. The latest encounter is a 2 × 2 rematch in Winterspring
that your side wins after you die. Use its information button for the full
card and finishing blows. **Skirmish History** also shows a 1 × 1 loss,
a 3 × 3 win and a 5 × 6 loss with honor credited.

Running the command again replaces the previous fixtures. Run
`/nirdebug clear-seed` to remove them. Real and manual records stay in
the journal and can appear alongside the demo data.

### CurseForge gallery

On an English client, run `/nirdebug seed gallery` to open the featured
opponent's Information tab. The gallery uses the character's faction by
default. Use `/nirdebug seed gallery alliance` or
`/nirdebug seed gallery horde` to switch the whole cast. Alliance features
**Dargun Ironjaw** and Horde features **Alden Dawnshield**. Both casts use
fictional participants and the same authored fight chronology, relative to
the first gallery command in the session.

- **Opponents → Information** shows the featured profile, derived open-world
  and battleground records and the latest Winterspring rematch. **Skirmishes**
  contains seven encounters, headed by the rematch and a prior solo loss.
  Open the third card, **Un'Goro Crater**, for the three-on-three fight, four
  confirmed finishing blows and 3 HK / 24 Honor. **Skirmish History**
  shows all 16 gallery world fights in the usual newest-first order.
- **Opponents → Battles** shows six matches in which the featured rival was
  on the other team. Its direct score is derived from the sample kill and
  recap evidence, independently of final scoreboard totals.
- **Battle History** opens on a winning **Warsong Gulch** entry. Use its
  information button for the full 20-player table, including flag captures
  and returns. There are 19 completed matches across the four maps, with
  both outcomes on each map. Arathi has base objectives. The Darkspear and
  Alterac fixtures supply scoreboard stats without unverified objective IDs.
- **Battlegrounds** uses that same archive for totals. The gallery standings
  are Revered (Warsong, 72%), Honored (Arathi, 58%), Friendly (Darkspear,
  36%) and Honored (Alterac, 29%).
- **PvP Rank** shows rank 10 at 68%, Honor and HK from the sample activity,
  and 19 matches with 13 wins and 6 losses. Use
  `/nirdebug overviewfaction alliance` and `/nirdebug overviewfaction horde`
  for both screenshots. The existing native title lookup supplies the
  faction-specific rank name. `/nirdebug overviewfaction reset` restores the
  gallery cast's faction while the gallery is active.

The gallery is kept in memory and appears only in the journal. Real
SavedVariables, character standing, Honor, and live capture are unchanged.
`/nirdebug seed gallery off` closes the gallery. `/reload` also clears it.
The standard `/nirdebug seed` and `/nirdebug bgdemo` commands remain
available for their existing uses. If previously set, the independent rank,
progress or reputation preview commands still override the gallery values.

## PvP Rank faction, rank and progress

Use `/nirdebug overviewfaction horde` on any character to preview the
Horde background, red fill and localized rank styling. Pass `alliance` to
preview Alliance or `reset` to restore your character's faction. The same
setting selects the faction whose reputation and emblems appear on all four
Battlegrounds cards. It survives normal updates and clears on `/reload`.

Open PvP Rank with `/nir`. Use `/nirdebug rank 0` for the unranked emblem
and title, or pass any integer from 1 through 14 for the corresponding
native emblem and localized title. Use `/nirdebug rankprogress 25` for a
quarter-filled bar, or pass any integer from 0 through 100. Hover over the
track to see the explicitly labeled test percentage.

Check ranks 0–14, including long titles in the active client language, and
progress at 0%, 1%, 10%, 25%, 50%, 75%, 99% and 100%. The blue Alliance fill
and red Horde fill should follow the inner edge of the gold trim. Use `/nirdebug rank reset` and
`/nirdebug rankprogress reset` to restore each real value independently.
Both previews survive normal UI updates and clear on `/reload`. They affect
only the displayed rank and progress.

## Battleground reputation preview

Use `/nirdebug reputation 1` for Neutral, `2` for Friendly, `3` for Honored,
`4` for Revered and `5` for Exalted. This applies to all four cards.
The bar shows 50% for levels 1–4 and 100% for level 5. Its tooltip labels
the percentage as test progress. Use `/nirdebug reputation 0` or
`/nirdebug reputation reset` to return to the selected faction's native
standing and progress. With an explicit faction preview, an unavailable
native track falls back to a test display. It uses Neutral when the
standing is unavailable and 50% when progress is unavailable. The tooltip
labels the test percentage. Reset the faction preview as well to see
the character's normal unavailable state.

Set either preview with the book open or closed. The selected faction
and the test reputation level reset independently, survive tab switches
and ordinary refreshes, and clear on `/reload`. The presentation
overrides use session memory and leave character data, saved faction
snapshots and battleground totals intact. The reputation command
affects only Battlegrounds. The PvP Rank-specific `rank` and
`rankprogress` commands keep their existing behavior.

The Checks workflow packages commit-stamped installable previews for
`feature/` pull requests and branch pushes after validation passes.

## Testing the player tooltip

Target another player, open Add an encounter, keep the prefilled name, and
confirm an outcome. The form includes the surname when available, and the entry
uses the selected player's GUID. Hover over the player to see the counts beside
crossed swords and a skull below a blank line in the standard unit tooltip.
An existing name-only entry can also appear when
the player's full name is readable and matches exactly one ledger record.
You can delete the test record afterward in the book.

The book portrait shows the latest recorded rival level from an automatic
encounter or a manual entry linked to a selected target.

Automatic encounters are stored by player GUID. If the client exposes only a
first name or no name, the encounter is saved and its rival stays out of the
book and tooltip until the full name is available. Targeting or hovering over
the same player can fill in the name without adding another encounter. This
also completes older half-name records. New manual entries require both names.

Visible player nameplates show the nonzero counters in a centered row directly
above the name. When the name is hidden, the row sits just above the visible
health bar. Plates whose identity is restricted do not show counters.

## Battlegrounds archive preview

Run `/nirdebug bgdemo` to open six sample cards. Scroll the journal
to see wins, a defeat, a draw and an unknown result. Warsong Gulch has flag
captures and returns for both teams and an unknown-team example. Arathi Basin has bases assaulted and defended, and one
of its scoreboards is incomplete. Alterac Valley has 80 players and ten
objective columns. Hover personal counters for native labels and exact
values and compare the opposing flag between the two populated Warsong cards.
Open a sample's results, check drag and opening sound, sort by a regular stat
and an objective, and scroll both axes. Header tooltips are anchored and rows
have no tooltips. Close with the window button and Escape. The journal keeps its
scroll position. Use `/nirdebug bgdemo off` or `/reload` to return to the
saved matches. Samples do not enter SavedVariables, rival profiles, Honor
or PvP Rank.

For a real capture, complete a battleground normally. The archive uses the
first permitted scoreboard read and retries after one and four seconds.
Remaining briefly on the results screen gives the archive time to read any
late native fields. Open **Battlegrounds** with `/nir` after leaving and
again after `/reload`. The research command below is optional and is useful
when diagnosing restrictions or missing statistics.

## Full battleground research capture

1. Install the research preview and keep **Capture Battleground Diagnostics**
   enabled. While outside a battleground, enter
   `/nirdebug bgresearch on`. The chat shows `armed`.
2. Enter and play one match. `/nirdebug bgresearch status` shows
   `recording` once the add-on is collecting. The mode needs no manual
   sampling during play.
3. When the scoreboard appears, stay in the instance for at least eight
   seconds. This allows both late probes and the staged archive reads to run.
   Leave the battleground normally. The status should read `saved`.
4. Use `/reload` or log out normally to write SavedVariables to disk.
   Send this one file privately:
   `_forever_/WTF/Account/<account>/<realm>/<character>/SavedVariables/NamesInRed.lua`.
   It contains `NamesInRedBattlegroundDebugDB` alongside the ordinary
   diagnostic buffer and journal.

`/nirdebug bgresearch off` stops and saves an in-progress capture, or
disarms a capture before entry. The mode preserves the latest archived
capture while recording a new one. A reload inside the same battleground
resumes the active capture and starts a new diagnostic session within it.
