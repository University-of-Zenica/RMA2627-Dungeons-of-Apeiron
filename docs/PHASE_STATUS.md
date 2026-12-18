# Phase Status

| Phase | Title | Status |
|---|---|---|
| 0 | Audit and planning | ✅ Done |
| 1 | Foundation and app shell | ✅ Done |
| 2 | Basic gameplay and camera | ✅ Done |
| 3 | Room templates and seeded generation | ✅ Done |
| 4 | Combat and enemies | ✅ Done |
| 5 | Progression, bosses, optional rooms, loot, shops | ✅ Done |
| 6 | RPG character systems | ✅ Done |
| 7 | Firebase auth and persistence | ✅ Done (needs console check) |
| 8 | Shop, payments, guilds, leaderboards | ✅ Done (Firestore rules/console check) |
| 9 | Multiplayer (2-player co-op) | ✅ Done (needs Realtime DB console setup) |
| 10 | Polish and delivery | ✅ Done (phone playtest left) |
| 11 | Endless dungeon, gear and Aperon | ✅ Done (phone playtest left) |
| 12 | Co-op fixes, 3 players, saves and login | ✅ Done (two-phone playtest left) |

## Phase 0 audit (2026-12-05)
- Folder was empty; new Flutter project created (`ba.apeiron.dungeons_of_apeiron`), git initialised.
- Flutter 3.47.7 stable, Dart 3.13.5, Android SDK 36 (platform 37 installed), `flutter doctor` OK for Android.
- No Firebase config, no payment API docs, no art assets present.

## Phase 1 delivered
Landscape lock, medieval dark theme, GoRouter navigation, login/register (local dev auth),
hero creation (5 classes, avatar, manual country), profile, home menu, Flame `GameWidget` screen.
Tests: 4 passing (auth repo, class data, full register→hero→home widget flow at 2340×1080 landscape).

## Phase 2 delivered
Walled test room, joystick-driven player with wall collision (axis-separated sliding), zoomed follow camera clamped to the room.
Tests: 7 passing (3 new collision tests).

## Phase 3 delivered
15 ASCII room templates, `SeededRandom` (mulberry32), `DungeonGenerator` (20 rooms, boss every 5th, ~30% optional side rooms: treasure/shrine/challenge), `RoomBlueprint` data. The game loads the first generated room (seed param, default 1).
Tests: 13 passing (6 new: determinism, template shape, boss/optional layout, reachability of doors/enemies/boss over 25 seeds, difficulty scaling).

## Phase 4 delivered
8 data-driven enemy types over 4 behaviours (chase, kite/shoot, telegraphed dash, exploding imp) with poison/slow on-hit effects, difficulty-scaled stats. Player has class-based HP/attack/defence, an ATTACK button (swing radius; larger for archer/mage), hit invulnerability, death callback. HUD (HP, kills), room flow Combat → Cleared → Unlocked (doors opaque until all enemies die). Room Transition/Next is Phase 5.
Tests: 20 passing (7 new: enemy data, damage math, door unlock, full clear flow, death).

## Phase 5 delivered
Room flow Combat → Cleared → Unlocked → Transition → next room (walk through the right door); only the active room lives in the world. All 20 rooms playable, ending in a victory dialog. XP/levels (+10 HP, +2 attack per level), seeded loot drops (potion/gold pickups), 4 bosses every 5th room (dash + telegraphed projectile ring).
Optional rooms: after clearing a room that has a side room, a blue portal appears; treasure (gold + potion), shrine (full heal + 3 attack), challenge (extra enemies, gold reward). Leaving a side room continues to the next main room.
Shop: a merchant marker appears after each boss; a dialog (game paused) sells heal, max HP, attack, defence for dungeon gold.
Tests: 28 passing (8 new in `test/game/combat/progression_test.dart`).

## Phase 6 delivered
MP bar with regeneration; one class ability per hero (Whirlwind, Healing Aura, Fireball, Multishot, Shield Wall) on a SKILL button, costing MP with a cooldown. Ability rank +1 every 3 levels (+25% power, -5% cooldown); levels also give +5 max MP.
12 equipment items (weapon/armor/trinket, 4 tiers) dropped from seeded loot (~8% of kills, bosses always); inventory dialog (backpack button) to equip/unequip, stats update live.
Tests: 32 passing (4 new in `test/game/combat/rpg_test.dart`). Not persisted until Phase 7.

## Phase 7 delivered
Firebase Email/Password auth (`FirebaseAuthRepository`), hero saved/loaded in Firestore `users/{uid}.hero` (level, gold persist after each run). Local in-memory repos remain the defaults for tests; `main.dart` overrides them with Firebase.
Requires Email/Password enabled and Firestore created in the Firebase console.

