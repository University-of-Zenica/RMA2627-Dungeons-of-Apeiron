# Dungeons of Apeiron

2D top-down medieval fantasy roguelite dungeon crawler for Android, built with Flutter and Flame.
Descend through an endless, seeded dungeon, beat a boss every tenth room and a superboss every
fiftieth, spend what you earn on gear and take up to two friends along in co-op.

## Features
- **Heroes:** up to 8 heroes per account, 5 classes (Warrior, Healer, Mage, Archer, Tank), each with
  its own weapon combos and one ability that ranks up every 3 levels. Progress, Aperon and gear
  belong to one hero only.
- **Dungeon:** endless and different every run. 50 combat layouts plus boss arenas and side rooms,
  in bundles of ten that share a theme and a random colour palette. A merchant's room follows every
  boss.
- **Enemies:** 30 monster types over 11 behaviours (chase, leap, kite, dash, explode, blink, summon,
  heal, lob, turret, slam) arriving in waves, elite variants, 10 bosses and 5 superbosses with their
  own telegraphed moves and entrances. Monsters doze for two seconds when you enter a room.
- **Gear:** 6 weapons and 8 armors per class and 12 trinkets, bought with **Aperon** in the Armory
  before a run and worn for the whole run. Aperon is earned past room 10 and kept after death.
- **Run items:** potions, bombs and charms found as loot or bought with gold, which lasts one run.
- **Safe exits:** after every boss and at the merchant a run can be paused and continued later.
  Leaving anywhere else ends it.
- **Online:** Firebase email/password accounts, cloud-saved heroes, guilds and leaderboards
  (global, country, guild).
- **Shop:** hero colours for Aperon; Aperon packs and premium colours bought through a **sandbox mock
  payment gateway** (no real money; test cards and refunds supported).
- **Co-op:** up to 3 players over Firebase Realtime Database, host-authoritative, joined with a
  5-letter room code. Monsters get 1.5x health and damage per extra player, gold is dropped for
  everyone, items go to whoever reaches them first, fallen heroes spectate until a superboss falls,
  and the host can resume a saved session with the same party.
- **Test account:** `admin@gmail.com` / `123123123` (made on first login) has endless Aperon and a
  god-mode switch in the dungeon.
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
green DODGE button, backpack button for the bag, item slots at the bottom (tap to use). Red markings on the floor show where an attack
will land. Beat every wave to open the door at the top of the room, then walk through it.

In a browser (`flutter run -d chrome -t lib/main_local.dart`, no Firebase needed): WASD or arrows to
move, J attack, K skill, Space dodge, 1-6 items.

## Project layout
```
lib/app/                 app widget, router, theme
lib/features/<feature>/  data, domain, presentation (auth, character, shop, social, multiplayer...)
lib/game/                Flame game code (no Firebase / go_router imports)
lib/game/generation/     pure-Dart seeded dungeon generator
lib/game/coop/           co-op link and transport interface
lib/game/art/            sprite loading and sound helpers
assets/                  sprites (dt2, tc) and sound effects
test/                    mirrors lib/
docs/                    plan, architecture, requirements traceability, phase status
```

## Credits and licences
- Pixel art: **Dungeon Tileset II** by 0x72, CC0 1.0 (`assets/images/dt2/`, licence README included).
- Pixel art: **Tiny Creatures** by Clint Bellanger, CC0 1.0 (`assets/images/tc/`, from OpenGameArt;
  cropped, the boss sprites enlarged).
- Sound effects and ambient loop: synthesised for this project, no third-party audio.
- Built with Flutter, Flame, Riverpod, go_router and Firebase.

See `docs/PHASE_STATUS.md` for development status and `docs/ARCHITECTURE.md` for design notes.
