# Battleground Personal Combat Tracker

Research and implementation proposal for the next iteration. PR #74 projects
historical events into the current archive. The tracker below requires a
separate implementation PR and live validation in Forever.

## Evidence available in Forever

The earlier private Warsong Gulch capture reported 21 killing blows and nine
deaths for the local character. All nine local Death Recaps exposed a readable
killer. All 41 observed `PARTY_KILL` events hid both endpoints. The Damage Meter
Deaths investigation found six local-player lethal hits and five local-pet
lethal hits in recaps with restricted victim identity. These are anonymous
lethal facts. The native scoreboard remains the source of the 21 total killing
blows. The other available private capture concerns a different Warsong
battle with six killing blows and zero local deaths. It cannot independently
replay the nine named local deaths or the reported Aimed Shot sequence.

| Source | Evidence to accept or retain |
| --- | --- |
| `PLAYER_DEAD`, `C_DeathRecap.GetRecapEvents()` | A fresh native lethal row can establish the local victim, readable hostile source GUID and server timestamp. Reuse the validated local reader and keep retries bounded. Environment, NPC and unknown identity remain separate causes. |
| `PARTY_KILL` | Camelot's `UnitDocumentation.lua` marks the event secret when unit identity is restricted. Accept it only with readable actor and victim GUIDs, verified hostile scope and an active battle. Hidden events are coverage observations. |
| Damage Meter Deaths and `C_DeathRecap.GetRecapEvents(recapID)` | Join a readable death-source row to its native recap ID. Check readable source GUID, spell, school, damage, timestamp and lethal/overkill fields. A verified victim GUID on that same row links the recap to the victim. An anonymous row can establish a local or pet lethal hit while leaving the victim unresolved. |
| Target, mouseover, nameplates, `UNIT_FLAGS`, `UNIT_TARGET` | Record readable GUID, hostile relation and life state when possible. Recheck token identity around reads and invalidate the binding on token reuse or removal. A valid living-to-dead observation can corroborate an already identified episode. Corpse appearance can be delayed. Exclude feign death and a prior life from correlation. |
| Direct and periodic damage | Positive overkill on a fresh qualified damage row supports lethality, including `SPELL_PERIODIC_DAMAGE`. A terminal recap can support exact lethal damage with zero overkill. Aggregate damage, a single cast, or an aura with an unknown caster or target cannot establish a named killing blow. |
| Pet ownership | Map readable pet GUIDs to a verified owner for the observed life and battle. Recheck on swaps and despawn. Preserve the physical actor and any separately established owner. |
| Active and completed states | The meter session APIs are documented as secret in combat. Sample out of combat, before departure, and retry readable IDs around completion. The previous probe observed limited archive coverage and restricted victim identities. Revisit the same IDs in a new capture to measure how often they become readable. |

Native references are from Gethe `c01a87b`,
`Interface/AddOns/Blizzard_APIDocumentationGenerated`
(`DeathRecapDocumentation.lua`, `DamageMeterDocumentation.lua`,
`UnitDocumentation.lua` and `PvpInfoDocumentation.lua`). Runtime precedents
are `Deaths.lua`, `Kills.lua`, `Debug.lua` and `BattlegroundArchive.lua`.

### Aimed Shot candidate

The owner-reported row contains a local Aimed Shot for 242 damage and 71
overkill near a named opponent's observed death. This supports a candidate
for that anonymous lethal hit. The reported observations lack a readable
victim-to-recap join or equally strong independent evidence that identifies
the recipient of that particular hit. Keep it unassigned. On a new capture,
look for the same recap ID on a readable victim row, or an independent
per-hit record with both readable endpoints, matching spell and timestamp,
and the same death episode. A nearby corpse, current target, matching class,
or only one candidate in view gives insufficient coverage to exclude the
other victims. The raw sequence is required to evaluate additional
corroborating fields in the original case.

## Proposed persistence and lifecycle

- Keep a battle-scoped record distinct from world skirmishes. Give each
  observed battle a durable local identity. Record the instance map, local GUID
  and team, verified start and completion observations, bounded active time
  and any readable native instance identity with its provenance. Attach the
  archive key once the existing completed-battle recorder can resolve it.
- Reconcile reload and reconnect against corroborating active PvP context.
  Test which native instance identifiers or timing milestones remain stable
  across both. Resume a persisted battle only when the evidence identifies
  the same active instance. Keep gaps and unmatched provisional observations
  explicit. A neighboring battle on the same map stays independent.
- Maintain observed participant membership by exact GUID and established team,
  with earliest/latest observation, sources and conflict markers. Retain
  participants who disappear or leave. Record departure only with evidence.
  Preserve the final roster and native totals as their own snapshot.
- Keep one fact per death episode, with local character, physical actor,
  victim, optional verified pet owner, server timestamp, provenance and
  coverage state. Use battle identity plus native recap ID and verified victim
  life when available. Deduplicate local recaps by the local GUID and the
  native lethal timestamp, including retries and reloads. Coalesce two sources
  only when their evidence identifies the same episode. Renew life observations
  after a verified resurrection. Never merge separate deaths solely by name,
  timestamp proximity or client uptime.
- Keep direct local finishing blows, pet finishing blows and assistance
  separate. The proposed rival personal score counts direct player-to-player
  finishing blows and deaths only. Store a verified pet kill separately,
  with its credited owner if known. An opponent's pet can be recorded as the
  physical cause of our death with a verified owner annotation. Assistance
  has no finishing-blow credit. Anonymous lethal facts inform coverage.
- Store coverage by source and phase, including missing or restricted
  identities and unobserved reload intervals. Keep readable facts only,
  bound scans and retries, and avoid permanent high-volume diagnostic data.
  Leave the lifetime Honor, world journal and native scoreboard untouched.
  Use supported events and reads. Leave the restricted Combat Log unregistered.

## Implementation and verification sequence

1. Replay a fresh opt-in capture with readable findings and coverage
   counters. Compare live, out-of-combat, completion and post-completion
   reads of the same native recap IDs. Measure named attribution separately
   for local deaths, direct local kills and pets.
2. Implement battle identity and historical participant membership. Start
   with the local Death Recap path because it supplied usable named sources.
   Test abort, roster changes, reload during active play, reconnect, queued
   consecutive battles on the same map and reload after completion.
3. Add direct kills from events with readable endpoints. Keep anonymous
   lethal rows in the research path until the victim join has been verified.
   Exercise target changes, duplicate recaps, resurrection and repeated deaths,
   periodic damage, pet swaps, competing candidates and feign death.
4. Feed verified events into the same rival projection and compare named
   counts with native aggregate totals as a coverage check. Retain unassigned
   facts and older data without inventing match scope or reconstructing
   in-battle world skirmishes. Recheck taint and sampling load in live Forever.
