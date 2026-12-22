# Names in Red — PvP Skirmishes: Product Specification

**Status:** Owner-approved Character POV milestone contract, 24 November 2026. The owner approved moving to implementation after discussion of the hybrid observed-resolution/casualty model. Refine genuinely new edge cases during development; do not reopen settled rules merely to delay implementation. This is the target behavior for development after 1.1.0, not a description of its shipped behavior. It supersedes the previous side-outcome and rival-score semantics. The evidence and implementation details belong in [Forever validation](forever-validation.md).

**3 December 2026 — product direction update:** See the [World PvP and
Battlegrounds product direction](battleground-product-direction.md). Skirmish
capture covers World PvP. Existing battleground history remains available and
the Battle history tab stores completed battles separately. The preceding
Battlegrounds progression page shows one selected map at full size, switched
through four header tabs, with live faction reputation and archived battle,
victory, defeat, HK and Honor counters. See the [progression overview](battleground-product-direction.md#battlegrounds-progression-overview--7-december-2026).
The history's full-width
cards show the local character’s result, combat counters and map objectives.
The cards share the Skirmishes header and use anchored tooltips over each
counter with full names and exact values when the displayed number is
abbreviated. The card action opens a separate sortable scoreboard. See the [archive
contract](battleground-product-direction.md#3-battlegrounds-journal).
Rival Information displays separate Skirmish statistics and Battleground
statistics. A compact card in the rival's Skirmishes tab shows only the
world-skirmish statistics footer; do not repeat battleground statistics or
reserve blank space for that row. The Battles tab retains its own personal
battle score. The world block uses Character POV contribution
and its existing manual semantics. The battleground block uses only
confirmed direct player finishing blows from retained evidence. Its
Battles slot counts confirmed opposing participation from saved scoreboards
or scoped personal events. The counters display zero when no event was
recorded. The Information card uses the same two-column profession-style
slot grid for both sections and localized colons in all section headings.
Battleground statistics occupies three slots and uses distinct finishing-blow
art rather than the skirmish victory icon. A battle card compares the two
players' native totals in centered grids and separates the team's outcome from
the personal score. New personal event capture and durable participant history
are the next direction, separate from #74. Pet-owner scoring remains open.

## 1. Product goal: Character POV

Names in Red is a **personal combat journal of an individual character**, for connected PvP skirmishes in the open world. It is not a neutral referee, a global combat log, a scoreboard for all participants, or a reconstruction of the whole battlefield. It should feel like the character's own recollection of adventures in Azeroth.

A solo player must find the journal useful without any other player installing the addon. A character may enter an ongoing battle, die, be revived, leave, or lose observation. The record includes the locally available evidence, including reliable information about others from the client's APIs. It does not assume knowledge of off-screen events before arrival or after observation is lost. Voice chat and a friend's account of later events are not automatically known to the character's addon.

The journal answers three independent questions:

1. **How did my character fare?** The primary skirmish result is Victory, Defeat or Draw from the character's observed encounter, with an exceptional Unknown only when the ending cannot be established. In progress is a lifecycle state, not a result.
2. **What happened between me and this rival?** A separate personal score credits meaningful participation in defeating that opponent and records relevant losses to them, not simply who dealt the finishing blow.
3. **What happened around me?** Preserve the observed sides, participants, timeline and any reliably inferable group result as context. An allied victory that the dead character still reliably observes can determine the primary result; an unobserved later victory cannot.

A skirmish is more than a collection of killing blows. Healers, supporters, pets, multiple targets and battles with zero kills, HKs or honor belong in the journal. Preserve meaningful facts and reasonable local inferences; never invent a death, participant, action, reward or certainty. Missing one ideal API field is not sufficient reason to discard otherwise compelling evidence.

## 2. Scope: World PvP and battleground diagnostics

- Record connected PvP confrontations between opposing players in the open world.
- Keep existing battleground cards, rival scores and identities visible. Unit
  tooltips and nameplates continue to recognize familiar rivals, subject to
  their display settings.
- **Capture Battleground Diagnostics** controls battleground probes. New
  battleground activity goes to the separate match archive on native completion.
  Battleground-specific rival scores belong to future iterations.
- Arenas, PvE, friendly activity, nearby spectators and unrelated fights are
  outside the skirmish recorder's scope.

## 3. What is one skirmish?

A skirmish is a **continuous, connected hostile confrontation** between the two sides. It begins when meaningful PvP engagement occurs or the local character joins an already ongoing confrontation. Track the character's participation, the connected encounter's observable ending, and loss of observation separately.

### Starting, observing, and joining

- Engaging an enemy can begin before the first damage is dealt: an offensive ability, crowd control, or commanding a pet to attack may be the first action.
- An attempted attack that never connects or contributes to any real PvP confrontation should not create a completed fight by itself.
- Confirmed directed damage from the local character to an opposing player can establish a skirmish even when nobody dies and no incoming damage is available. A Damage Meter pair must identify both players and belong to the observed combat window.
- Targeting a hostile player, being in range, seeing a nameplate, or being in a group **does not by itself** establish participation.
- **Visible nameplates are not required.** Ranged attacks, spells, controlled pets, and observations of an ongoing fight can precede nameplate visibility.
- The local character may arrive **mid-fight**. Observed participants and events from the earlier phase of the same connected confrontation should be retained when available, rather than starting the story at the first personal killing blow.
- The character may witness a fight before joining it. Retain a bounded, locally available observation history and associate its relevant earlier phase only after meaningful local participation establishes a connected skirmish. Keep the earliest supported hostile event or observation distinct from local engagement and local combat windows; never backdate an encounter to a mere sighting. The journal is about locally experienced or joined PvP, not logging all distant fights the character never engages with.
- People who fought before any usable observation may be unknowable. Do not create invented players or backfill unobserved actions.

### Keeping a confrontation together

- Multiple targets, kills, heals, brief pauses, stealth, resurrections, and reinforcements can belong to **one** skirmish. For example, two enemies attack an ally, the local character intervenes (possibly after the ally dies), defeats those opponents, and a third enemy engages the local character before the connected encounter settles. Keep one five-participant record if the locally observed links support it; do not require simultaneous activity or infer motives for joining. A later unrelated or finalized engagement is still separate.
- A local character's death can end their own participation without ending the observed confrontation. Keep reliable allied continuation as context, and allow a genuine return to the same fight to reopen the provisional personal ending.
- Separate nearby fights must remain separate when they are not part of the same connected confrontation.
- A genuinely new engagement after the previous local confrontation has ended starts a new skirmish; don't merge independent fights merely because they happen near each other.
- Do not split one continuing fight just because the local player briefly leaves combat, changes target, or loses sight of a unit.
- **Battleground-specific:** the match can contain many independent clashes (for example, at different objectives). Record distinct local fights as distinct skirmishes. A death followed by a respawn and a later new fight is not automatically part of the first fight. Conversely, a continuing fight is not split merely because it takes place on a battleground.

## 4. Participants: the entire involved side, not only finishers

**Core rule:** Include every player demonstrably involved in the same confrontation, whether or not they dealt the finishing blow or shared a party with the local character.

Qualifying involvement can include:

- Attacking, attempting a relevant hostile ability, damaging, or controlling an opponent.
- Being attacked or otherwise directly affected by an opposing participant.
- Healing, shielding, buffing, dispelling, protecting, crowd-controlling, or otherwise materially supporting a participant **in this same fight**.
- Fighting via a pet or other controlled unit. This activity belongs to its verified player owner. Roster slots and rival histories are for players.
- Joining later, retreating, dying, reviving, or leaving early, after having participated.

The support case matters: **a priest who only heals a fighting ally is still a participant**, even with no recorded damage or killing blow.

A player does **not** become a participant solely by being in the party, appearing on a nameplate, being selected as a target, standing nearby, or fighting an unrelated NPC. Actions must connect them to this confrontation. Conversely, a character need not be in our party/raid to be an ally.

For a fight joined in progress, corroborated hostile focus on an independently identified friendly player can establish roster involvement even if that ally has stopped fighting or is already dead when directly observed. The previously validated living-ally, single-opponent case remains valid, but is not the only eligible pattern. Repeated, readable cross-faction targeting by engaged opponents, coherent combat-state transitions, identity and life observations in the same connected episode can together establish involvement. Target selection or combat flags alone remain insufficient; do not add unrelated spectators, old corpses or independently fighting players. Multiple opponents, changed targets, mixed NPC damage and an ally dying before the local character joins must not categorically veto roster admission. Preserve the stricter independent requirements for attributed damage, support, PvP death, finishing blows, rival score and native awards. An observed non-feign corpse does not establish who killed the player, the cause or exact time of death. Keep roster evidence distinct from those facts.

### The limits of observation

- Retain all identifiable actual participants supported by what the character could observe.
- Show names, faction, class, race, and level when known. A known participant can remain in the report even when some details are missing.
- Do not assume that an unseen player was absent from the fight.
- Display team sizes as **observed participants**, not guaranteed complete numbers. An incomplete roster is a coverage limitation, **not** a reason by itself to label the personal outcome Unknown. Distinguish a participant from a rival whom the local character actually helped defeat. After 2.0.0, show a roster warning only for a concrete observed gap or unresolved participant evidence, not merely because a battle is not a direct 1×1 kill. Absence of a warning is not a claim of omniscient coverage; keep internal outcome evidence separate from the UI indicator.
- If a player was fighting before we arrived and there is evidence linking them to this clash, include them even if they stopped before our first attack.

## 5. How the character's participation ends

Track the connected fight and the character's participation separately. The record may continue to collect observable allied activity after the local player dies, drops combat or releases spirit. This does not require waiting indefinitely to decide the character's own result.

- A death is an event, not necessarily the end of a continuing fight. If the character genuinely returns to the same linked confrontation, preserve the death and revival, then evaluate the final participation. A brief pause, stealth, resurrection or change of target is not necessarily a new skirmish.
- A terminal PvP death followed by loss of observation before a reliable encounter ending is Defeat. If observation continues to a reliable ending, apply section 6, even if the character remains dead. If the character genuinely returns, evaluate the continued encounter.
- Spirit release, leaving the area, respawning elsewhere or starting an unrelated fight can close local participation or observation. They are coverage/boundary signals, not outcomes by themselves. Preserve decisions supported before observation stopped.
- Retreat, stealth, survival and losing a nameplate are not outcomes by themselves. A supported non-elimination ending uses the casualty balance. No inference about intention or territorial control is required.
- A death unrelated to the PvP episode (for example an unrelated NPC death) does not automatically create a PvP loss or assign a rival credit. Mixed PvE/PvP deaths require evidence connecting the death to the confrontation; a confirmed hostile player finisher is sufficient even if NPC damage preceded it. A verified NPC finishing blow does not veto a PvP-linked death when fresh, readable evidence shows material hostile player damage in the same terminal life and confrontation. Preserve the actual physical finisher independently. Mere prior PvP contact, an unrelated later NPC fight, or an aggregate without reliable episode linkage is insufficient.

### Waiting for continuation and closing the encounter

Separate a real local PvP episode from the client's combat flag. A lull, stealth, death, spirit release or crossing an ordinary open-world zone boundary can occur during the same fight. Keep a bounded pending/settling state when continuation is plausible, with a provisional result that can be revised if genuine participation resumes.

- Meaningful renewed hostile/support activity linked to the same continuing confrontation, or a revival followed by actual return, can continue the record. Merely sharing opponents, party, location or map is insufficient. Resurrection alone is not proof of re-engagement.
- A sufficiently long quiet interval since the last qualifying activity, combined with the character's state and other available boundary evidence, can finalize the encounter. Use a bounded timeout so an unobservable fight cannot wait forever. Exact intervals are technical choices to justify against existing fixtures and real play, not a new owner-specified number of seconds. Late diagnostic receipt alone does not reset the hostile activity clock.
- The character beginning an unrelated PvE fight in a different place/time, resuming ordinary travel or engaging an independent fight is positive evidence that the previous PvP participation ended. An NPC attack during the same mixed PvE/PvP episode is not by itself a boundary.
- A change in localized zone name or map within the open world is not a sufficient hard boundary: opponents can chase one another across a border. Distinguish true instance/match changes, loading/disconnect and incompatible context from ordinary zone transitions. Preserve any already supported personal result if observation genuinely ends.
- Once an encounter is genuinely finalized, later revenge against the same opponents is a new skirmish, even near the same location. For example, the party is killed, regroups, searches for the opponents and fights them again roughly five minutes later: two encounters, not one continuing record. The example is not a literal five-minute timeout.
- A recorded enemy elimination and verified living combat exit can establish the ending before the journal's settling timer expires. For example, two allies defeat an opponent and leave combat. The opponent revives out of combat, then briefly exchanges damage with only the local character and both disengage. Record the first fight as a Victory with the defeated opponent's casualty and the second as a separate Draw, if the evidence establishes both endings. The later revival does not rewrite the first fight. If activity instead links the revived opponent to the continuing confrontation, keep the revival and subsequent activity in the same record.
- Keep late evidence reconciliation distinct from reopening participation. A late readable kill or meter sample can update its exact earlier episode without merging a new fight. Reject stale callbacks and ambiguous links.
- A short combat gap caused by control or movement can connect two local windows when the exit, entry and renewed PvP activity independently link the same live confrontation. For example, an opponent keeps targeting the local player through a trap and brief retreat. The resumed fight ends in the local player's death. Record one Defeat with both segments and one rival loss. A previous settled Victory against that opponent remains a separate meeting. Both combat flags may briefly become false during a pursuit. A short gap with living endpoints, readable hostile focus on the local character at exit and re-entry, and independently confirmed renewed hostile activity can establish continuity despite that flag transition. Do not equate mere target selection or a short elapsed time with proof of pursuit; preserve independent encounters and settled endings. The opponent's combat flag can still be false at the first resumed-window sample; reserve a bounded candidate when the same living hostile pair has verified continuity evidence, and confirm only with renewed qualified PvP activity. A confirmed harmful-aura opening and an interrupted Damage Meter settlement are not by themselves reasons to discard independent action evidence. A continuing fight may involve an allied casualty or a newly participating enemy. Preserve the union of independently qualified participants and events, not a forced 1×1 roster; do not invent lethal attribution for a corpse. Historical repair must handle these same proven cases safely and idempotently.

A practical lifecycle is Active → Awaiting continuation → Finalized, with an evidence-linked return from Awaiting continuation to Active. These are conceptual states, not required enum names. Persist enough information to keep boundaries and outcomes coherent after reload; do not persist raw session-relative uptime as a durable clock.

## 6. Outcome: observed resolution, character POV, and casualty balance

The primary result tells how the observed confrontation ended from the local
character's perspective. It is independent of rival-specific credit, personal
finishing blows, reward totals and the final battleground scoreboard. The
owner approved the following ordered hybrid contract to proceed with
implementation. Evaluate at finalization; while the fight is active or
awaiting continuation, keep its lifecycle separate from its result.

1. **Corroborated decisive resolution:** if the observed confrontation
   establishes one side's elimination while the other has surviving
   participants, the surviving side wins, even when accumulated death episodes
   favor the eliminated side. If mutual elimination is actually established,
   the result is Draw. Use latest verified life states, including revivals, for
   elimination, not cumulative casualties. A known roster is not automatically
   a complete roster, and disappearing opponents are not confirmed dead.
   Require sufficient local evidence that the confrontation was resolved.
2. **Terminal personal death with no observed decisive ending:** if the local
   character's PvP-related death ends their participation and observation before
   a reliable ending is known, Defeat. This includes the solo character killed
   by a surviving foe, or a dead character losing contact with a continuing
   group fight. Do not award a Victory merely because the partial casualty
   tally was favorable. Spirit release is a potential observation boundary,
   not an automatic result; actual continuing linked observations matter.
   A return to the same fight invalidates a provisional terminal death.
3. **Observed non-elimination ending:** when the encounter is established as
   ended, compare confirmed PvP-linked death episodes on the two sides:
   fewer friendly deaths → Victory, more → Defeat, equal (including zero)
   → Draw. This includes a living character who defeated one opponent and
   disengaged from another, and a dead character who was able to observe
   the group engagement's actual conclusion. No need to infer fear, intent,
   territory ownership or which survivor chose to retreat.
4. **Insufficient ending evidence:** do not turn a truncated observation or
   an absent API field into a proven Draw. Retain exceptional Unknown for genuinely unresolved cases; preserve legacy
   Unknown separately. UI presentation belongs to PR C. Ordinary missing
   optional fields alone do not establish an indeterminate ending. Ordinary mutual disengagement
   with no recorded casualties and a supported ending is Draw, not Unknown.

Use the Active → Awaiting continuation → Finalized lifecycle.
In progress is a lifecycle state, not an outcome. A death or spirit release
does not immediately finalize if linked observation or real return remains
plausible. Use bounded waiting; a finalized encounter and later revenge
remain distinct. Evaluate based on available verified observations, not
a fictional omniscient replay. A partial roster or missing coordinates
alone must not veto a well-supported resolution.

For the casualty comparison, the unit is distinct confirmed
death episodes, not rival credits, consistent with the approved per-rival
unit. A death to three attackers is one casualty. Genuine revival followed
by another confirmed death counts again. Exclude unrelated NPC deaths,
bystanders, ambiguous/duplicate events and unlinked fights. Preserve
coverage, reason, observation boundary and original historical outcomes
separately from the derived result.

Acceptance examples (friendly deaths : enemy deaths):
- Solo kills two and is killed by a surviving third: 1:2 → Defeat, decisive
  elimination or terminal-death boundary takes precedence.
- Solo kills one of two enemies, escapes alive, fight ends: 0:1 → Victory.
- Solo escapes an attack alive and the confrontation ends with no casualties:
  0:0 → Draw.
- Local player dies; brother remains fighting; player loses observation with
  two enemies already dead: 1:2 → Defeat absent a known decisive resolution.
- Local player stays dead, observes brother defeat the last of three enemies
  and survive: 1:3 → Victory, even though the character died.
- Allies and enemies disperse, with the end observed and losses 1:2 → Victory;
  losses 2:2 → Draw. A living survivor who lost two allies while one enemy
  died and the fight ended → Defeat.
- Local death followed by revival and genuine re-engagement: In progress
  until the encounter actually ends; earlier casualties and rival credits remain.

### Evidence and implementation boundaries

Use verified facts and corroborated observations rather than demanding perfect
coverage. For elimination use latest life state, not a cumulative death count;
for casualty scoring use distinct death episodes, not the number of rival
credits. In a known solo confrontation, confirmed local death to a surviving
opponent is decisive even without later terminal samples. Mutual elimination
requires actual evidence of both sides' terminal deaths, not merely a tied
casualty count or absent nameplates. A confirmed dead character who observed
a supported non-elimination ending also uses the casualty comparison. A quiet
interval combined with compatible observations can establish an ordinary
ending: no universal requirement for coordinates, complete roster, or perfect
terminal snapshots. No inference of victory solely from survival.

Feign Death, later revival and identity reuse matter. Do not treat unavailable
Feign Death as false or disappearance as death. A known non-Hunter class is
relevant corroboration, not universal proof. An unavailable flag must not veto
an otherwise well-supported death. Preserve reasons, coverage, death episode
counts, life states, observation boundary and evaluator version separately
from the result. Do not invent evidence to make historical fixtures pass.
Keep old side results as legacy context; additional observed group context
may be retained when supported, but is not a prerequisite or a competing
primary badge. Rare new ambiguities can be discussed during implementation.
No new requirement for global synchronization or exhaustive observation.

## 7. What the journal shows and counts

### Skirmish views

- Use a transparent broken shield for the defeat marker in skirmish cards
  and the manual-entry choice. Use the shield on a painted square background
  for defeat statistics.
- Show the victory swords and defeat shield without a circular background
  on skirmish cards. Keep the circular markers for draws and unknown results.
- **Primary outcome:** Victory, Defeat or Draw from section 6; exceptional Unknown for genuinely unresolved endings. Show In progress separately for ongoing/settling encounters.
- **Observed sides and roster:** identify actual Alliance and Horde participants, including meaningful support; keep known class, race, name and level. Use Blizzard's skull only for an explicitly observed skull-level value; hide an unavailable level.
- **Casualties and timeline:** confirmed deaths, finishing blows and revivals, plus meaningful actions and available permanent aggregates. A pet finishing blow shows its verified player owner as the actor. When ownership is unresolved, show an unknown player and retain the actual source as technical evidence. Do not mark disappearance as death or fabricate a killer or individual hit from an aggregate.
- **Rewards:** distinguish game-awarded Honorable Kills and Honor Points from both personal and rival outcomes. Preserve earned rewards at the most specific confirmed scope. A unique confirmed opponent death with matched native award observations in the same window can attribute the award to that rival without identifying the finishing blow. Move an already-counted award once on stronger evidence, preserving the journal total. Show rival- and skirmish-scoped awards in their respective views. Keep journal-wide unmatched awards in internal accounting and diagnostics.
- **When/where, origin and coverage:** date, zone, map waypoint if available, observed rather than guaranteed full roster. A recovered fight can show a waypoint when its exact combat window retained a validated player map position. Both compact and full battleground cards retain the localized Battleground label beside the location.
- **Group context:** optional and explicitly labeled. It does not replace the character's primary outcome.

### Personal rival score: participation, not last-hit ownership

The rival profile, compact rival encounter card, nameplate and unit tooltip should describe **my character's history with that particular opponent**. Never copy a skirmish's personal or group outcome to every opponent on its roster.

A personal victory over a rival is credited when the rival is defeated in the connected confrontation and the local character demonstrably contributed to that defeat:

- A confirmed killing blow is sufficient. It is not necessary.
- Readable damage dealt to that rival during the relevant engagement qualifies, even when a teammate lands the final hit.
- Meaningful hostile control, dispels, interrupts, or other relevant hostile contribution can qualify with reliable linkage.
- **Indirect support counts equally:** healing, shielding, protecting, buffing or otherwise materially supporting an ally engaged against the rival in the same connected episode qualifies. A pure healer can earn a victory over a mage killed by that supported ally without dealing any damage. No minimum damage requirement or last-hit requirement.
- Credit verified pet/controlled-unit activity to its owner; do not invent ownership.
- A confirmed death with no known finisher can qualify if relevant local contribution and the death are reliably linked. No need to know the final hitter.
- A party membership, nearby appearance, unrelated heal or PvE action, generic totals, honor alone, or mere membership on the opposing roster is not proof of participation in that rival's defeat. Link support to the ally's relevant engagement and the opponent's death, not to every enemy in a large fight.

For a rival loss, apply the analogous attribution principle to the local character's confirmed PvP death: a direct hostile finisher qualifies, and every other rival with reliably linked material participation in that death qualifies (including damage or relevant support/control). If three enemies damaged the character in the same lethal episode, all three receive a rival-specific loss credit, regardless of who finished the character. This is one friendly death episode, not three; the single skirmish result follows section 6. Do not give a loss against every enemy merely because our character or side lost. Do not presume a healer on the other side was supporting the killer without evidence. An NPC-only death cannot create rival losses. A confirmed NPC final hit after verified material hostile player damage in the same terminal episode is not an NPC-only death. Evaluate its PvP connection and each rival's participation separately from literal lethal-source attribution.

**Keep the score, direct-player counters and Finishing blows distinct.** Rival wins and losses represent credited participation in defeats and deaths. The personal killing blow and death counters use literal direct-player kill events. Finishing blows can display a verified player owner for a pet's lethal hit. For a death within a recorded confrontation, display an independently verified NPC finisher by its readable localized name (or a neutral unknown-creature label if unavailable). Do not add the NPC to the player roster or rival database, fabricate a player kill, or assign native awards. A linked NPC-finished death may count as one PvP casualty and one loss credit per materially involved rival without becoming a direct-player finishing blow. The underlying death keeps the pet as its physical source, and the owner attribution can support rival credit without incrementing a direct-player counter. HKs and honor remain the game's awards.

Joining an ally's fight can qualify both characters on evidence tied to the same confirmed opponent. A party roster, a longer shared meter session, or combat against another target does not establish that link. A later generic combat flag from an ally does not reopen a witnessed elimination on its own. A linked renewed PvP action or an observed returning opponent can invalidate the earlier ending.

Examples:
- I damage a mage, my brother finishes the mage: victory against the mage; zero personal finishing blows.
- I heal my brother while he fights and defeats the mage: victory against the mage even with zero damage.
- I kill the mage, then a rogue kills me: overall personal Defeat; victory against the mage and loss against the rogue (and any independently proven contribution to my death). The mage does not automatically get a loss credit simply because they were there.
- I fight a mage, both of us leave alive: preserve the meeting and its context; do not invent a kill-based rival victory. Non-lethal opponent-specific wins/losses are excluded from this milestone's death-linked rival score. An observed non-elimination ending uses the casualty balance for the primary skirmish outcome.

**Approved counting unit:** one credit per rival, per genuine death episode, per direction. Repeated signals, overlapping categories, late reads and replay of the same death do not add another credit. A confirmed revival followed by another relevant death is another episode: helping defeat the same mage twice earns two rival victories. The character's own two deaths may likewise earn two losses against a qualifying rival even if they belong to one skirmish. The skirmish itself has one final personal outcome, independent of those counts. A confirmed death plus reliably linked participation is enough even if the finisher is unknown.

A death shortly after the local character dies can still earn credit when the
opponent's death and the local character's contribution belong to the same
combat window and lives. Evaluate the main Character POV result independently.

Count every explicit manual win or loss once in the visible personal rival
score. Keep the manual provenance in the ledger and the card label. Manual
results carry no automatic contribution evidence, finishing blows, deaths,
Honorable Kills or Honor Points. Preserve any awards already recorded in
historical data. Re-evaluate an old side result only where retained evidence
supports the new semantics.

### UI semantics

The full skirmish card and cross-rival journal use the character's personal outcome. A compact card inside a rival profile must present the rival-specific result/credit, or clearly distinguish it from the overall personal outcome; never show an unqualified group Defeat as the result of a fight against a mage I helped defeat. If a single fight contains both a credited victory and a loss against one rival, represent both rather than force a misleading binary badge. A rival without enough evidence for credit remains in the history with no invented score. Keep the current native visual language and use concise labels/tooltips; exact layout can be designed later.

The rival's Skirmishes tab uses the open-world score. The #74 preview also
uses it in unit tooltips and nameplates; final contextual presentation outside
the journal remains open. The profile’s Battles tab displays confirmed opposing participation
from the Battlegrounds archive and qualifying personal events. The same
battle set supplies the Information counter. Battles cards show the team's
result, available scoreboard totals and a separate head-to-head score.
Confirmed historical events require exact identities, opposing sides,
instance map and one matching server-time interval for battle attribution.
Events without that link remain in Information and its coverage tooltip.
A missing recorded count displays zero. Unavailable native data retains its
placeholder. The final scoreboard retains the original roster. See
[Battleground product direction](battleground-product-direction.md).

**Terminal duplicate observations (13 December 2026).** A readable terminal death and a repeated notification of that same life ending must not create another encounter. A harmful-aura observation around combat closure, without independent post-revival engagement evidence, belongs to the existing terminal encounter if its association is proven; retain uncertain evidence without manufacturing a second skirmish. Repair historical split artifacts only when the same life, scope, opponent and terminal observation are established by retained evidence. Preserve the confirmed loss, chronology, evidence and rewards; do not merge a genuine later rematch after resurrection. Recovery must be idempotent and preserve ambiguous records. Do not solve duplicate records by filtering Unknown outcomes in the UI.

**Rival Skirmishes history cards.** Remove the repeated aggregate personal-score footer and its divider from each compact history card; use the existing compact card height and preserve per-encounter outcome/qualifier, participants, date, location, rewards and actions. Aggregate rival statistics belong in Information. Do not change the separate Battlegrounds history or its per-battle personal score.

### History retention

**Permanent Battle History** retains every rival and skirmish indefinitely.
It includes time, place, sides, versioned outcomes, confirmed kills, deaths and
revivals, rival contribution facts/credit, rewards, the core timeline, and the
accepted Damage Meter aggregates saved with the skirmish. Keep evidence needed
for future score re-evaluation and user-facing history independently of debug
retention. Historical facts are not overwritten by a new outcome model. There is no automatic age, count or
byte quota for this history. The cross-rival view displays the latest 100
entries. An individual rival's history includes every linked encounter.

**Debug Evidence** covers API samples, repeated readings, rejection reasons
and meter session diagnostics. It can be compacted or cleared. The core
timeline and saved damage, healing and absorb amounts remain available for
future timeline views. A user's explicit reset or profile deletion follows
the existing confirmation flow.

## 8. Real encounters and regression targets

The following are anonymized product examples, not claims that old captures already contain all required data. Preserve the real evidence and do not hard-code record IDs. See [Forever validation](forever-validation.md) for the original technical findings.

### Duskwood, 22 November 2026

The original capture was 1 vs 2, later reconstructed as 2 vs 3 with two enemy deaths and five honor. The local hunter joined an ongoing fight with a priest ally; the third enemy's death is not confirmed. A nearby friendly bystander is not a participant unless linked by meaningful action. The observed local result should be Victory if the non-elimination ending is established and the confirmed casualty balance favors the character's side; an incomplete roster or last-seen-alive enemy alone must not force Unknown. Preserve the actual two deaths and credit supported rival contributions, not blanket wins against all three opponents. The retained replay currently remains Unknown; missing evidence cannot be invented.

### Gnomeregan, 23 November 2026

- **20:08, world:4 (2 vs 2):** one enemy killed by the ally, the other (known Paladin) observed dead in a contact, without a recorded Feign Death value. Both allies alive and out of combat in two later samples. Existing result Unknown / site-anchor-missing. Strong candidate for personal Victory using corroborated local evidence without requiring an exact anchor. Investigate whether the available raw observations establish the second defeat; preserve uncertainty about an unconfirmed death and finisher. Rival credit requires actual local contribution, not only the observed group win.
- **20:11, world:7 (2 vs 3):** local character killed by a hostile player, later allied death and continued hostile activity observed; area change before final samples. Existing group result Unknown / area-changed. Expected personal Defeat on terminal death and loss of observation before a reliable ending, if no return is established. Retain the observed allied continuation and do not claim a final group winner. Credit the actual killer and only other demonstrably involved rivals for the personal death.
- **22:22, world:12 (1 vs 1):** high-level opponent lands confirmed lethal PvP damage while the character is low on health from PvE. Expected personal Defeat (already repaired in 1.1.0). Unknown level remains unknown, not a fabricated skull.
- **22:37, world:14 (1 vs 3 observed):** hostile Paladin kills the local player, two additional opponents linked to the fight, spirit release and area change, no terminal samples. Expected personal Defeat on terminal death and loss of observation without return; group result unknown. Do not credit all three automatically as personal losses.
- **20:09 and 20:20:** preserve prior improvements to teammate kills and Damage Meter-linked participation. **20:21:** do not invent the lost historical card; retain the fix preventing a subsequent combat window from replacing the first readable links. Preserve reward attribution improvements (39 historical honor, 25 linked, 14 unassigned; no automatic invented backfill).

## 9. Acceptance scenarios

1. Ordinary 1 vs 1: clear terminal win/loss yields the corresponding personal outcome, with attributed death credit where supported.
2. Group fight: include meaningful damage dealers, victims, healers, shields, crowd control and other linked support regardless of last hit or party membership.
3. Local damage, ally finishing blow: credit the local character's victory over that rival once for the relevant defeat, without claiming a personal killing blow.
4. Pure healer: heal or shield an ally fighting and killing a mage; credit the healer's victory even with zero direct damage. An unrelated heal or passive party membership earns no credit.
5. Support chain: an identifiable ally receives meaningful support connected to the same opponent and death episode. No indiscriminate credit for other enemies or unrelated earlier/later windows. Test missing and restricted endpoints.
6. Enemy receives support and kills me: attribute my loss to the killer and other rivals only where their material involvement is independently established. No automatic blanket losses.
7. Kill mage, die to surviving rogue while solo: personal Defeat, mage-specific victory credit, rogue-specific loss credit, actual finishing blow/death counters independent. If both directions are credited against one rival, show both.
8. Local character dies while allies continue: Victory if the character observes the allies eliminate the opposition and survive; Defeat if observation is lost before a reliable ending and there is no return. Apply casualty comparison if an observed non-elimination ending occurs. A later unobserved allied victory cannot change the result.
9. Death then resurrection and genuine return to same battle: keep death/credit, revise provisional personal result according to subsequent ending; distinguish new battle after respawn.
10. Local character survives and disengages: use the casualty balance at an established non-elimination ending; survival alone is not Victory.
11. Enemy retreats alive: if the encounter ends with zero deaths on either side, Draw; no fabricated death or rival credit. A favorable casualty balance can yield Victory without elimination.
12. Established mutual disengagement with equal deaths is Draw; an ongoing/settling encounter is In progress; genuinely unresolved observation may exceptionally be Unknown. Keep all real fights, even without rewards.
13. Feign Death, true corpse with missing flag, token reuse and revival: distinguish corroborated death from uncertain observation; do not require a single perfect field in all cases.
14. Duskwood and Gnomeregan: replay existing anonymized fixtures and original evidence; preserve prior roster, kill, reward, late-window fixes. Check world:4, world:7, world:12 and world:14 against section 8 without hard-coding outcomes.
15. Late arrival, visible pet from range, no initial nameplate, bystanders, unrelated PvE or independent nearby fights: keep only linked observations; no invented pre-arrival history; do not count pets as additional players.
16. Battleground recording defaults ON; label both card sizes, distinguish separate local clashes and respawns, ignore global match result as an outcome source.
17. Battleground recording OFF: no new BG records or score/reward changes; previously recorded rivals remain recognizable; open-world tracking unaffected.
18. One rival across both contexts; independent nameplate/tooltip options do not affect recording.
19. Permanent history survives reload, pruning and years of new records; oldest card retains roster, outcomes, confirmed timeline, contribution facts, aggregates and rewards. The latest-100 view is display-only.
20. Legacy group outcomes remain labeled as legacy; do not silently reinterpret as character outcomes or credit them to every rival. Re-evaluate only from sufficient retained evidence, preserve explicitly manual results, and test migration and repeat reload idempotency.
21. Duplicate notifications, overlapping meter categories, repeated read/replay, and revival followed by a new death: don't double count the same episode or erase legitimate distinct ones.
22. Report an Issue exports one pseudonymized JSONL document for one selection and copy. The report identifies outcome reason, credit evidence, unavailable fields and any sections omitted to fit the submission limit. Prior logging and SavedVariables sharing are optional.
23. Three rivals damage the character in the same lethal episode: each earns one rival loss; one friendly death episode and one skirmish result under section 6. A bystander or unrelated earlier attacker gets none.
24. Two genuine deaths of the same rival separated by revival, with qualifying local contribution in both: two rival victories, one skirmish; duplicate reads of either death do not add credit.
25. Stealth or temporary disengagement then linked re-engagement: continue the same skirmish. Two allies dead, one enemy dead, character escapes and the encounter ends: Defeat by casualty balance, not inferred intention.
26. Death, ghost run, resurrection and actual return to ongoing fight: keep the same record and original death. Later revenge after a finalized fight: start another record, even against the same enemies at the same place.
27. Chase across an ordinary zone border: do not split on zone name alone. An unrelated later PvE fight in a different place/time or bounded quiet interval can close the previous participation. An NPC mixed into the original PvP fight cannot close it by itself.
28. Delayed old meter read or kill notification after a new fight starts: only update the uniquely matched old episode; do not reopen or merge the fights. A delayed read is not proof of new activity.
29. Hybrid outcome cases: solo terminal death despite favorable casualties → Defeat; dead local player observing surviving allies eliminate the enemy → Victory; surviving disengagement with a favorable casualty balance → Victory; completed 0:0 or equal-casualty non-elimination ending → Draw; lost observation after terminal personal death → Defeat. Distinguish decisive elimination from cumulative death totals, genuine revival, incomplete observation, and an active/settling encounter. Three attackers contributing to one local death still yield one casualty.

## Boundaries and follow-up work

- This is a post-1.1.0 product redesign, not a hotfix to the released build. No runtime changes or release are implied by approval of this document.
- Preserve all existing real history, reward totals, user settings, identity handling, and the current native UI style. Separate versioned personal outcome and rival contribution from legacy side outcome; derived results must be traceable and re-evaluable without overwriting facts.
- No manual correction UI as a substitute for automatic inference. Existing manual-entry behavior remains separately identified.
- Report an Issue keeps native scrolling and focus in a compact window with one Select Report action. Preserve pseudonymization, the public attachment warning and optional use of the existing SavedVariables file. Keep evidence needed for future product views in permanent history independently of the diagnostic buffer.
- A full battle timeline viewer is later work. Preserve accessible facts and accepted aggregates now; never reconstruct exact casts, hits or times from untimed totals.
- Optional addon-to-addon synchronization between consenting friends/group members is a future idea, not a dependency. Research permitted Forever addon messages and provenance, trust, deduplication, privacy and conflicting observations before implementing. Solo operation must remain complete and useful; no expectation that opponents install Names in Red.
- Feasibility design and in-client validation remain necessary, especially for support linkage, terminal deaths/return, non-lethal outcomes and migration. Prefer small PRs: outcome boundary/evaluator, rival attribution and migration, then consistent UI/stat semantics and regression checks. Reconcile README and CurseForge descriptions when the behavior actually ships.
- Technical investigation uses [Forever validation](forever-validation.md), current source and anonymized fixtures, not speculative global combat events. See [PROJECT_CONTEXT.md](../PROJECT_CONTEXT.md) for the development handoff.

---

**Guiding principle:** Tell my character's story. Remember who I fought and helped defeat, what happened to me, and what I could know about the fight. Give healers and teammates fair credit without inventing last hits. Preserve history indefinitely. Use Draw for established equal-loss endings, and reserve Unknown for genuinely unresolved observation, not unavailable global knowledge.

## 10. Approved post-2.0.0 polish

The owner accepted release 2.0.0 and deferred these corrections until after publication. PRs #58 and #61 implement the following behavior. The owner confirmed previews `46740ff` and `df86350` in live Forever and authorized the 2.0.1 patch release. The changes shipped in [2.0.1 on GitHub](https://github.com/nick-sidorin/names-in-red/releases/tag/v2.0.1). CurseForge availability remains unverified.

- **Coverage UX.** The displayed count is the observed roster. The warning requires a concrete unresolved participant or evidence of observation cut short during an ongoing PvP exchange. Roster size, a missing finisher, or a general API restriction alone do not trigger it. The outcome evaluator retains its own `rosterComplete` evidence. The restored 2×1 World:27 is the acceptance example.
- **Manual rival identity.** A unique normalized full-name match reuses the existing profile in the client's confirmed regional name scope, or in the home realm when regional uniqueness is unavailable. The current matching target can supply a GUID directly, including the player's own character as an explicit manual entry. On save, resolve matching readable details from the target, mouseover, available nameplates and previously identified profiles. Revalidate the dialog's opening target against the typed name and the identities available at save. Later target, mouseover or fight evidence can enrich a provisional profile. Preserve unknown fields and the original context of the manual encounter. Conflicting confirmed GUIDs and ambiguous matches stay separate, including after reload.
- **Shared card action buttons.** The waypoint diamond, details icon and report bug use a common centered native button geometry wherever they appear. The frame, hit area, tooltips and action behavior are preserved.
- **Portrait and result layout.** The shared level digits are one UI unit smaller and centered in the badge. Both card layouts center each portrait with its displayed name. The compact result centers its icon and caption together. Wrapped localized names and multi-row rosters retain their layout.
- **Natural score language.** Explanatory tooltips describe defeating a rival, or being defeated by them, alone or with allies. Confirmed support retains its credit. Let Blizzard size and wrap all four profile statistics tooltips and their history lines.
- **Unit tooltip.** Its Names in Red section shows the heading plus personal rival-score icons and numbers. The profile and nameplate use the same personal total. Historical side results and the provenance of explicit manual entries remain available in the journal. Native tooltip content and the existing display options are preserved.
- **Initial selection (existing behavior, applies when entering Opponents from PvP Rank).** When initially entering the Opponents view, choose a rival from the latest encounter with an eligible profile. Use the existing history chronology, including recorded time for undated manual entries, sequence and stable ties. Within a shared encounter, prefer personal win or loss credit from that encounter. Break ties by stable rival ID. Retain the empty or first alphabetical row fallback if no encounter qualifies. Keep the roster alphabetical and scroll to reveal the initial selection. Subsequent captures and refreshes keep the current selection while it remains available. Hide and reopen retain the selected rival, tab, opened skirmish, search and scroll state for the current UI session. Explicit navigation takes precedence.
- **Open command.** The native `/nir` command opens the same journal as the minimap button, including from a macro. An already open journal stays open in its current view. Both entry points share the same frame. The minimap retains its toggle, settings and drag behavior, and `/nirreset` and `/nirdebug` keep their existing commands.
- **Out of scope:** leave honor/currency number and icon alignment as it is (owner withdrew this request after comparing the native bag presentation). No formal duels, ally profiles, target menu, progression, new timeline features, or other future-idea implementation in this polish phase.

Use focused tests and preview acceptance for the actual fixes; avoid changing the accepted Character POV scoring or old records merely for visual polish.


## PvP Rank

- Use an 812 × 670 UI-unit journal window with the native header and report
  button. The 800 × 600 content pane begins beneath the report strip. Use
  PvP Rank as the first of four existing-style external right-edge icon tabs
  (PvP Rank / Opponents / Skirmishes / Battlegrounds).
  Use the Character window's faction-specific PvP icon for PvP Rank.
  Do not consume the interior with a sidebar, introduce top-level text tabs, or
  change existing rival/encounter deep links. On the first ordinary open show
  PvP Rank; preserve explicit navigation and existing in-session view retention.
  The latest eligible rival remains the initial selection when entering Opponents.
- The hero is the official current PvP rank emblem and title, with a progress bar
  toward the next rank. Exact current / required values appear on hover only.
  The upper metrics show earned Honor and Honorable Kills. The shipped
  lower panel reads native lifetime wins (840) and matches played (839);
  the lifetime losses value is currently unavailable. The target defeats
  slot displays native played minus wins (all counted non-wins) when both
  inputs are valid and consistent; the tooltip explains the calculation.
  Unconfirmed draw/leave semantics must not suppress a valid number. See
  [Battlegrounds product direction](battleground-product-direction.md#5-pvp-rank).
  Keep the numerator and denominator of the win-rate tooltip in the same scope.
- Reuse the existing honor/HK icon language, shared widgets and native typography.
  The functional layout uses the existing defeat icon and puts the large
  rank block and two result totals above the three smaller totals.
- Use the supplied faction illustration to fill the 4:3 content pane edge to
  edge. Fit the full artwork inside the existing journal frame. Use a shared
  layout for the native rank emblem, title, localized headings, painted metric
  icons and live numbers. Reveal blue energy for Alliance and red energy for
  Horde from left to right with a shared rounded mask, fixed artwork scale and
  no overlap over the gold trim. Give the moving rounded edge a soft white
  highlight that both factions share. Hide the fill at zero or unavailable progress
  and show it in full at maximum rank. Preserve the track tooltip and use the
  functional layout when the faction or a required texture is unavailable.
- Provide independent debug previews for rank (0–14) and progress (0–100),
  with an individual reset and a test label in the mocked progress tooltip.
  Refresh the visible PvP Rank page immediately. Keep overrides in session memory
  and clear them on reload.
- Allow the PvP Rank debug preview to select either faction's art and rank
  styling independently of rank and progress. Reset to the character's
  faction with the command or on reload.
- Count finalized skirmishes once using Character POV outcomes, not per-rival
  contribution credits. Maintain a derived aggregate snapshot; initialize from
  full history when missing or incompatible, and update by replacing the previous
  contribution of a changed record, including deletion, corrections and migration.
  Zero is a valid count, not a missing-cache sentinel. A localized settings action
  to recalculate journal statistics rebuilds the derived totals from history
  without erasing any data. Reuse the existing in-memory journal index.
  Keep explicit standalone manual and legacy encounters under
  their existing outcome semantics. A reference to a shared card contributes
  through that card alone. Demo records are outside character totals.
- Use Forever’s official rank and progress and lifetime HK. Use recorded HK
  when the lifetime API is unavailable. A verified maximum rank fills the bar
  and has a maximum-rank tooltip. Missing progress gets an unavailable tooltip.
- Show a persistent per-character total of verified Honor grants observed by
  Names in Red, including independently confirmed rewards outside skirmishes
  and when battleground recording is disabled. Explain its coverage in the
  tooltip. Count separately observed grants once each when signals agree.
  Unexplained changes to the wallet do not establish an award. Keep skirmish
  and rival attribution independent of this total.
- The shipped Honor balance initialization is versioned and one-time.
  Extend it to reconcile upward on each character login/initialization:
  use the greater of the existing cumulative recorded Honor and the
  readable character wallet for currency 1792. Seed a missing recorded
  total from unique historical reward records after recovery. Settle
  observed awards before applying the wallet floor, including late login
  notifications, to prevent double counting; defer while the wallet is
  unreadable. The floor is an unattributed correction to the global
  cumulative total, not a new grant or a fabricated skirmish, rival or
  battleground reward. Do not reconcile on every zone or currency update
  once login reconciliation completes. Spending, season changes,
  attribution changes and overview recalculation must never reduce the
  cumulative total. Preserve the existing deliberate full-journal-reset
  contract: the wallet must not silently restore deliberately cleared
  statistics. A reset-specific guard must survive reload and relog.
  The metric can still omit Honor earned and spent before observation.
  Official character statistics remain separate from Character POV results.
