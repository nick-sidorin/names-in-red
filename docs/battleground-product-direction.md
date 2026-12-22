# Names in Red — World PvP and Battlegrounds product direction

**Decision checkpoint: 9 December 2026.** World skirmishes and battleground battles have distinct histories. The completed-battle archive is merged in #73. Separate rival profiles, battle history and historical personal-score projection are merged in #74; remaining live validation is distinct from merge status. The next direction is independent battleground personal event capture, not full skirmish reconstruction. Read the [Character POV specification](skirmish-product-spec.md) for existing world PvP rules.

## 1. Product intent

Names in Red remains a character's personal PvP journal: remember who fought me, who got me, and who I defeated. A meaningful, trustworthy record matters more than maximizing recorded events. World PvP and battlegrounds tell different stories and need not share one acquisition or outcome model.

- **World PvP:** preserve the existing Character POV skirmishes, connected participants, observed outcomes, personal participation-based rival score, finishing blows, rewards and historical evidence. Do not regress the established model.
- **Battlegrounds:** make the match the primary history entry. Retain native match results and participant statistics, and record individual character-to-character finishing blows/deaths wherever reliably attributable, without requiring a reconstructed local skirmish.
- **Opponents:** retain one identity for each character across both modes, but present distinct histories and metrics. Do not equate participating in an opposing team with fighting that player.
- Do not let numerous incomplete BG cards obscure world adventures or bias world skirmish totals. A filter alone would hide the presentation problem without resolving misleading scoring. Prefer a structural separation.

This direction supersedes the earlier target of automatically projecting every sufficiently observed BG combat window into the shared skirmish feed and combining its rival outcomes with world PvP. PR #71 paused automatic battleground skirmish capture and preserved existing records. Keep historical skirmish cards and their scores accessible while the match archive develops separately.

## 2. World skirmishes

The Skirmishes view should focus on open-world confrontations, with the established roster and outcome semantics. A group fight, intervention, support, retreat, revival and separate later engagement retain their existing Character POV treatment.

A real BG local clash can conceptually be a skirmish (for example two defenders fighting two attackers at a flag, or joining an existing group fight). Nevertheless, current evidence cannot establish representative rosters and endings across a whole match. Do not make BG skirmish reconstruction a prerequisite for the new match archive or personal frag ledger. Defer routine automatic BG skirmish cards in the primary feed. If later research proves reliable coverage, revisit an optional match-local clash view or a separate filter; neither is a current implementation commitment. Large-scale battles such as Alterac Valley especially need their own feasibility evaluation.

## 3. Battlegrounds journal

One record represents a completed battleground match. The character's
journal records the final native scoreboard automatically regardless of the
research setting. Keep the map, date, duration, result, both teams, readable
player metadata and native counters. The first archive does not create records
for exits without a completion signal or infer earlier participation from an
absent final row.

The Battle history tab uses the full journal width for compact,
newest-first match cards. A card shows the battleground name, local date and
time, duration, and the result for the character's team. Share the Skirmishes
header geometry, border, divider, outcome art and scrolling behavior. Show the six personal
combat and reward totals as icon counters with tooltips. Use the single known
local row and keep unavailable values distinct from zero. The card wraps
additional icon-only objective counters into as many rows as the map requires.
The Warsong capture counter uses the enemy team's flag, with a neutral flag
for returns or an unknown team. The result has a dedicated left sector centered against the stat block.
Damage and healing round to whole thousands from 1,000 on cards and in the
scoreboard. Card tooltips show full metric names and add the exact damage or
healing only when the visible value is compact.

The card's results action opens a separate wide window. Both factions share a
scrolling scoreboard with small race and class icons before each name. Headers
sort both directions, starting at descending killing blows for a newly opened
match. Use the full table width, wrap long headers and expose their full labels
in anchored tooltips. The roster rows remain tooltip-free and sorting uses the exact saved values.
Race badges use stable tokens and the client race catalog's gendered names,
with GUID-linked appearance as a fallback. Use the journal's title drag, interior trim, open/close sounds and
native sort arrow. Escape and the close button preserve journal scroll. The saved table has its own sorting and scroll state.

