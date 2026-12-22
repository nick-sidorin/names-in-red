# Names in Red — Project context and conversation handoff

**Snapshot: 9 December 2026.** Read this first when starting a fresh ChatGPT,
Codex or other coding session. This is a compact record of decisions, evidence
and status, not a raw chat transcript. Verify live repository and release state
before acting. The authoritative target behavior is
[the Character POV product specification](docs/skirmish-product-spec.md).
GitHub 2.0.1 is published. CurseForge availability and listing updates have
separate verification status.

### Post-release rank overview correction (22 December 2026)

The 2.1.1 main overview displays 5397 earned Honor while the live wallet
shows 5400, and a dash for BG losses alongside eight native played and four
native wins. The exact missing grant and actual archive counts are not
established by the screenshot. The current one-time Honor initialization
and explicit `layout.losses(nil)` explain the observed behavior. Plan
upward-only per-login Honor reconciliation with safe settlement and
preserved deliberate-reset behavior. The owner clarified the lower rank
panel requirement after #99 restored native lifetime wins (840) and played
(839) but still displayed a dash for defeats. The defeats slot must display
played minus wins for valid native counts, e.g. 8 played and 4 wins gives
4 non-wins. Explain this derived definition in its tooltip; draws or early
exits are included if the client counts them as played without a win.
Their unresolved server accounting is not a blocker for displaying the
remainder. Reserve unavailable for missing or inconsistent native inputs.
The separate per-map summaries and battle history remain archive-based;
keep abandoned and unfinished matches out of that archive. Revise open
PR #99 (be57712) before merge, retaining its Honor correction and preserving
the gallery seed PR #94 isolation. This is target behavior, not a shipped
fix. See the relevant product specifications.

## Current product checkpoint — 9 December 2026

Read [World PvP and Battlegrounds product direction](docs/battleground-product-direction.md) before continuing BG work. The owner favors separate world skirmishes, one record per BG match, a unified rival identity with separate world/BG statistics and Information / Skirmishes / Battles profile tabs. BG personal score focuses on reliably attributed direct finishing blows and deaths, not full skirmish reconstruction. PR #69 introduced the illustrated PvP Rank page with native lifetime battleground totals; #71 merged the Honor repair and paused automatic BG skirmish capture. Merged PR #73 adds the standalone completed-match archive with automatic native scoreboard capture and a diagnostic import. The Battle history tab uses full-width cards for the character’s match results, combat totals and objectives. Each card opens a separate scoreboard. The approved polish shares the Skirmishes header and journal window behavior, uses icon-only counters with anchored tooltips and gives Warsong flag captures the opposing team's banner. The final pass centers a larger result in its own sector, uses K for large
damage/healing displays and restores localized race badges from the Forever
race catalog. Session-only demo matches exercise both factions and both views. New frag attribution remains future work.

PRs #74 and #78 are squash-merged into main at da648d8 and 3a2197c,
respectively; #78 includes #79's world-card documentation and #82's late
ally intervention fix. Exact-head Checks passed before those merges.
GitHub 2.0.1 remains the published version; merge is not release.
The owner accepted the rival card layout and observed the corrected world
Defeat presentation. Historical replays and regression tests cover pursuit
continuity, NPC finishing blows, delayed combat flags and late intervention;
live outside-group event delivery and final release validation remain open.
The 3 December WSG evidence verifies final scoreboard, nine named local-death
recaps and Honor repair, but outgoing victim attribution remains incomplete.

Rival Information shows separate world skirmish and battleground statistics.
The owner has accepted the current skirmish-card appearance except for the
redundant battleground statistics footer. Keep only the world statistics row
in compact Skirmishes cards, shrink the card accordingly, and leave the
Information and Battles tabs intact. This is a presentation-only correction. The profile's counters show zero when no event was recorded.
Battle cards preserve unavailable native totals. The shared battle projection
requires exact GUIDs, opposing sides, instance map and unique server-time
scope. It can recover participation from a confirmed historical event when
the opponent is absent from the final scoreboard. The original native
results remain intact. Information includes confirmed events without a battle
assignment and discloses their count in its tooltip.
The approved profile layout still uses parallel profession-style grids.
The [Personal Combat Tracker proposal](docs/battleground-personal-combat-tracker.md)
covers the next, separate capture iteration. First validate local death recaps
and active-battle identity, then introduce named finishing blows only on
verified evidence. The target is independent, durable registration of personal events and participants across the battle, not a second skirmish system. The native final scoreboard stays distinct from complete observed participation. Pet-owner scoring and contextual tooltip/nameplate presentation remain product decisions to settle with the owner. World rewards and Character POV retain their scope.

### Open-world continuity and mixed lethal source — 7 December 2026