## Phase 8 delivered
Shop screen: hero tint cosmetics (gold) and card purchases of gold packs / premium tints through a `PaymentGateway`. `MockPaymentGateway` is a clearly labelled sandbox (no real money): Visa/Mastercard detection, Luhn/expiry/CVC checks, test cards for success, decline and insufficient funds, purchase confirmation, payment history (Firestore `users/{uid}.payments`) and simulated refunds that take the goods back.
Guilds (create/join/leave, Firestore `guilds`) and leaderboards (global / country / guild, ranked by best room then level, Firestore `leaderboard/{uid}`); local sample-data repos are the test defaults. Hero now stores best room, tint, owned tints, guild; the chosen tint colours the in-game hero.
Tests: 6 new in `test/features/shop_social_test.dart`. Firestore rules must allow the `guilds` and `leaderboard` collections.

## Phase 8 delivered
Shop screen: hero tint cosmetics (gold) and card purchases of gold packs / premium tints through a `PaymentGateway`. `MockPaymentGateway` is a clearly labelled sandbox (no real money): Visa/Mastercard detection, Luhn/expiry/CVC checks, test cards for success, decline and insufficient funds, purchase confirmation, payment history (Firestore `users/{uid}.payments`) and simulated refunds that take the goods back.
Guilds (create/join/leave, Firestore `guilds`) and leaderboards (global / country / guild, ranked by best room then level, Firestore `leaderboard/{uid}`); local sample-data repos are the test defaults. Hero now stores best room, tint, owned tints, guild; the chosen tint colours the in-game hero.
Tests: 6 new in `test/features/shop_social_test.dart`. Firestore rules must allow the `guilds` and `leaderboard` collections.

## Phase 9 delivered
2-player co-op, host-authoritative over Firebase Realtime Database (~10 Hz). Home → Co-op: host creates a 5-letter room code, guest joins, host starts (same dungeon seed for both).
Host simulates enemies, rooms, loot and projectiles and streams a snapshot; enemies target the nearest living hero. Guest mirrors room/enemies/projectiles, moves and attacks locally and sends hits to the host; damage to the guest is applied on the guest's client. Kill XP (and dropped gold) is shared. Either hero at the unlocked exit moves both on. Host finishing sends victory; a partner leaving is announced.
Limits: loot pickups, merchant and side-room portals are host-only; host leaving ends the session.
Code: `lib/game/coop/` (transport interface, `CoopLink`, `RemotePlayer`), `lib/features/multiplayer/` (lobby repo, Realtime DB impl, lobby screen). Local in-memory lobby is the test default.
Tests: 7 new (`test/game/coop/coop_test.dart`, `test/features/coop_lobby_test.dart`).
Manual setup: create a Realtime Database in the Firebase console, rules `{"rules":{"coop":{".read":"auth!=null",".write":"auth!=null"}}}`, then re-download `android/app/google-services.json` (must contain `firebase_url`).

## Phase 10 (in progress)
Art: 0x72 "Dungeon Tileset II" v1.7 (CC0) in `assets/images/dt2/` (licence README included). `lib/game/art/game_art.dart` loads it; heroes (per class), the co-op partner, 8 enemies and 4 bosses use animated idle/run sprites with shadows, hit flash and poison/slow tints. Rooms use floor/wall/door tiles, pickups use coin/flask/chest sprites, plus a slash arc, hit sparks and a vignette. Unit tests skip the art (`useArt: false`) and draw plain shapes.
Audio: `flame_audio`; 8 synthesised sound effects (swing, hit, kill, hurt, pickup, ability, door, level-up) and a quiet ambient drone, generated by us in `assets/audio/` (no third-party audio). Silent in unit tests (`Sfx.enable()` only runs with `useArt`).
README written.

Playtest rework (2026-12-14):
- Fixed: every room after the first counted as cleared before its enemies spawned, so they froze. Enemies are now tracked in a roster inside `ApeironGame`; `test/game/world/all_rooms_test.dart` covers all 20 rooms.
- Lag: sound effects reuse a fixed set of players (one was leaked per sound), each room is baked into one image, paints and text layouts are cached.
- Rooms: 23 layouts in 4 themed acts (`room_templates.dart`), drawn by `room_painter.dart` / `room_view.dart` with props, torch light, liquids and spikes. One door, at the top.
- Combat: per-class combos (`attack_style.dart`), dodge, waves, elites, 5 enemy behaviours, 4 boss move sets with an enraged phase, a visible effect for every ability, closer camera.
- Each single-player run uses a new seed.
- Balance was tuned with a throwaway bot (20 runs, 5 classes): the careful bot won 13, the careless one 6.
Left: human playtest (difficulty, performance, co-op) and a release APK check on a real phone.