Import confirmed completion evidence from existing diagnostics on upgrade.
Deduplicate rolling and full-match diagnostics by the map and completion time.
An earlier partial capture can retain the known local totals with an
incomplete-roster label. Durable entries remain accessible after diagnostic
eviction and reload. Demo battles are session-only. Opponent views and
historical personal-event projection are in #74. New event capture and a
complete observed-participant history remain separate work.

### Battlegrounds progression overview — 7 December 2026

Keep the outer journal tabs native and icon-only. Use full localized page
titles and matching hover labels: World skirmish history (ruRU: «История
стычек в открытом мире»), Battlegrounds («Поля боя»), and Battleground battle
history («История сражений на полях боя»). The overview precedes Battle history.
These are main journal views, not renames of the rival profile tabs.

The owner rejected the illustrated 2 × 2 gallery after the live preview:
four dense miniature cards made the text and artwork too small and visually
noisy. Show one selected battleground at full content-pane size, like PvP Rank.
Place four compact localized native-style tabs on the upper cloth/header
strip, to the left of the issue-report controls, reusing the rival profile
tab style. Display the full map name in the tooltip and artwork title.
Keep the fixed order Warsong Gulch, Arathi Basin, Darkspear Islands,
Alterac Valley, including maps with no recorded battles or unavailable queue
eligibility. Preserve the existing outer book chrome and navigation.
Do not add an interior page heading, shared backdrop, trim, scrollbars, or
a separate overview grid in this iteration. Render one complete 4:3 underlay
in the 800 × 600 content pane without cropping or stretching. Do not include
Eye of the Storm, Strand of the Ancients, Isle of Conquest, Twin Peaks or
Battle for Gilneas. Never reorder by play count, reputation or activity.
Validate catalogue IDs against the actual Forever client; Darkspear Islands
instance map 2997, BattlemasterList 1157, factions Horde 2798 and Alliance 2799
are published client-data leads. Blizzard's [Darkspear Islands announcement](https://worldofwarcraft.blizzard.com/en-us/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever)
confirms its 15v15 format and both reputation factions. Do not omit tabs because level or queue eligibility hides an entry from the current queue UI.

The central focus is current reputation with the map's corresponding faction
for the character's side. Use a prominent standing emblem with a themed
progress bar below it, following the illustrated PvP Rank asset approach.
Create four separate equal-dimension painted UI underlays, not a single
combined sheet and not an assembly of generic runtime decorative panels.
All four share one fixed geometry, taken from the owner-approved Warsong Gulch layout at 1448 × 1086 visible source pixels (800 × 600 content pane). Map-specific art changes the theme, not the layout. Keep the title niche, central medallion opening and outer envelope, outcome slots, standing-label clearance, progress rail and fill opening, footer boundary and dividers, and all dynamic anchors and sizes identical. Do not fit per-map anchors to newly generated art; fit the art to the master. Preserve comparable frame thickness, decorative mass and negative space. Use subdued, low-detail scenery in the text and marker zones; bright daylight may be suggested by the scene, with grading only if needed for legibility; preserve the accepted undimmed Alterac variant. Arathi retains its wheat, timber, stone and settlement motifs with sunny daylight, not gloomy storm clouds. No changes to the approved Warsong art or geometry.
Bake the frame and empty bar channel into each underlay; draw the actual
progress fill, current standing emblem, localized text and all numeric
values dynamically. Do not bake data, labels or the filled progress state
into the artwork. Use the existing PvP Rank textures and layered rendering
as the technical reference. The Warsong master candidate has a wide title
niche integrated into the upper border, a compact central emblem surround,
a clear standing-label area, a wooden leafy empty rail and one calm footer
for three metrics. Use the existing Warsong runtime anchors as the fixed master for every illustrated map; validate actual localized glyphs and fill endpoints in the client. Preserve the
original art rather than regenerating it during engineering integration.
The owner selected the 1536 × 1152 text-free, muted 4:3 Warsong illustration with the
Silverwing Sentinels banner on the left and Horde banner on the right, no
standing flourishes or added metric cups. Reuse the existing illustrated
PvP Rank progress-fill artwork recolored green, preserving its depth and
progressive reveal within the painted rail. Keep the title niche, move
outcome anchors inward, center standing between emblem and rail, and lift
footer values away from the border. Final client fit remains to be reviewed.
For Warsong, reuse the same forest underlay for Alliance and Horde. The
center is a high-resolution, faction-specific standing illustration fitted
inside the painted medallion aperture; do not enlarge or crop a native
low-resolution icon. Alliance uses Silverwing Sentinels (faction 890),
Horde uses Warsong Outriders (889). Author five distinct illustrations for
Neutral, Friendly, Honored, Revered and Exalted (reaction IDs 4–8), with
recognizable visual progression rather than color changes alone. The
owner approved both five-stage series: a silver tree developing from bare
branches to green foliage, purple canopy and a flowering lunar crown for
Silverwing; a white fanged face following the Warsong battle tabard on
black cloth, progressing through red and gold embellishments for Outriders.
Keep both sets inside the circular aperture, with no second painted border.
The approved source package contains ten separately named 512 × 512 RGBA
PNGs for reaction IDs 4–8. The actual aperture is approximately 224 source
pixels in diameter on the 1448 × 1086 underlay; verify its exact native fit.
Do not commission negative-standing art. Unknown standing must remain
unknown and must not be presented as earned Neutral reputation.
The shared map art and existing PvP Rank remain unchanged.


