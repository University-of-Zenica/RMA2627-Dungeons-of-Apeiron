# Implementation Plan

Source of truth for scope is the master prompt (all six university requirements). This plan records the
scope decisions made to fit a 10-day deadline and a limited token budget. **No core mechanic is cut;**
only polish and breadth are trimmed.

## Scope decisions
| Area | Full spec | Plan |
|---|---|---|
| Art | Pixel-art tileset & sprites | Procedural shapes/colours in a consistent palette first; swap in one CC0 pack (e.g. Kenney / 0x72 Dungeon Tileset II) in Phase 10 if time allows |
| Audio | SFX + music | A few CC0 SFX in Phase 10, optional |
| Room templates | 15 hand-designed | 15 compact ASCII-grid templates in one Dart file; decorations/enemies randomised |
| Enemies | 8 types | 8 data-driven definitions over ~4 reusable behaviours (chase, ranged-kite, dash, explode) + on-hit effects (poison/slow) |
| Bosses | 4 with ≥2 patterns | One `BossComponent` with a pattern list per boss; telegraph = red ground circle/line |
| Ability upgrades | Progression | Skill rank +1 every 3 levels (damage/cooldown scaling) |
| Shop cosmetics | Cosmetic items | Hero tint colours |
| Payments | Real sandbox API | `PaymentGateway` interface + clearly-labelled mock; real provider when professor's docs arrive |
| Guilds / leaderboards | Firestore | Firestore repos + local sample-data repo labelled as such |
| Multiplayer | 2 real clients | Host-authoritative over Realtime DB, ~10 Hz; minimal: positions, enemy HP, attacks, room clear, shared rewards |
| Integration tests | Where useful | Unit tests for generator/systems + a few widget tests; one smoke integration test |

## Phase order
See `PHASE_STATUS.md`. Each phase ends with format → analyze → test → docs → commits → stop.

## Manual setup the team must do
- Firebase (Phase 7): create project, enable Email/Password auth, Firestore, Realtime DB; run `flutterfire configure`.
- Payment API (Phase 8): supply the professor's Demo Payment API docs and sandbox keys.
