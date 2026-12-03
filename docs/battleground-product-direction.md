# Names in Red — World PvP and Battlegrounds product direction

**Decision checkpoint: 3 December 2026.** The owner favors distinct world-skirmish and battleground-match histories and separate rival statistics. This is the agreed product direction, not a claim that the new behavior is implemented or a finalized implementation contract. Exact personal frag attribution, migration, settings and layout decisions remain open. Read the [Character POV specification](skirmish-product-spec.md) for existing world PvP rules.

## 1. Product intent

Names in Red remains a character's personal PvP journal: remember who fought me, who got me, and who I defeated. A meaningful, trustworthy record matters more than maximizing recorded events. World PvP and battlegrounds tell different stories and need not share one acquisition or outcome model.

- **World PvP:** preserve the existing Character POV skirmishes, connected participants, observed outcomes, personal participation-based rival score, finishing blows, rewards and historical evidence. Do not regress the established model.
- **Battlegrounds:** make the match the primary history entry. Retain native match results and participant statistics, and record individual character-to-character finishing blows/deaths wherever reliably attributable, without requiring a reconstructed local skirmish.
- **Opponents:** retain one identity for each character across both modes, but present distinct histories and metrics. Do not equate participating in an opposing team with fighting that player.
- Do not let numerous incomplete BG cards obscure world adventures or bias world skirmish totals. A filter alone would hide the presentation problem without resolving misleading scoring. Prefer a structural separation.

This direction supersedes the earlier target of automatically projecting every sufficiently observed BG combat window into the shared skirmish feed and combining its rival outcomes with world PvP. That earlier behavior still exists in the implementation and historical specification. Until a migration is approved and implemented, preserve all saved facts and history; do not silently delete, reclassify, or reinterpret existing records.

## 2. World skirmishes

The Skirmishes view should focus on open-world confrontations, with the established roster and outcome semantics. A group fight, intervention, support, retreat, revival and separate later engagement retain their existing Character POV treatment.

A real BG local clash can conceptually be a skirmish (for example two defenders fighting two attackers at a flag, or joining an existing group fight). Nevertheless, current evidence cannot establish representative rosters and endings across a whole match. Do not make BG skirmish reconstruction a prerequisite for the new match archive or personal frag ledger. Defer routine automatic BG skirmish cards in the primary feed. If later research proves reliable coverage, revisit an optional match-local clash view or a separate filter; neither is a current implementation commitment. Large-scale battles such as Alterac Valley especially need their own feasibility evaluation.

## 3. Battlegrounds journal

One record per played match, not one record per combat window, death, or entire session masquerading as a skirmish.

The desired match detail is an attractive, Warcraft-native counterpart to the game's end-of-match scoreboard, using the established portrait and faction visual language where appropriate. Preserve as available:

- Map/name, date/time, duration, final result and winning faction; distinguish completed, abandoned and incomplete capture.
- Both teams and individual player identities, class/race/sex and other readable profile fields. Reuse shared character portraits; missing fields remain unknown.
- Each player's native killing blows, deaths, honorable kills, damage, healing, honor gained and objective-specific columns (e.g. captures and returns in Warsong Gulch). Keep the native meaning and units of each column; never invent zero for a missing field.
- The local character's summary, verified individual kill/death facts and, where available, time of the encounter and actual source/owner of a pet's finishing blow.
- Match membership can change. A final scoreboard is a final snapshot, not proof that everyone who participated is still present. Preserve verified earlier participants separately from final rows, without assigning missing final statistics or duplicate identities.
- Keep match totals independent of attributed personal facts and the global cumulative Honor counter. Do not add a match reward again if it was already recorded as an award.

This is a product direction, not authorization to invent data, redesign the runtime immediately, or release a build. Final table layout, columns, sorting, long-term retention policy for raw diagnostic samples and navigation details remain to be designed. Permanent match summaries and verified personal facts should not depend on temporary diagnostic buffers.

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

## 5. Overview direction

The owner favors evolving the accepted illustrated faction Overview toward battleground progression and achievements, since the rank, progress, Honor and HK already give it that visual context. A future iteration may show match wins/losses/played and map-specific statistics, with world skirmish statistics kept distinct. Preserve the accepted Alliance/Horde artwork, rank emblem, energy bar and existing data correctness until a new layout is explicitly designed. No specific replacement metrics, total scope (observed vs official lifetime vs seasonal), additional navigation placement, or redesign schedule is approved here. Global earned Honor and lifetime HK are not automatically BG-only metrics. Detailed all-mode statistics remain a possible later view.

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

1. Keep PR #71 open for diagnostic/technical work; preserve the verified Honor repair. The prior broad BG-skirmish reconstruction handoff was not sent and should not be executed unchanged.
2. Remove the unsupported combat-log registration experiment including its cleanup; investigate supported blocked/forbidden diagnostics. Improve full-match capture retention, prioritizing identities, life transitions, recaps and boundaries over noisy meter events. Verify permitted reads and client behavior.
3. Evaluate named frag attribution offline using the existing capture before requesting more live matches. Report established pairs, ambiguous/unattributable events and coverage separately. No forced assignment to hit a target count.
4. Agree on exact player/pet score rules, default recording settings, legacy BG record handling, match identity/deduplication and migration before changing the product projections. Preserve world data and existing global Honor. Decide whether incomplete old BG cards are hidden, archived or migrated with provenance; no deletion by default.
5. Design and implement match archive, separate rival views and Overview changes in deliberately scoped stages. Add acceptance/regression tests for repeat matches, repeated actual deaths, changed rosters, missing identities, reload, recording-off behavior, aggregate rebuilds and world scoring isolation.

The current scope is documentation and research direction. No runtime change, merge of the active implementation PR, or release is implied by this checkpoint.