**Fixed geometry contract (10 December 2026).** The reference is `BattlegroundWarsong.tga` and its `Warsong` layout in `BattlegroundSummary.lua` (as packaged in PR #87 preview `95dce6514c61e24e3d3288551bbc7bd41cfd3503`). Slots are `(center x, top y, width, height)` in visible 1448 × 1086 pixels, except fill `(left x, top y, width, height)`: title `(724,62,644,50)`; emblem `(724,233,240,240)`; standing `(724,522,600,78)`; wins `(410,278,316,200)`; losses `(1038,278,316,200)`; rail `(723,630,754,80)`; fill `(346,647,754,46)`; honor `(272,863,372,112)`; battles `(718,863,372,112)`; HK `(1164,863,372,112)`. The visible circular aperture is smaller than the emblem texture slot; reproduce the approved rim and mask fit, including fallback alignment. These are shared, not per-map adjustable defaults. Validate artwork apertures independently of Lua coordinates. Compare overlay composites and same-scale in-game switching with representative values, both factions, all standings, localized labels, and progress endpoints. Do not approve on CI alone.

**Live four-map polish (12 December 2026).** The owner supplied client screenshots of all four illustrated pages. Preserve the existing underlays and shared layout: the Darkspear and Alterac standing images appear undersized relative to their painted openings. Measure the actual packaged alpha bounds, texture coordinates, mask and aperture before changing anything. Normalize source padding first when present; if needed, allow only a centered artwork-fit/mask parameter for those maps (not a different shared slot or changed frame). Apply consistently to both factions and all five standings, preserve aspect ratio and avoid a visible gap or artwork covering the rim. Preserve Warsong and Arathi fit. Progress fill colors are map themes, not faction or standing colors: preserve Warsong green, use warm wheat gold for Arathi, marine turquoise for Darkspear (initial trial), and light desaturated snow blue-gray for Alterac (sampled art reference approximately #A2B1CD). Reuse the existing fill geometry, shading, mask, highlight and progressive reveal; reset the color/texture on tab changes. In the owner's 13 December live visual review, all four pages were shown for both factions at Revered and roughly half progress. The tighter Darkspear and Alterac emblem fit, map-specific palette, shared placement and undimmed Alterac scenery were visually acceptable at the shown UI scale. Retain the marine turquoise Darkspear fill for now; no further art iteration is requested. This is visual acceptance, not verification of other standings, endpoint behavior, all locales or exact build provenance. Full map names must follow actual Forever client localization by stable map/list identity, with source-verified localized fallback names for unavailable/locked maps. Short tab labels are separately authored localized abbreviations of those canonical names; check all supported locales for meaning, fit and full-name hover. Do not invent a custom-map translation when evidence is unavailable; report unresolved locales and distinguish native evidence from fallback. These are presentation corrections, not changes to stored statistics, reputation, or map identity.

For visual testing, keep the existing session-only `/nirdebug overviewfaction alliance|horde|reset` switch shared with PvP Rank, and independent `/nirdebug reputation 1–5` (native reactions 4–8), with `0` or `reset` restoring live standing. Both controls work with the book closed, survive view changes and ordinary refreshes, and clear on reload. Use presentation-only snapshots; any mock standing/progress must be visibly distinguished as test data in the reputation tooltip. Never mutate character faction, native reputation, saved aggregates or rival scores. A faction-only preview may show unavailable reputation. The title uses a stable, moderately sized localized font baseline and fits long names without accumulating scale across refreshes.

The card also includes recorded Battles, Victories, Defeats, Honorable Kills
and earned Honor. The owner explicitly retained victories and defeats after
the initial reputation-focused discussion; they should be more prominent
than the reward counters. Victories and defeats flank the reputation emblem.
Remove the battle counter from the title area. The footer has three equal
slots: Honor left, Total battles (ruRU: «Всего сражений») center, Honorable
Kills right, consistent with PvP Rank's reward order. All four Forever maps
have faction reputation tracks. When native reputation is unavailable, do
not fabricate standing. Warsong geometry is the fixed master; the four-map artwork is visually accepted at the shown UI scale. Do not
add damage, healing or objective totals to this overview.

Reputation is live native faction standing and progress, including activity
before installation. It is not reconstructed from history. Update it from
supported native reads/events. The other five counters are derived from
the character's saved unique battles by stable map ID. Count only known
team victories and defeats in their respective counters; draws and unknown
outcomes may make their sum smaller than the battle count. Preserve partial HK/Honor coverage internally; do not add coverage tooltips to
these five displayed statistics. Only the reputation progress bar has a
content tooltip, showing its native reputation progress. The navigation tabs
retain their existing full-name tooltips. This is a presentation change,
not a change to the aggregation or history. Empty recorded history shows
zero. Do not substitute native lifetime totals or current currency balance.

Maintain the versioned per-character aggregate incrementally, replacing a
battle's prior contribution on correction or retry. Recalculate from archive
via the existing settings action; reset/import/schema changes must reconcile
the cache. No full-history scan on ordinary view refresh. A repeated scoreboard
is not another battle. The archive is the source of truth for the five counters.

The card itself is informational, not a clickable history filter. The
separate battle history remains independently accessible. PR #80's tabbed
prototype reuses the approved subdued Warsong artwork, green masked fill
and the tested uncompressed bottom-origin TGA convention. The owner accepted the Warsong master on 10 December and the corrected four-map artwork on 13 December. Preserve the accepted artwork, including the undimmed Alterac landscape. Shared dynamic anchors remain fixed; only the measured centered Darkspear and Alterac artwork fit is an approved size exception. Engineering and release verification remain separate from visual acceptance.

## 4. Rival profiles and personal BG score

The rival Information summary uses two blocks, **Skirmish statistics** and
**Battleground statistics**. Compact cards in the Skirmishes tab retain only
the world statistics footer, with no BG row or reserved space. The Battles
tab provides the separate battle history and personal score. Information presents both as equal
sections using the same two-column reagent slots, icon size, row height and
rhythm. Its three headings, including **Last skirmish**, use localized colons.
The battleground grid contains Finishing Blows, Deaths, and Battles. Use the
new burning-blade artwork for personal BG finishing blows throughout rival
summaries, distinct from the crossed swords representing skirmish victories.
Leave the unused fourth cell empty. Skirmish statistics preserve
the established world Character POV wins, losses and rewards with their
manual and legacy semantics. The rival's Skirmishes view and latest
skirmish use world records. Information hides the last-skirmish section when
there is no recorded world skirmish with the rival. The Skirmishes tab keeps
its own empty state. Older battleground cards remain in the journal data and
global history.

Battleground statistics report direct, confirmed player finishing blows
against the rival and direct deaths caused by that rival. The projection
uses surviving historical records with explicit player endpoints and
`party-kill` or `death-recap` provenance. It cannot turn a team result,
unattributed kill, pet owner, old side result, or aggregate positive count
into a named frag. One recap timestamp counts once for this pair.

Visible rival counters describe recorded events. With no recorded event, show
zero in Information, compact rival summaries and the personal score of an
individual battle. The model still distinguishes an unavailable value from
a zero established by evidence. Tooltips explain coverage. Native scoreboard
values, battle duration and team outcome retain their unavailable states.

The Information card's Battles slot counts the records in the opponent’s
Battles tab. A final scoreboard with exact GUIDs on opposite teams establishes
co-presence. A verified personal event may also establish opposing
participation when the rival is absent from the final roster. Match the
confirmed local GUID, historical enemy GUID and relation, instance map and
server time to one existing battle. An overlapping battle, an inconsistent
record or a conflicting team prevents attribution. The original scoreboard
remains intact. Show no invented totals for the former participant.

A compact Battles card separates the local team result, each character’s
scoreboard totals and the pair’s personal score. Under both portraits, center
matching two-column grids of killing blows, deaths, damage and healing; the
head-to-head score remains a separate footer. These match totals are not the
pair's personal score. Information and battle
cards use the same confirmed events. The affected counter’s tooltip reports
how many confirmed events still lack a battle assignment. The #74 preview currently uses only the world score in unit tooltips and
nameplates. Final presentation of separate mode scores outside the journal
remains an open product decision; do not silently combine them. No opponent
profile is created solely from scoreboard membership.

Use **Battles**, **Battle results** and corresponding localized labels in
the player-facing interface. Retain the game's API and internal identifiers.
The results button opens the shared scoreboard, highlights the opponent,
and preserves the profile’s scroll position when it closes.

## 5. PvP Rank

The illustrated PvP Rank tab retains the accepted Alliance and Horde artwork,
native rank emblem, energy bar, earned Honor and Honorable Kills. Its lower
panel currently shows native lifetime wins (840) and matches played (839),
including activity before installation, and a dash for losses because no
verified native lifetime loss counter was found. The two native totals do
not establish how draws, abandoned matches or every queue type are counted.

**Clarified requirement (22 December 2026):** preserve the native character
lifetime scope of the lower panel, including activity before installation.
Use native Statistics wins (840) and played (839). No separate native
lifetime defeats counter was established. Keep the existing Defeats label
and icon; its numeric value is defined for this panel as native played
minus native wins (all counted non-wins). This is a derived statistic,
not an independently confirmed count of lost completed matches. The
localized tooltip must explain the calculation and that draws or early
exits contribute if the client counts them as played without a win.
Unknown server accounting of these cases must not block display of the
remainder: 8 played and 4 wins displays 4 defeats; 0 and 0, or 4 and 4,
displays 0 defeats. Both inputs must be readable, finite nonnegative
integers and wins must not exceed played. Only missing or inconsistent
inputs produce an unavailable value; do not fabricate zero, clamp an
invalid result, or substitute archive statistics. Revisit the definition
separately if a verified direct native defeats counter becomes available.
Use native wins divided by native played for the win-rate tooltip when the
denominator is positive and the inputs are consistent. Retain native refresh
on page opening and criteria updates. Never silently mix lifetime and local
archive scopes. Keep the existing separate per-map archive summaries and
battle history, with no records fabricated for abandoned or unfinished
matches. Thus their totals need not equal the native rank overview. Global
earned Honor and lifetime HK remain separate, with the login Honor correction
described in the skirmish product specification. Session-only gallery data
must remain isolated from live character statistics.

## 6. Verified feasibility and remaining research

The 3 December live Warsong Gulch diagnostic preview (PR #71, `087a97b`) established the following, from a private capture analyzed as data. These are client observations, not promises that every map/client state behaves identically. No raw file, character names, GUIDs or raw event sequences are published here.

| Evidence | Observed result / limitation |
| --- | --- |
| Native final scoreboard | Full final 20-player table, readable identities and native combat/objective totals; one observed participant was absent at the end. |
| Local match totals | Alliance victory, 29m38s, 21 killing blows, 9 deaths, 84 HK, 59,489 damage, 3,898 healing, 317 Honor. |
| Local Death Recap | All nine local deaths had readable source identity and lethal hit. Can support a specific killer count independently of skirmish outcomes. |
| PARTY_KILL | Both actor and victim hidden in all 41 observed events. Direct event path used in world PvP does not give the same coverage on BG. |
| Enemy Death Recap via Damage Meter Deaths | 124 distinct readable recap IDs overall; 35 hostile recaps contain verified local character/pet contribution. Six local and five verified local-pet lethal hits found. The victim name/GUID in the relevant meter rows remained secret. These are not 11 established named kills and must not be added to the native 21 KB as extra kills. |
| Unit observations | 531 named hostile observations, readable death/combat flags; hostile GUID/class/health often restricted. A named corpse observed near an anonymous lethal hit is a candidate, not proof. |
| Existing BG cards | 40 observed combat windows (not 40 independent clashes), 12 new cards: 8 losses, 4 Unknown, 0 wins. Biased coverage, not representative of actual encounters; a match victory is not a local victory. |
| Research retention | 12,000 ordinary-sample budget reached before match end; critical snapshots continued. Only eight late archive sessions were read in detail. |
| Honor | 666 + 317 match Honor + 30 quest = 1013; stored total agreed with wallet in this run. Preserve this repair. |
| Protected-action warning | Appeared at entry and exit without impairing play. Failed CLEU registration and unconditional unregistration are plausible suspects, not a proven cause; no taint log from that run. |

A narrow personal-frag recovery path is more promising than attempting complete BG fight reconstruction. First replay the existing private capture to assess whether readable, independent evidence can establish exact victim identity and distinct life episodes, with verified local actor or pet owner, correct match and time scope, and unique corroboration. A timestamp/class match or final roster alone is insufficient. Reject competing candidates, ambiguous aliases, stale snapshots, feign death, token reuse and duplicated episodes. Do not inspect or bypass secret values, guess hidden identities, or attribute every participant in a death recap as its killer. Do not promise full coverage.

If a named association cannot be established, retain the native match total and the independently established anonymous fact without assigning it to a rival. Explain the coverage limitation honestly. A 2–3 personal score records the attributable exchanges, not an assertion that the player only had two kills and three deaths in that match.

## 7. Next work and open decisions

The product goal is a battle-scoped history of all reliably observed opposing
participants and personal finishing blows/deaths, independent of world
skirmishes. Players who leave before the final scoreboard remain part of the
personal story. Preserve the final native scoreboard unchanged; do not invent
totals for absent participants. A recorded zero means no registered event, not
proof of exhaustive capture. Confirmed but unassigned historical events remain
in the aggregate and have a coverage explanation.

The [tracker research](battleground-personal-combat-tracker.md) is an engineering
proposal. Start with reliable incoming deaths and battle/participant identity;
research outgoing named finishing blows rather than treating current limitations
as a permanent product ceiling. Preserve the physical pet actor and verified
owner separately. Whether and how verified pet finishing blows count in the
owner's personal rival score is not yet settled; do not silently exclude or
credit them as a final product rule. No new runtime capture belongs in #74.

- Verify the archive and read timing in live Forever on both factions,
  including a large roster and a match with several objective columns.
- Follow the [Battleground Personal Combat Tracker proposal](battleground-personal-combat-tracker.md).
  Verify battle identity, named endpoints and pet rules in live Forever
  before introducing new capture paths.
- Preserve established World PvP and global Honor behavior as future
  battleground features are added.
