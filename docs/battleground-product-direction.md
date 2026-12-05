# Names in Red — World PvP and Battlegrounds product direction

**Decision checkpoint: 4 December 2026.** World skirmishes and battleground matches have distinct histories. The first Battlegrounds archive preview implements completed matches and native scoreboard data. Opponent projections and personal frag attribution remain future work. Read the [Character POV specification](skirmish-product-spec.md) for existing world PvP rules.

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

The Battlegrounds tab uses the full journal width for compact,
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
eviction and reload. Demo matches are session-only. Individual frag
attribution, pre-finish roster history and opponent views remain separate work.

## 4. Rival profiles and personal BG score

The desired rival detail navigation is **Information / Skirmishes / Battlegrounds** (ruRU **Информация / Стычки / Поля боя**).

- Information: separate world and BG summaries and latest encounters in each mode.
- Skirmishes: existing world encounters and established score semantics.
- Battlegrounds: the matches in which we encountered this opposing character, with match-level context and the verified direct personal score against that character.
- Count shared matches once per distinct match, including repeated meetings with the same player in different matches. Co-presence is not a duel, kill, victory, or proof of engagement. Allied players are part of match rosters; do not create an adversarial score for allies. Standalone ally profiles remain a separate future idea.
- In the world, the existing rival wins/losses measure meaningful contribution to defeating or being defeated by a rival, independently of literal finishing blows. On BG the owner favors a narrower score: I finished this opponent / this opponent finished me. Do not copy the team's victory, aggregate honorable kills, mere damage contribution, or match presence into this score.
- Example: in two matches a rogue finished me five times, and I finished that rogue twice. The desired BG personal record is 2–5 and two shared matches, independent of world score, team results, and how many local fights could be reconstructed. This is an illustrative example, not a captured player record.
- Prefer concise natural labels (kills/ deaths from this opponent, or equivalent localized phrasing); explain incomplete coverage and exact semantics in tooltips instead of repeatedly labeling every metric “confirmed.” Missing attribution is not evidence that no kill occurred.
- Preserve physical pet actor and verified owner separately; owner-attributed pet frags are a proposed part of the hunter's personal BG score, but exact counter semantics (including relation to the native direct-player killing-blow count) require explicit agreement. Do not silently change existing world literal finishing-blow semantics.
- A readable identity and direct lethal relationship are required for named score credit. A known lethal hit with an unresolved victim is a valid match-level fact but not a named rival kill. Store each actual death once; repeated reads, overlapping snapshots and revival must not create duplicates. Confirmed facts must remain recoverable after reload.
- Tooltip/nameplate behavior and how the two scores are presented outside the journal remain open; do not silently combine unlike metrics.

## 5. PvP Rank

The illustrated PvP Rank tab retains the accepted Alliance and Horde artwork,
native rank emblem, energy bar, earned Honor and Honorable Kills. Its lower
panel shows lifetime character battleground statistics from Forever's native
catalog. Statistic 840 supplies wins and 839 supplies matches played, including
activity before installation. The page shows a dash for unavailable figures.
There is no verified lifetime loss counter, and the two totals do not establish
how draws, abandoned matches, or every queue type are counted. The wins
tooltip shows wins divided by matches played whenever both are available,
the denominator is positive and wins do not exceed matches played. Global
earned Honor and lifetime HK keep their existing scope.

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

- Verify the archive and read timing in live Forever on both factions,
  including a large roster and a match with several objective columns.
- Establish exact individual frag attribution offline before changing the
  rival projections. Agree on player and pet rules and the treatment of
  incomplete older cards before any migration beyond the match archive.
- Preserve established World PvP and global Honor behavior as future
  battleground features are added.
