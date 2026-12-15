# Dungeons of Apeiron

2D top-down medieval fantasy roguelite dungeon crawler for Android, built with Flutter and Flame.
Fight through a seeded, 20-room dungeon, beat a boss every fifth room, grow your hero and
take a friend along in 2-player co-op.

## Features
- **Heroes:** 5 classes (Warrior, Healer, Mage, Archer, Tank), each with its own stats and one
  ability (Whirlwind, Healing Aura, Fireball, Multishot, Shield Wall) that ranks up every 3 levels.
- **Dungeon:** 23 hand-drawn room layouts in four acts (Crypt, Drowned Halls, Arcane Library, Ember
  Forge), seeded generation (same seed = same dungeon), torch lighting, spikes, water and lava,
  optional side rooms (treasure, shrine, challenge) and a merchant after each boss.
- **Combat:** a weapon combo per class, dodge roll, critical hits; 8 enemy types over 5 behaviours
  (chase, leap, kite, dash, explode) arriving in waves, elite variants, poison/slow effects and 4
  bosses with their own telegraphed moves and an enraged second half.
- **RPG systems:** XP and levels, HP/MP, 12 equipment items in 4 tiers, loot drops, dungeon shop.
- **Online:** Firebase email/password accounts, cloud-saved heroes, guilds and leaderboards
  (global, country, guild).
- **Shop:** hero tint cosmetics, gold packs and premium tints bought through a **sandbox mock
  payment gateway** (no real money; test cards and refunds supported).
- **Co-op:** 2 players over Firebase Realtime Database, host-authoritative, joined with a
  5-letter room code.
- **Presentation:** pixel-art sprites and animations, slash and hit effects, sound effects and an
  ambient loop.

## Quick start
Requirements: Flutter 3.47.7 / Dart 3.13.5, Android SDK 36, an Android device or emulator
(landscape only).

```
flutter pub get
flutter run
```

Other commands:

```
dart format lib test
flutter analyze
flutter test
flutter build apk --debug
```

Without Firebase set up the app cannot sign in; tests use in-memory "Local development mode"
repositories and need no configuration.

## Firebase setup (once per team)
1. Create a Firebase project and add the Android app `ba.apeiron.dungeons_of_apeiron`.
2. Enable **Email/Password** authentication and create **Firestore**.
   Rules must allow the `users`, `guilds` and `leaderboard` collections for signed-in users.
3. Create a **Realtime Database** with rules
   `{"rules":{"coop":{".read":"auth!=null",".write":"auth!=null"}}}`.
4. Download `google-services.json` into `android/app/` (it must contain `firebase_url`).

## Controls
Joystick (bottom left) to move, red button to attack (hold to keep attacking), blue SKILL button,
green DODGE button, backpack button for inventory. Red markings on the floor show where an attack
will land. Beat every wave to open the door at the top of the room, then walk through it.

In a browser (`flutter run -d chrome -t lib/main_local.dart`, no Firebase needed): WASD or arrows to
move, J attack, K skill, Space dodge.

## Project layout
```
lib/app/                 app widget, router, theme
lib/features/<feature>/  data, domain, presentation (auth, character, shop, social, multiplayer...)
lib/game/                Flame game code (no Firebase / go_router imports)
lib/game/generation/     pure-Dart seeded dungeon generator
lib/game/coop/           co-op link and transport interface
lib/game/art/            sprite loading and sound helpers
assets/                  sprites (dt2) and sound effects
test/                    mirrors lib/
docs/                    plan, architecture, requirements traceability, phase status
```

## Credits and licences
- Pixel art: **Dungeon Tileset II** by 0x72, CC0 1.0 (`assets/images/dt2/`, licence README included).
- Sound effects and ambient loop: synthesised for this project, no third-party audio.
- Built with Flutter, Flame, Riverpod, go_router and Firebase.

See `docs/PHASE_STATUS.md` for development status and `docs/ARCHITECTURE.md` for design notes.