The owner reported a pursuit followed by a short combat-flag gap, renewed
combat against the same rival, and a terminal death finished by an NPC.
A private build 71309 capture (runtime preview `a6a7217`) contains consecutive
world records with 7.056s and 17.150s combat windows separated by 3.863s.
Both living endpoints briefly leave combat; the same hostile GUID targets
the local player at exit and re-entry, and both windows contain confirmed
hostile damage. The second window records 2,155 hostile-player incoming damage,
a local death, and a fresh readable recap: a creature's 104-damage lethal
hit at 94 remaining HP, 10 overkill, following nine hostile-player rows.
The saved outcomes are Draw and Unknown; the existing replay also leaves
them split. Expected product behavior is one Defeat, two segments, one
linked local casualty, one loss against the participating rival, and a named
NPC entry in Finishing blows, not a direct player killing blow. An earlier
independent encounter must remain intact. Fix live continuity, durable lethal
source evidence and historical recovery; preserve unrelated PvE exclusions,
rewards, identities, distinct lives and idempotence. PR #78 implements the fix and reports a successful full private replay;
the owner screenshot confirms the Defeat presentation, not the complete
migration or NPC timeline. Final live acceptance is still outstanding. Keep this world-PvP correction separately scoped from
#74's battleground work. Raw private capture stays private.

### Battlegrounds progression overview — 9 December 2026

The owner rejected the live illustrated 2 × 2 gallery as too small and noisy.
The current #80 direction is one full-size 4:3 map card in the 800 × 600
content pane, four localized tabs on the upper cloth strip left of the
issue-report controls, full names on hover, no separate gallery or interior
heading. Fixed catalogue: Warsong Gulch, Arathi Basin, Darkspear Islands,
Alterac Valley. Keep map-specific subdued artwork, standing and green
Warsong rank-style reveal, five archive counters (outcomes prominent;
Honor / Total battles / HK footer), and live native faction reputation.
No click-through to history. Preserve original muted 1536 × 1152 Warsong
art and proven bottom-origin 32-bit TGA pipeline; the attempted BLP2 path
corrupted live rendering. The tabbed prototype aadc76d has green Checks
and an offline composite, but is not yet live accepted. #80 synchronized
with completed main fixes at 1478bc7. Remaining art and client fit are
the only active product implementation milestone. See the progression
contract in battleground-product-direction.md.

The latest full-page Warsong underlay is the quiet 1448 × 1086 art with
edge-fit polish; #80 head cb2763f has the current client-oriented layout.
The owner requested high-resolution faction-specific medallions instead of
pixelated native badges, five levels from Neutral to Exalted only, and
removal of the five statistics' hover tooltips. Keep the reputation bar
and navigation tooltips. Both five-stage series are owner-approved: Silverwing tree growth and
Warsong Outriders' fanged tabard face with increasing red/gold cloth
ornamentation. Ten separate 512 × 512 RGBA PNGs were prepared and reviewed
offline inside the same painted aperture. Integration and native validation
remain pending. Shared forest underlay for both factions. No runtime merge
or release.


### Battlegrounds artwork geometry — 10 December 2026

The owner compared the Warsong and Arathi pages in Forever and accepted Warsong as the fixed visual geometry master; Arathi was rejected for displaced and differently sized components, heavier decoration and distracting scenery. PR #87 remains open at the audited preview revision 95dce6514c61e24e3d3288551bbc7bd41cfd3503; the owner screenshots show the earlier native-handshake Arathi state, so they do not validate the latest reputation emblems. The packaged underlays and runtime layout confirm geometry differences. All future underlays must match the Warsong title, medallion opening, outcome and standing clearances, rail/fill and footer geometry, with one shared dynamic layout. Preserve Warsong unchanged. Arathi retains its map-specific architecture and wheat/timber theme, with subdued sunny scenery. See the fixed geometry contract in battleground-product-direction.md. All eight five-stage reputation illustration families have been prepared; integration and real-client acceptance remain separate. Next redesign Arathi against the locked master, then Darkspear and Alterac; holiday banner art remains deferred pending reference confirmation. No runtime merge or release authorized by this audit.

### Four-map live preview acceptance — 13 December 2026

The owner supplied eight live screenshots showing all four illustrated pages for both factions at Revered and roughly half progress. The improved Darkspear and Alterac emblem fit, map-specific green/gold/turquoise/snow-blue fill palette, consistent placement and undimmed Alterac artwork are visually accepted at the shown UI scale. Keep turquoise for Darkspear; no further art iteration requested. Exact preview revision, other standings, fill endpoints and localization audit remain to be verified against engineering evidence. The open implementation PR must be reviewed at its exact head with green Checks and reconciled with this documentation before merge; no release authorization.

### Integrated release candidate — 13 December 2026