## Phase 11 delivered (2026-12-15)
- Dungeon: endless (`DungeonPlan.room(i)`, built on demand). Bundles of 10 rooms share a theme and a `DungeonPalette`; boss every 10th room, superboss every 50th; 62 layouts (50 combat). The merchant has a room of its own behind each boss that is not numbered.
- Monsters: 30 types, 10 bosses (`bosses.dart`), 5 superbosses, tinted by the bundle's palette. Sprites from dt2 and the new CC0 pack in `assets/images/tc/`. They doze 2 s after you enter (until you attack); unskippable intros of 2 s / 5 s for bosses / superbosses.
- Heroes: a roster of up to 8 (`users/{uid}.heroes`, `activeHero`; the old single `hero` field is migrated). Screens: Heroes and Armory.
- Economy: gold is run-only and buys utility items. Aperon (`AperonRules`): +1 per room past 10, +5 boss, +25 superboss, kept on death, spent on gear and colours; the card shop sells Aperon. Better gear also needs "Reach room X". Damage reduction is capped at 60%.
- Runs: always start at room 1; paused runs (`RunSave`) are stored after each boss and at the merchant. Leaving elsewhere warns and ends the run. Gear is locked while a run is paused. Co-op quitting is unchanged.
- Balance from a throwaway bot (reached room): starter gear 10-23, cheap gear 25-49, mid gear 35-70, best gear 78 and beyond.
- Known limit: if the app is killed mid-run, the run continues from the last boss instead of being lost.
Left: human playtest on a phone (difficulty, performance, co-op).

## Phase 12 delivered (2026-12-15)
- Co-op lag (7-8 s) and "guest cannot hurt monsters": every state update was its own Realtime DB write and they queued up faster than the network sent them, so guest hits arrived seconds late. `BundledTransport` now keeps one record per player (`coop/{code}/live/s0..s2`) with the latest state, unacknowledged events and acks; only one write is in flight, so delay stays near one round trip. Empty lists (no projectiles / last enemy) no longer break the guest's snapshot.
- The partner is drawn with their own class sprite and name (was always a knight).
- Up to 3 players (slot 0 host, 1-2 guests; slots claimed with a transaction). Monsters x1.5 health and damage per extra player (2.25x for three); a guest leaving lowers it for new rooms.
- Loot: gold, hearts and blessings are dropped for every player; a utility item exists once and goes to whoever the host sees first. Guests can use the side-room portal and the merchant.
- Falling in co-op: spectate the others (Next / Leave); a slain superboss revives everyone; when all have fallen the session and its save end. A partner silent for 15 s counts as gone.
- Saves: at the same safe points as single player, every player stores `coopRuns` on their own hero (fallen heroes as fallen). Only the host sees the save in the Co-op screen and can resume it; only heroes who still hold it may join. A guest who leaves gives up their place; the host leaving keeps the save.
- Login is kept between app starts (`AuthController.restore`). Heroes are also cached on the device (`CachedCharacterRepository`, newest copy wins, re-sent to Firestore), since a failed cloud save used to lose them.
- Admin test account `admin@gmail.com` / `123123123`: created on first login, every hero has 999,999,999 Aperon, god-mode shield button in the dungeon.
Left: playtest with two or three phones.

## Playtest fixes and polish (2026-12-17)
- Heroes lost on restart: Firestore only completes a write once the server confirms it, so offline (or with an unreachable database) the first save never finished and every later save, including the device copy, waited behind it forever. The device copy is now written at once on every change, and cloud saves give up after 10 s (`CachedCharacterRepository.saveLocal`, test `a cloud save that never answers...`).
- Music stopped for good after the first sound: every audio player asked Android for full audio focus, so each effect took it from the music player and the system stopped it. All players now share the output (`AudioContextConfigFocus.mixWithOthers`); the music is paused by hand when the app is in the background. New title theme (`music/title.m4a`) plays on every menu screen.
- Admin heroes count as having reached room 200 (`kAdminBestRoom`), so room-locked gear can be tested; the admin is kept off the leaderboard.
- Interface look: the menus and HUD are drawn on the dungeon's pixel grid (`lib/ui/pixel.dart`, `kUiPixel` = 3 logical px; HUD pieces baked at low resolution, lettering stays sharp) with bolder outlines and trims, and every menu sits in front of a real dungeon room baked by the game's own `RoomPainter`, lit by flickering torches (`lib/ui/dungeon_backdrop.dart`).
- Side rooms: the blue orb is now a stone stairwell that grinds open, with braziers, pulsing runes and rising light (`side_stairs.dart`).
- Items: hold a belt slot (or Drop in the bag) to drop one at your feet; it is only picked up again after stepping away. Tapping loot on the floor shows a card with what it does. Dropped items are local to the player in co-op.
- Settings: Sound / Interface / Controls tabs. Menu size (85-125 %), button size, left-handed layout, screen shake, vibration on hit, and a drag-to-arrange editor for the attack, ability and dodge buttons (`ui_settings.dart`, `layout_editor.dart`). Control changes apply from the next run.
- Launcher icon: pixel art made in code (`tool/gen_icon.dart`), an open door spilling torchlight with eyes in the dark; adaptive icon for Android 8+. Alternatives in `art_src/icon/`.
Left: phone playtest of all of the above.

