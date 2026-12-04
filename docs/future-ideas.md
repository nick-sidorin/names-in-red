# Future ideas

This is a list of possible later enhancements, **not implemented features, approved
requirements, or a committed roadmap**. The agreed core skirmish behavior belongs
in the [PvP skirmish product specification](skirmish-product-spec.md), not here.

## Battleground direction (3 December 2026)

The match archive and separate BG rival history have progressed beyond a generic future idea. See the [product direction checkpoint](battleground-product-direction.md) for the owner's preferred structure, live feasibility evidence and open questions. The first standalone completed-match archive is implemented in preview. An opponent’s match history and direct-frag score are pending. The PvP Rank page already shows the native lifetime battleground totals for matches played and won. Match records are independent of these totals.

## PvP progression

Add optional long-term goals to the existing personal rival journal. The idea
is to reward continued PvP activity without replacing the record of individual
skirmishes or changing how their outcomes are determined.

### Achievements

Possible milestones:

- Earn the first **Honorable Kill**.
- Defeat a chosen number of **distinct rivals**.
- Reach a lifetime amount of **Honor Points earned**.

These are examples, not a finalized list of achievements or thresholds.

### Ranks

Consider a progression system with ranks and milestones based on some or all of
three distinct signals:

- **Honor earned:** points actually awarded to the character.
- **Honorable Kills:** kills credited by the game.
- **Skirmishes won:** local confrontations won by the character from their own POV, as
  defined in the [product specification](skirmish-product-spec.md), rather than
  personal finishing blows or the final result of a battleground match.

The progression metric, rank names/artwork, thresholds, repeat-rival rules, and
relative weight of each signal are **undecided**. Avoid automatically stacking
several progress rewards for the same event without an explicit design decision.
Unknown-outcome skirmishes must not be counted as wins.

If progression eventually supports both open-world and battleground records,
decide how the optional **Capture Battleground Diagnostics** switch
affects the progression source data. Do not invent unrecorded BG rewards or
retroactively change score semantics.

### Character PvP overview extensions