The full four-map preview is on `feature/alterac-underlay-preview` at `cc7aac74a2fac14752ee9bb7b09f7995bec7259d`, nine commits ahead of main and five ahead of #87 with no divergence from either. Push CI run 49021537183 passed Checks and produced the matching preview artifact. The owner visually accepted both faction sets and palette at Revered in the client; installed SHA remains unconfirmed. Keep the existing artwork. The stale #85 documentation branch diverged from main and includes earlier runtime history despite its docs-only title; preserve its independent preview-control requirements (now reconciled in battleground-product-direction.md), check for any remaining unique changes and retire only once accounted for. Consolidate #87 and its descendant preview branch in one reviewed integration PR rather than reapplying intermediate artwork. Main is sixteen commits ahead of v2.0.1 at the review checkpoint, including #86 world-skirmish continuity and mixed-meter recovery (automated tests passed; live verification still open). The owner requests one stable release containing all approved unreleased work after exact-head checks, integrated regression/preview verification, and the established owner-authorized publishing workflow. No merge or publication has yet occurred in this review. The integration has since completed: #88, #89 and #90 are squash-merged; #85 and #87 are closed as superseded. Main e09303725226f4e4ad36ff59b2260672795cce1c passed Checks 49029730076; all runtime blobs except the TOC version match the accepted preview. The 2.1.0 release has not been published. A private 11 December live capture exposes a terminal duplicate: one confirmed local defeat, a 0.501-second aura-only record starting at combat closure, and a repeated local death notification 0.474 seconds after the first with the identical lethal recap timestamp. No resurrection or new combat window intervenes. A later separate victory after resurrection must stay separate; the aggregate 1–1 score and earned rewards are already correct. Current main has identical relevant capture code. Fix the terminal binding/record creation and safely recover proven historical duplicates before publication. Remove the repeated aggregate score footer from compact rival Skirmishes history cards; Information keeps aggregates. No raw private evidence is published. Engineering reproduced and corrected the duplicate in #92 (e81f166a02c7ca4170697afda0210bc3972a1460; Checks 49127947319 passed). The owner confirms the corrected skirmish display in Forever and authorizes proceeding with 2.1.0 through the established publisher. The independent victory already lacked a literal finishing-blow actor in the original capture: an observed opponent death, local contribution and native rewards survive, but no matching PARTY_KILL was found in the retained diagnostics. This is not a regression of #92. Defer a separate post-release engineering investigation of native event delivery, readability, capture and rejection paths; do not infer a finisher merely from a 1v1 roster, target selection or HK. No change to attribution semantics or speculative recovery in 2.1.0. Outstanding live validation of other combat scenarios remains unconfirmed and must be reported accurately. Publication is not yet performed.

### World continuity and late intervention follow-up

#78 handles the confirmed 1.241-second gap with delayed hostile combat flag,
a harmful-aura opening and superseded meter; replay reports one Defeat,
two segments, independently verified participants, both deaths and original
attribution/rewards. #82 adds bounded one-hop identity lookup and qualified
late ally/finisher evidence without inferring an attacker from mere focus
or presence. Feralas world:93 remains a Victory with unknown helper and
finisher; another retained encounter gains a verified late ally. Raw saves
stay private. Live API coverage remains distinct from offline regression.

### New world-capture regressions — 9 December 2026

Private Forever build 71346 capture (revision cb2763f) shows three issues:
a standalone harmful-aura opening finalized after a 0.502-second observation,
then the same opponent fought once in a confirmed 2v1 victory; a 42.54-second
PvP window with two observed enemy deaths omitted because Current overlaps
the preceding PvE window; and a later recorded victory with a participating
group ally missing. The first omitted window has complete before/after
meter totals: unchanged NPC damage and outgoing deltas equal the named
PvP contributions exactly, plus two HK and six Honor. A second window has
a small NPC row that prevents whole-matrix player-only matching. Recover
only independently qualified participants, life transitions and rewards,
not guessed finishers or unseen opponents. Preserve negative regressions,
same-life boundaries and idempotence. Full repair/replay pending; private
save stays private. Keep engineering fix separate from the active artwork PR.

### Pull request completion rule

Finish each accepted work item with review, exact-head green Checks,
squash merge and verification that its changes reached main before moving
to the next independent item. A preview containing stacked branches is
not completion. Use dependent PRs only when necessary; track their bases
and resolve/close them promptly after acceptance. Keep unfinished work
separate, reconcile product documentation as PM, and distinguish merge
from release authorization. Report any real blocker explicitly rather
than silently carrying old PRs into subsequent work.

## Owner intent and workflow

- Repository: https://github.com/nick-sidorin/names-in-red
- Project: a Warcraft-native personal PvP rival journal, "Remember who got you.
  Plan your revenge." Immersive gameplay and the personal story matter more than
  an esport scoreboard. Public listing copy emphasizes personal rivalries and
  the revenge theme; the short summary naturally includes vendetta and revenge
  alongside PvP and rival statistics. Keep the permanent listing evergreen:
  feature bullets first, then topical details, no addon release numbers or
  changelog sections. Preserve the established readable Markdown styling of the
  public listing: emoji-led section headings and feature bullets, bold feature
  names, and the original tagline. Updating feature content for a release is
  not permission to strip this presentation style. The CEO and PM own both
  listing files; Codex reports release facts and hands over approved copy
  unchanged. Prioritize open-world rival memory, personal scores, skirmish
  history and rival recognition before PvP Rank and battleground features.
  The reference is No Quest Hints Forever's public Markdown and AGENTS.md
  listing contract. The owner plays a night elf hunter in Forever with a
  brother (druid in Gnomeregan); also consider pure healer and solo play.