## Pixel interface and weapon skills (2026-12-17)
- Saving: when the cloud refuses or cannot be reached on a new account, heroes are still kept on the phone (they used to be lost; test `heroes survive a restart when the cloud refuses everything`). Heroes are saved in Firestore (`users/{uid}`), which needs its own rules besides the Realtime Database's.
- Text: Pixelify Sans (OFL, `assets/fonts/`) for all small text; big titles stay Cinzel but are drawn on the interface pixel grid with a solid outline and three bands of gold (`GoldTitle`, HUD banners).
- Icons: every interface icon is baked onto a 16 x 16 pixel grid with a dark outline (`UiIcons.paint`). The Enter Dungeon panel is built from the game's own wall, door and torch sprites (`DungeonGatePainter`).
- Generated art: any PNG in `assets/images/gen/` replaces the built-in art of that name (`GenArt`); the list of everything to make is `docs/SPRITE_LIST.md`.
- Skills: each of the 35 weapons has its own skill (`lib/game/combat/skills.dart`, run by `lib/game/skill_caster.dart`); each class has one fixed move on the second button (Tumble, Shoulder Charge, Bulwark, Blink, Wisp Form) that takes on the weapon's element. New monster statuses: held, blinded, confused, marked, taunted, imprisoned. Partners see each other's skills; heals and cleansing work on whoever stands in them.
- Weapons are sidegrades: each is within +4% per step of its class's free weapon in damage per second. Some weapons were renamed to fit their skills (Grinmaw, Bellhammer, Gravedigger, Anvil of the Deep, Reliquary Censer, Apprentice's Staff, Warden's Maul).
Left: phone playtest and balance of the new skills; monster status marks are only drawn on the host in co-op.

## Skill tree overhaul (design and build 2026-12-18)
- Design: `docs/WEAPON_TREES.md` (the screen, shared rules, 35 weapon trees: every weapon starts basic and its features are unlocked) and `docs/ROOTS.md` (HP / Defence / Mana / Special roots; class moves start basic too). Paid with Aperon, permanent, locked while a run is paused; all heroes start over when it ships.
- Built on `feat/skill-tree-design`: the screen (pick a hero, swipe between weapon trees, swipe up for the roots, tap a node then "Are you sure?"), unlocks saved on the hero (`PlayerCharacter.upgrades`, key `trees` in the existing hero document, no new Firestore path), every weapon starting basic, roots and class moves. Heroes saved before this start over (level, Aperon, gear, paused run). Differences from the design are listed at the end of both docs.
- Touched hot files: `apeiron_game.dart`, `game_screen.dart` (one line). Tests: `test/game/combat/upgrades_test.dart`, skill tree added to `app_flow_test.dart`.
Left: phone playtest and balance (new heroes are weaker early on).

## Soundtrack and admin tools (2026-12-18, Mario, branch `feat/audio-and-admin`)
- Music: six generated room tracks in one style (`tool/audio/room_tracks.dart`, `dark_adventure.dart`), a new menu theme built on one hero motif (`gate_theme.dart`); a new room theme every ten rooms (`room_1`-`room_5`), side rooms have their own (`room_side`).
- Boss music: eight downloaded tracks, levelled and compressed to AAC by `tool/import_music.dart` (79 MB -> 8.7 MB). Five boss and three superboss themes rotate so each is used (`Music.bossTrack`, test `music_rotation_test.dart`). Authors and licences still to fill in: `assets/audio/music/CREDITS.md`.
- Effects: lower, darker click, level-up, revive, death denied and "The way is open" (`runes` when a side stairwell appears, else `cleared`).
- Admin: the crown button in the dungeon opens an Admin panel: god mode, Next room, Next boss, Next superboss (`ApeironGame.skipRoom`).
Left: credits for the boss tracks; phone playtest of the new audio.

## Who is working on what
| Who | What | Branch |
|---|---|---|
| Toni | Skill tree overhaul (built, in playtest) | merged into `main` |
| Mario | Music, sound effects, admin tools | merged into `main` |
