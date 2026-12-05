# Architecture

```
Flutter UI (features/*/presentation)  ──watch──>  Riverpod Notifiers
        │ GameWidget                                   │
        ▼                                              ▼
Flame game (lib/game)  ── events/results ──>  Repositories (abstract)
        ▲                                      ├─ LocalDev* (in-memory / SharedPreferences)
        │ RoomBlueprint (pure data)            └─ Firebase* (Phase 7+)
Generator (lib/game/generation, pure Dart, seeded)
```

- **Generator** produces `RoomBlueprint` data from `(seed, roomIndex, purpose)` streams; no Flame imports, unit-tested.
- **Flame** owns world, camera, components, combat and the room state machine
  `Combat → Cleared → Unlocked → Transition → Next`. Only the active room exists in the world.
- **Game ↔ app**: the game reports run results through a callback/notifier; it never calls Firestore or payment APIs.
- **State**: Riverpod 3 `Notifier`/`NotifierProvider`. Navigation via GoRouter (`lib/app/app_router.dart`).
- **Backends**: each feature defines an abstract repository; local dev implementations are visibly labelled.