- Talk to the owner in Russian; repository docs/code/PRs in English. Read root
  [AGENTS.md](AGENTS.md), pinned [standards](docs/standards/AGENTS.md),
  [field notes](docs/standards/FIELD_NOTES.md), [README](README.md),
  [product spec](docs/skirmish-product-spec.md), relevant
  [validation](docs/forever-validation.md), and [future ideas](docs/future-ideas.md).
- Use feature branches, pull requests, squash merges, protected main and required
  Checks. Run bash scripts/check.sh (Lua 5.1, Python 3). Do not bypass protection.
  Prefer scoped regressions and Blizzard-native assets/templates; no repeated
  broad test requests to the owner. Release only with authorization. Separate
  actual live-client observations, mock tests and inference.
- The owner (CEO) and ChatGPT (PM) jointly define product direction, requirements,
  UX, terminology and priorities. ChatGPT directly maintains this context, product
  specifications and future ideas. Codex is the engineer: implementation, tests,
  technical research and technical documentation. Report limitations and proposals
  to the CEO/PM rather than unilaterally changing product requirements. See the
  ownership rule merged in #75. Context limits do not change these responsibilities.

### Continuous documentation

The owner explicitly agreed on 24 November 2026 that decisions should be
captured as they arise, rather than accumulated until a chat becomes too long.
After a clear product decision, meaningful context change or sufficiently
articulated future idea, ChatGPT immediately updates the relevant product
document(s) in a small documentation-only PR, runs Checks and squash-merges
when green and conflict-free. Codex maintains engineering notes separately.
No repeated permission is needed for this documentation workflow. Clarify
ambiguous ideas through discussion first; record optional ideas as proposals,
not implementation commitments. Reconcile superseded decisions in the spec,
keep this handoff concise, and record technical evidence in the validation
notes when applicable. See the standing rule in [AGENTS.md](AGENTS.md).
Runtime changes and releases remain separately scoped.

### Continuous engineering learning

The owner requires the same living-documentation approach for technical
conventions, not only product decisions. [Best practices](docs/best-practices.md)
is a mandatory entry point for each fresh agent; it links actual native UI
references, reusable components, API safeguards and the pre-PR/pre-merge
checklist. If a correction is a durable convention (for example, use the
modern native red button, reuse a shared portrait, or match native sounds),
record it in the same implementation PR as the correction. Do not rely on
Codex conversation history. Audit any accessible prior Codex sessions and
repository history for missing reusable lessons; mark unverified details
rather than invent them. Generic continuous engineering learning is also a
potential Evercanon pattern, not a change to that separate repository.

## Released baseline: 2.0.1 (GitHub)

