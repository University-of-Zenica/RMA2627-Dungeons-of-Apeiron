# Requirements Traceability

Legend: ✅ done · 🟡 partial · ☐ not started

## R1 — Registration, profiles, RPG classes
| Criterion | Status | Implementation | Tests |
|---|---|---|---|
| Registration & login | 🟡 local dev only | `features/auth/data/auth_repository.dart`, `auth/presentation/*` | `test/features/auth_repository_test.dart`, `test/widget/app_flow_test.dart` |
| Character creation, avatar, country | 🟡 not persisted | `features/character/presentation/character_select_screen.dart` | `test/widget/app_flow_test.dart` |
| Five classes, HP/MP/ATK/DEF | 🟡 base stats only | `features/character/domain/character_class.dart` | `test/features/auth_repository_test.dart` |
| Equipment, inventory, XP/level, ability upgrades | ✅ | `game/combat/gear.dart`, `utility_items.dart`, `abilities.dart`, `progression.dart`, `features/armory/` | `test/game/combat/rpg_test.dart` |
| Profile screen | 🟡 | `features/profile/presentation/profile_screen.dart` | |

## R2 — Single-player dungeon
| Criterion | Status | Implementation | Tests |
|---|---|---|---|
| Flame integration, landscape | 🟡 | `game/apeiron_game.dart`, `features/dungeon/presentation/game_screen.dart`, `main.dart`, AndroidManifest | |
| Movement, camera, controls, templates, seed, cooldown, 20 rooms, optional rooms, 8 enemies, 4 bosses, doors, loot, difficulty | ☐ | Phases 2–5 | |

## R3 — Multiplayer · R4 — Shop/economy · R5 — Payments · R6 — Guilds/leaderboards
☐ Not started (Phases 5, 8, 9).