The initial overview direction is now in the [product specification](skirmish-product-spec.md#character-pvp-overview).
Optional later extensions include independent journal achievements, faction-specific
rank decoration, and an opt-in cosmetic overlay around the native player HUD
portrait. Preserve native controls, health/power, combat safety, Edit Mode and
other unit-frame addons; verify supported cosmetic anchors before implementation.
Separate battleground match statistics (wins and losses) are a future idea;
do not infer a match outcome from individual recorded skirmishes. Exact art,
independent rank mechanics and battleground data sources remain undecided.

## Duel history

Consider a **dedicated history of formal in-game duels** (the game's duel
challenge mechanic), including friendly duels with characters of the same
faction. Duels should not be confused with a spontaneous open-world **1 vs 1
PvP skirmish**.

Possible information to remember:

- Opponent's identity and available character details.
- Date and place of the duel.
- Win or loss, or an inconclusive result when a duel ends without reliable
  outcome evidence.
- A chronological history and per-opponent duel record, so a familiar sparring
  partner can be recognized on a later meeting.

How a duel begins/ends, how a forfeited or interrupted duel is classified,
whether duel results share the main rival profile or have a separate section,
and which in-game signals can reliably support this on WoW Forever are **open
design and feasibility questions**.

A duel must not automatically be counted as a normal faction skirmish,
Honorable Kill, Honor Points award, or ordinary open-world PvP victory. This
feature is an optional future idea, **not** part of the currently agreed
skirmish redesign.

## Native character PvP statistics

A live Forever 1.60.1 catalog capture established a possible source of
historical character statistics for future views, including data predating
installation of Names in Red. The native Statistics pane enumerates categories
with `GetStatisticsCategoryList()` and `GetCategoryNumAchievements(categoryID)`,
reads `GetStatistic(categoryID, statIndex)` (raw quantity, skip flag, statistic ID)
and obtains labels from `GetAchievementInfo(statID)`. It refreshes on
`CRITERIA_UPDATE`.

Candidate stable statistic IDs from the live catalog:

| Metric | Statistic IDs |
| --- | --- |
| Overall / world / battleground HK | 588 / 381 / 382 |
| Deaths to players / opposite faction | 1501 / 318 |
| Battleground matches played / won | 839 / 840 |
| Alterac Valley played / won | 53 / 49 |
| Arathi Basin played / won | 55 / 51 |
| Warsong Gulch played / won | 52 / 105 |
| Darkspear Islands played / won | 64179 / 64176 |
| Duel wins / losses | 319 / 320 |
| Battleground killing blows | 1491 |

Map-specific HK, deaths and objective counters also exist. Total and world
killing blows (1487, 1488) are not established as PvP-only. Validate the returned
statistic ID rather than relying on localized names or fixed category positions.
The native catalog may return a nonnumeric `--` instead of a number; do not
silently interpret it as zero. Match and duel counters need live validation of
scope and updates before deriving losses or displaying all-time totals. No
verified lifetime earned Honor statistic was found in the capture.

Future match/duel statistics should remain independent of Character POV
skirmish outcomes and the optional battleground skirmish tracking setting.
This is a research-backed idea, not authorization to add UI or tracking.

## Target-frame rival indicator

An early concept, not yet part of the implemented UI: show a small, restrained
history badge or strip beside Blizzard's existing **target frame** when the
selected opposing player is an already recognized rival.

- Use the same trustworthy opponent identity and historical score as the
  tooltip/nameplate indicators.
- Preserve Blizzard's original target frame, functionality, and combat safety.
- Hide the badge for unrelated or unidentified targets.
- Keep the native Warcraft visual language; avoid unnecessary explanatory text.

The precise placement, whether it adds enough value beyond the existing
tooltip and nameplate display, and how it should be configured are **open**.
Do not treat it as required for the current skirmish redesign.

## Detailed combat timeline

Consider a chronological viewer for permanent battle history: observed casts,
damage/healing/absorbs where readable, death and revival, participation and
contribution, plus separate Damage Meter aggregates. Distinguish true event
times from snapshot receipt and never manufacture individual hits. No full
combat-log API or external file logging dependency.

## Optional cooperative observation

Explore a consenting friend's or party member's addon-to-addon observations
through permitted Forever addon messages. Research client restrictions and
explicit opt-in, provenance, duplicate/overlap handling and conflicts. This
may improve coverage after one character loses sight of a fight, but must
not be required to record or evaluate a solo character's story. No opponent
installation requirement; no current implementation commitment.

## Target portrait context menu

Consider a native target portrait right-click menu section labeled **Names in Red**, with an **Open statistics** action when the currently targeted character has a known profile. Open the journal directly with that character selected. Initially this can use the existing rival database; later it could support ally profiles too. Research Forever's native unit menu extension and combat safety before design/implementation. Do not expose the action for an unidentified or unknown profile. This is a deferred idea, not part of the post-2.0.0 polish.

## Ally history

Consider remembering allied players as well as opposing rivals, with separate lists and profiles. Possible ally-specific statistics: shared skirmishes, shared victories and shared defeats; distinct iconography. Do not copy enemy-rival honor/HK counters or personal adversarial score into ally profiles. Decide exact participation, win/loss semantics, identity, storage, navigation and artwork later. This is exploratory and deferred until the existing product is polished.

## Battleground match archive

A future Battlegrounds tab could keep one record per played match with the
battleground name, date, duration and result. Show both teams and capture
each participant's readable killing blows, Honorable Kills, deaths, damage,
healing and Honor earned. Use the native objective stat columns for
battleground-specific facts such as flag captures and objective defense.
Link any separately proven local skirmishes to their containing match.
Retain readability and coverage where the client restricts fields.

The match archive would remain separate from Character POV outcomes.
A flag defense by two allies against two attackers belongs to its own
2 × 2 skirmish when confirmed. Joining a fight can add already engaged
participants with a supported link. Separate clashes at different
objectives can occur within the same match. A battleground-specific
capture path can feed the common journal. Research for the tab does
not commit to a reconstruction strategy for large battles in Alterac
Valley. The tab itself is deferred.