- [v2.0.1](https://github.com/nick-sidorin/names-in-red/releases/tag/v2.0.1) published 25 November 2026, 22:46:13 UTC. Includes accepted polish #58 and journal opening #61. Tag `8976c3d27b4adf9f5147a5a6a8d184d6fd84bdf7` differs from accepted preview `df86350` within the 34 runtime files only in TOC version. [Publisher run](https://github.com/nick-sidorin/names-in-red/actions/runs/45715961344) succeeded on the first attempt; ZIP SHA-256 `3eb0bdd1f77c047e3ba657908363b7c8210e87b109f3bfff7fec375a4d2d29c9` matches both independent CI builds. No Codex handoff or publisher changes were needed. CurseForge public availability and manual listing updates remain unverified.

## Previous release: 2.0.0

- [v2.0.0 — Character POV](https://github.com/nick-sidorin/names-in-red/releases/tag/v2.0.0) published 25 November 2026, 20:41:31 UTC. Tag `89ba7eb381ad0606fbfbe28045ff0cd56e80d624` has identical 34 runtime blobs, CHANGELOG and .pkgmeta to accepted #50 commit `a58fccad`. [ZIP](https://github.com/nick-sidorin/names-in-red/releases/download/v2.0.0/NamesInRed-2.0.0.zip) SHA-256 `b0af00385971984a4f4901c7b1b3b11abe41a03d91345a2033e97f8aa98a7334`; [publisher run](https://github.com/nick-sidorin/names-in-red/actions/runs/45697286233) succeeded. CurseForge availability and listing updates remain unverified.
- Permanent owner-only publisher #54; request #55 failed with 403 before tag creation against an older workflow-changing commit. Request #56 succeeded using the checked runtime-identical target with current workflows. No additional credentials or permissions. Do not retag published versions; for future requests select a checked main commit with current workflow files. Manual owner dispatch is configured but not independently exercised. See [validation](docs/forever-validation.md#owner-only-release-entrypoint).
- The post-2.0.0 polish branch reconciles standalone manual identities, uses
  evidence-based roster warnings and refines the native card and tooltip
  layout. The owner accepted the general appearance of preview `344f64b`.
  The three follow-up fixes in PR #58 cover native tooltip wrapping, a
  unified personal score with manual results, and manual-entry enrichment
  including an explicit self-target. The owner confirmed the fixes in
  Forever on preview `46740ff`; PR #58 squash-merged at `1d56d584` after
  both exact-head Checks passed. The owner also confirmed the journal-opening
  preview `df86350` works in Forever and authorized 2.0.1 publication without
  further Codex work. PR #61 squash-merged at `4dfc3bc`.

## Previous release: 1.1.0

- Target WoW: Forever 1.60.1 (Camelot), interface 16001, Lua 5.1. Research initially
  used build 70959; latest owner captures use build 71037. Verify APIs on matching
  build; Retail/Classic assumptions do not establish availability.
- GitHub stable [v1.1.0](https://github.com/nick-sidorin/names-in-red/releases/tag/v1.1.0)
  published 23 November 2026 at 22:57:03 UTC, on commit
  e8bcee6a98c5fb95ebb5d62d4a6c1a82039fa588. ZIP:
  https://github.com/nick-sidorin/names-in-red/releases/download/v1.1.0/NamesInRed-1.1.0.zip
  (399,300 bytes; 29 runtime files verified against that commit).
- PR #27 prepared version metadata. #25 added Report an Issue, #26 battlegrounds,
  #28 Gnomeregan fixes, #29 primary combat evidence, #30 retained bounded
  diagnostic samples, #31 permanent battle history/aggregates and report-button
  native styling. #32 refreshed release notes and added a one-time publish
  workflow. #33 repaired tag check (404 body misinterpreted as tag; use git
  ls-remote). #34 removed that temporary workflow after successful publication.
  Main at handoff before this docs update: 84b4c3a1e9a2171d3ff2687ed427b313cd38bbae;
  all checks passed and no open PRs then. Tagged commit remains unchanged.
- Codex hit its usage limit partway through release. ChatGPT finished GitHub
  publication and cleanup. The retrospective independently verified the
  public [CurseForge 1.1.0 file](https://www.curseforge.com/wow/addons/names-in-red/files/9782367)
  as Release for Forever 1.60.1 and compared both archives to the tag.
  The temporary 1.1.0 workflow was removed; the current permanent publisher is described below. Verify the automatic
  packaging status before any manual upload. Copy-ready listing texts
  live in [the full description](docs/curseforge-description.md) and
  [short summary](docs/curseforge-summary.txt). Their publication on the
  CurseForge project page was not verified.
- Earlier 1.1.0 live smoke test: Sanya Paint card changed to Defeat; skull level
  absent because no readable level was saved. Most Gnomeregan records remained
  Unknown. The final #31 button layout, detail report pages, and client frame
  time were not independently smoke-tested in the chat. Automated tests passed.

## Product evolution and next approved direction

PR #66 extends connected intervention and reconciles three related findings
from the 28–30 November 2.0.1 archive. A verified living exit can settle enemy
elimination despite a fast switch to PvE or a later off-episode revival.
Only a corroborated victim row may carry over from a successor's cumulative
meter read. A proven final-life damage contribution can qualify a nearby
posthumous opponent death while preserving the main Defeat. The
[private replay findings](docs/forever-validation.md#late-november-world-pvp-replay)
describe the evidence limits. The owner accepted all six live-client checks
on preview `44a2e77`, including reload. PR #66 was squash-merged at `1bcf39f`;
release is explicitly deferred. The owner approved the functional
[Character PvP overview](docs/skirmish-product-spec.md#character-pvp-overview)
iteration after PRs #67–68. The preview uses native rank inputs, lifetime HK
with a journal fallback, a persistent observed-Honor total and a shared
in-memory ledger index. Honor includes independently confirmed non-skirmish
grants. A versioned initialization takes the greater of unique recorded
rewards and the readable character Honor wallet. The native Statistics
catalog is captured separately for investigation.
The illustrated Overview shares layout and rank-progress masking for Alliance
and Horde, with faction artwork and blue or red fill. Session-only rank and
progress overrides are available for live review, with the functional view as
fallback. See [Forever API and layout validation](docs/forever-validation.md#character-pvp-overview).
The 2 December live archive confirms a quest Honor event with a non-nil
destroy reason and one recoverable Warsong Gulch window with restricted
enemy GUIDs. See [the private replay findings](docs/forever-validation.md#warsong-gulch-with-restricted-combat-identities).

The 23 November side-outcome model attempted to infer which local side won
the whole connected confrontation, with survivors/withdrawal/terminal samples.
It also copied that side result into every rival's personal score. This caused
discomfort and frequent Unknowns, particularly if a player died or observation
ended before allied continuation resolved.

On 24 November the owner and assistant agreed to replace that model with
**Character POV — Personal PvP Journal** for a subsequent version, not block
1.1.0. The addon should reflect the character's own experienced episode, not
establish objective truth for every player. Three separate questions:

1. Primary skirmish result uses the approved ordered hybrid: decisive
   observed elimination first (mutual elimination = Draw); terminal PvP death
   with lost observation before a reliable ending = Defeat; otherwise compare
   distinct confirmed death episodes at an observed non-elimination ending
   (fewer friendly deaths = Victory, more = Defeat, equal including 0:0 = Draw).
   Genuine insufficient ending evidence can exceptionally be Unknown.
   In progress is lifecycle, not outcome. Death while still observing an
   allied victory need not be Defeat; solo death to a surviving enemy is.
   Actual revival/return can continue the encounter. No universal site anchor,
   complete roster or terminal sample requirement; never invent deaths.
   Survival/retreat alone is not an outcome.

2. Personal rival score: meaningful contribution to defeating **that rival**,
   not the entire side's outcome and not only last hits. The owner explicitly
   requires damage + teammate's kill and pure healing/support of the ally who
   defeats the rival to count as personal victories. Include reliable control,
   shield/absorb, pet and other relevant support. Opposing involvement in our
   death should be evidence-based as well, not a blanket loss against the
   roster. Keep literal killing blows, deaths from a particular finisher, HKs
   and honor separate. A mage I help kill and a rogue who later kills me give
   mage credit and rogue loss even if the skirmish itself is Defeat.
   The owner approved one credit per rival per genuine death episode, with
   repeated deaths after revival counted separately, no non-lethal rival
   credits for this milestone, original legacy results retained and supported
   re-evaluation only. A confirmed death plus linked contribution qualifies
   even with unknown finisher. Exact legacy/manual UI remains a design choice.
3. Observed group context: preserve allied continuation, known casualties and
   any supported group result; it can differ from personal result and need not
   be knowable. The character at a graveyard does not magically know the final
   result because the owner heard it on Discord. Do not throw away readable
   client evidence just because it is indirect.

No global synchronization dependency. Optional friend/party addon messaging
is a later exploration only; there will rarely be another installed copy among
all combatants. The full chronological battle viewer is also later; preserve
available product data now. No new version number committed; earlier informal
suggestion was 1.1.x fixes / 1.2.0 larger features. Do not bundle unrelated
features into an approved release. See product spec for all acceptance rules.

## Permanent history versus temporary evidence

- Every rival, encounter, roster, date/location, recorded/derived outcome,
  confirmed timeline, rewards and accepted meter aggregates must remain
  indefinitely unless the owner explicitly deletes/resets them. The latest 100
  cross-rival view is an interface cap only. Individual rival history reaches
  all recorded encounters. Future contribution facts needed for the personal
  score/viewer must also be permanent, not pruned with diagnostic detail.
- Per-character SavedVariables: NamesInRedDB and NamesInRedDebugDB in
  _forever_/WTF/Account/<account>/<realm>/<character>/SavedVariables/NamesInRed.lua.
  User has sent full .lua files for investigation. WoW flushes SavedVariables
  normally on logout/reload. Local backups matter; no cloud sync promised.
- The rolling debug log has 1,000 rows; #30 keeps details for newest 24 fights
  (estimated 64 KiB per fight), compact context for old cards. #31 keeps accepted
  linked meter damage/healing/absorb samples permanently per segment independent
  of pruning; legacy samples promoted only on unique matching segment/read.
  140-encounter test opened a 2020 card after diagnostic pruning/reload.
- Test serialization: mixed 8,127 bytes, dense 47,237 bytes, compact 3,685 bytes;
  24 dense logs 1,118,784 bytes, 26 stress cards ~1,656 KiB Lua heap. These are
  fixture measurements, not frame-time proof or caps on permanent history.
- Report an Issue: from header/settings or compact/full card bug icon, copy
  one versioned JSONL report with stable aliases and one full-text selection.
  The 60 KiB export budget leaves room in the GitHub issue body. The report
  identifies omitted sections and can rebuild for a smaller EditBox capacity.
  Reports distinguish observations, aggregates, inferred results, restriction
  status and retention/truncation. Optional attachment of existing NamesInRed.lua
  as-is; no manual anonymization, no hunt for timestamps, no prerequisite
  /combatlog or external WoWCombatLog. Short public-file warning (names/GUIDs,
  public GitHub attachment); built-in report stays pseudonymized. Never auto-upload
  data. Private captures are not committed; keep anonymous regression fixtures.

## Technical map and limitations

- NamesInRed/Ledger.lua owns saved records and the in-memory journal index.
  On first use it projects each battle once. Warm lookups read per-rival
  totals for contribution, finishing blows and rewards. A save replaces one
  battle's numeric snapshot even when the recorder updates the same table.
  The index and projections used by the report are rebuilt from durable
  evidence after reload.
- NamesInRed/SkirmishOutcomes.lua continues to derive the legacy side result
  from its site, range and terminal samples. NamesInRed/PersonalSkirmishOutcomes.lua
  implements the Character POV projection from durable timeline and local ending
  evidence. WorldSkirmishes owns participation transitions. Ledger persists the
  versioned projection alongside the legacy result. The full journal uses
  the personal result, with active and awaiting shown as In progress. The durable timeline
  includes sample-observed revivals and witnessed per-pair action offsets
  within each segment for replay across separate lives.
- NamesInRed/WorldSkirmishes.lua, SkirmishEvidence.lua, Debug.lua, Kills.lua,
  Deaths.lua, Honor.lua, Encounter.lua: event correlation, roster and life
  observations, late windows, group/pet identity, accepted meter links and
  rewards. Debug.lua currently requires explicit feign=false to add dead life
  samples; assess class-aware corroboration without blindly treating nil as false.
- NamesInRed/RivalContributions.lua derives versioned per-rival credits from
  the shared PvP death episodes used by the personal outcome. The profile,
  compact cards read indexed per-fight credit. The profile, nameplates and
  unit tooltip use the indexed personal score, including explicit manual
  results with separate provenance. Scoped legacy results remain available.
  Accepted meter pairs
  and scoped recap contributors survive diagnostic pruning. See the
  [PR B evidence](docs/forever-validation.md#character-pov-pr-b) and
  [PR C journal validation](docs/forever-validation.md#character-pov-pr-c).
- CombatDiagnostics.lua and IssueReport.lua capture/export bounded evidence.
  Ledger.RecordMeterAggregates preserves linked pairs/spell/amount permanently.
  Report cards include the personal outcome's coverage, boundary and
  casualties, and aliased credit evidence linked to durable event indexes.
  Book.lua, EncounterCards.lua, Nameplates.lua and Portraits.lua share
  existing frames and counter art. Labels and tooltips cover all supported
  locales. Keep skull level (-1) distinct from death skull and missing level.
- Full structured COMBAT_LOG_EVENT_UNFILTERED restricted in Forever; do not
  bypass it. UNIT_COMBAT may give recipient/effect/amount (secret possible) but
  not actor/spell. UNIT_AURA / spellcast data may be secret, cast success does
  not prove target or hit. C_DamageMeter supplies readable, session-scoped
  aggregate links and sampled spell amounts; categories overlap, receipt time
  is not individual hit time. PARTY_KILL gives readable GUIDs when permitted;
  Death Recap can identify lethal hit and prior readable entries. Unit flags
  need identity and feign/revival handling. API absence/secret is not false.
- Honor scopes: attributable rival, skirmish without rival, global unassigned;
  no false award-to-killer attribution, no retroactive invented points.
- BG recording default ON, independent visibility toggles; OFF stops new BG
  data but keeps known rivals and historical icons. Match result is never
  local fight result. Manual entries remain separate and explicit.

## Actual regression evidence (all times MSK, 22–23 November 2026)

The detailed evidence is in docs/forever-validation.md and anonymized tests
(especially tests/gnomeregan-world.lua and tests/gnomeregan-outcomes.lua).
Owner shared SavedVariables and screenshots; private captures were not added
to source control. Original attachments in the previous ChatGPT chat included
NamesInRed(1).lua, NamesInRed(2).lua and a generated investigation markdown
report. Those original files are not guaranteed to be available in a fresh
session; use repository fixtures and ask for the original only if necessary.

- Duskwood 22 Nov: 2 vs 3 after recovered priest ally, two finishing blows,
  five honor, Unknown in retained replay. Owner expects recognizable local
  Victory if surviving allies overcame/dispersed foes; no invented third death.
- Gnomeregan world:4 at 20:08: 2 vs 2. Brother kills shaman at +32.494 s.
  Paladin contact dead=true at +28.043 s on nameplate removal; feign missing,
  no durable death event for him. Shaman dead contact +32.781 s. Both allies
  alive and out of combat in two later terminal samples (~39.631, 41.628 s).
  Old Unknown / site-anchor-missing. Strong candidate for POV Victory based
  on corroborated evidence; exact second death still needs assessment. No
  hard-coded fixture win and no automatic personal credit for every enemy.
- world:5 at 20:09: ally kills Mimza Rella and local hunter kills Huit within
  seconds, old card only 1v1. #28 staged off-target PARTY_KILL using original
  GUID/time and confirmed links; reject unrelated nearby kills.
- world:7 at 20:11: 2 vs 3. Ally kills rogue +3.483 s; local character killed
  +6.262 s (death recap); hostile Paladin aura to ally +13.524 s; other enemy
  observed death +16.970 s; ally observed dead +17.528 s; spirit release
  +17.528 s; meter read advances +18.651 s; area-changed no terminal samples.
  Old Unknown group result. New POV: personal Defeat absent return, independent
  of final group ending. Meter read offset not an attack timestamp.
- world:8 at 20:20: ally 735 damage vs local 383 on same enemy; old 1v1 because
  local 8.56 s and meter 11 s mismatch. #28 accepted anchored pair plus scoped
  activity, did not loosen all duration rules.
- 20:21 missing card: first read lost to next combat session. #28 saves first
  qualified links before handoff. Cannot restore missing historical data.
- Honor: historical 39 earned vs 25 attached, 14 unassigned. New scopes retain
  future earned totals. No automatic backfill of historical 14.
- world:12 at 22:22: hostile high-level player lands lethal PvP hit after NPC
  damage, overkill 140, local dead then ghost, area change. #28 repaired isolated
  defeat, verified live. Level not available historically; explicit -1 renders
  skull, positive number renders number, absent hides.
- world:14 at 22:37: local 33 hunter killed by enemy Paladin 47 at +16.166 s,
  two other linked opponents, no terminal samples, spirit release +17.483 s
  and area change. Old Unknown. New POV personal Defeat absent return; group
  unknown; only evidenced rivals get death participation credit.
- The last reports for world:4 and world:7 were from preview.10; earlier
  historical cards lack new combatCapture data. #30 replay still left them
  Unknown under the old semantics; this is a product-model change, not evidence
  that #30 failed to implement its stated diagnostic scope.

## Character POV implementation and next work

24 November follow-up: all five roadmap scoring decisions are accepted.
Three enemies damaging our character in the same lethal episode each earn a
rival loss; the final personal skirmish loss is still one. The owner clarified
that a fight waits for plausible continuation, including a real return after
resurrection or stealth, but must close on reliable ending/quiet evidence.
Ordinary zone borders alone must not split it. Unrelated later PvE and a
regrouped revenge fight are separate episodes. Exact timing is an implementation decision.
The owner rejected survival alone as Victory, considered pure casualty scoring,
then approved starting implementation of the hybrid model described above and
in spec section 6. The decisive-resolution / terminal-death / observed
casualty-balance priority order replaces earlier withdrawal and automatic
terminal-death assumptions. Keep rival credit, permanent history and rewards
independent. New edge cases may be refined during implementation; no further
product approval checkpoint is needed for PR A. Exact UI presentation and
technical evidence predicates remain implementation choices.

PR A implements the independent personal result and participation lifecycle.
See [the timing and replay notes](docs/forever-validation.md#character-pov-pr-a)
for the 12-second settlement window, evidence rules and historical results.
PR A (#43), PR B (#44), PR C (#45) and the control-gap fix (#48) are
merged. Issue #47 is closed and the owner confirmed restored history in
Forever on preview `218f1b1`. The pre-release integration baseline was `9b6876b`. The owner accepted
Character POV and authorized publication of 2.0.0. PR #50 is squash-merged
at `a58fccad02de7e50357e63546b1b3710cd1ea01f`; Issue #49 is closed. PR #46
is superseded and closed without a second merge. GitHub 2.0.0 publication is verified; CurseForge is still unverified. See the current released baseline above.

1. Release 2.0.0 included the single-copy issue report and the fix for
   Issue #49 in PR #50. A concordant outgoing pair can record a
   skirmish independently of a killing blow. The exact private replay
   recovers the assisted 2×1 Victory with one rival win and the same 1 HK /
   4 honor on the card and rival profile. The owner verified the restored
   card and compact report on `6961d33`. The owner confirmed the corrected rival statistics in Forever on `b7870aa`. Its old diagnostic window carries
   no map position. The release gate checks deterministic ZIP output. See
   [Forever validation](docs/forever-validation.md#outgoing-only-aid-in-forever-71091).
2. Preserve the earlier real-client acceptance of restored world:19–21,
   world:16 Defeat, rival scores and reload. The owner confirmed the two-fight
   recovery from #48 after that check. Unobserved rare group and hostile
   pet-owner scenarios stay as follow-ups under the accepted release policy.
   [PR C acceptance](https://github.com/nick-sidorin/names-in-red/pull/45#pullrequestreview-6060358381) ·
   [Control-gap validation](docs/forever-validation.md#control-gap-replay-world2324)
3. Release entrypoint: the owner requested a permanent owner-only launch via
   Actions or an isolated release-request PR. The accepted runtime from `a58fccad` is byte-identical in the published tag
   `89ba7eb`; no runtime changes were introduced by infrastructure or docs.
   GitHub publication succeeded; verify CurseForge separately. Known data loss, crashes, core behavior defects, failing checks and
   package problems still block publication. Verify GitHub and CurseForge
   artifacts independently once the owner accepts the final release.
4. Post-2.0.0 polish and journal-opening follow-up shipped in 2.0.1 on
   GitHub. Verify CurseForge separately. The next approved corrective scope is
   connected roster reconstruction for a fight joined in progress (world:40
   case): retain bounded locally observable pre-engagement context; admit a
   corroborated earlier ally even if first seen directly as a corpse, retain
   later linked reinforcements, and keep roster evidence separate from score
   and death attribution. See product spec sections 3–4 and validation notes.
   The connected-intervention preview passes the reconstructed 2×3 replay.
   The attached archive lacks the matching rolling window and retains its
   existing 1×3 card. Live acceptance is pending. Diagnostic storage budget
   optimization remains separate.
   The approved behavior is in [product spec section 10](docs/skirmish-product-spec.md#10-approved-post-200-polish).
   Larger ideas, including target menu and ally profiles, stay deferred in
   docs/future-ideas.md.

To resume in a new chat: provide the repository link and ask the assistant to
read this file and docs/skirmish-product-spec.md, verify main/PR/release state,
and continue with the current release/polish scope. No need to repeat
the entire conversation.
