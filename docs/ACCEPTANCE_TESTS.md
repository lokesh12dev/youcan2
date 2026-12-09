# YouCan acceptance tests

Last updated: 2026-12-09. This is the repeatable verification procedure. Detailed historical evidence and screenshots are in `docs/youcan-acceptance.md`.

## Principles

- **Runtime verification is mandatory** for user journeys. Compilation, analyzer output and unit tests are necessary but not sufficient.
- **Double verification for important bug fixes**: (1) an automated regression test that fails before the fix and passes after, and (2) an independent runtime/log/database check.
- Interactive native testing uses **Xcode + iOS Simulator only**. **Never use an Android emulator.**
- Do not repeat an investigation already recorded as verified unless its evidence is stale or the code changed.
- Record every run with its command, date, environment and result. Never write a passing result that was not executed.

## Environment

| Target | Requirement |
| --- | --- |
| Flutter | 3.47.9 (pinned revision `c197ca5199e9ee5661e865596c9c07294dfab51c`) |
| Dart | 3.13.7 (bundled) |
| Node (Connect) | 24+ |
| PostgreSQL | Dedicated Connect database for integration tests |
| Native | Xcode, booted iOS Simulator, simulator signing enabled (Keychain entitlement) |
| Web | Chrome-family browser; Clerk requires `localhost` (not `127.0.0.1`) |

Build defines: `CLERK_PUBLISHABLE_KEY`, `YOUCAN_CONNECT_URL`, optional legal URLs and `YOUCAN_SKIN_VIDEO_BASE`. Never commit their values.

## Fast gate (every change)

From `YouCan/`:

```sh
flutter analyze --no-pub
flutter test --no-pub test/<affected_test>.dart
```

Expected: `No issues found!` and the affected tests pass.

## Full Flutter regression

```sh
cd YouCan
flutter test --no-pub 2>&1 | tee build/acceptance-flutter-current.log
```

Current checkpoint result: **1,409 passed, 3 skipped (optional fixtures absent), 0 failed**. The 3 skips are fixture-dependent, not passes.

Focused auth gate:

```sh
flutter test --no-pub test/auth_gate_test.dart test/oauth_callbacks_test.dart
```

Expected: **30 passed**.

## Connect backend

```sh
cd YouCan/connect-server
npm run check
node --env-file=.env --test test/connect.test.ts
```

The PostgreSQL-backed integration tests cover messaging/authorization, structured availability, appointments, account deletion and retention purge. Record the database and result; do not run destructive tests against production data.

## iOS Simulator acceptance

1. `open -a Simulator`; `flutter devices` to get the simulator ID.
2. Launch from `YouCan/`:
   ```sh
   flutter run -d "$SIMULATOR_ID" \
     --dart-define=CLERK_PUBLISHABLE_KEY="$CLERK_PUBLISHABLE_KEY" \
     --dart-define=YOUCAN_CONNECT_URL=http://127.0.0.1:4175
   ```
3. Exercise the journey in the actual UI and capture screenshots to `build/`.
4. For driver runs: `flutter drive -d <id> --target=integration_test/<target>.dart --driver=integration_test/<driver>.dart` with the same defines.

Never substitute an Android emulator.

## Web

```sh
cd YouCan
flutter build web --release --no-pub --no-web-resources-cdn
python3 -m http.server 8646 --bind 127.0.0.1 --directory build/web
```

Open `http://localhost:8646/` for Clerk flows. Full sign-in is currently blocked by the Clerk development browser check (`dev_browser_unauthenticated`); record that as blocked, not passed.

## Manual acceptance matrix

| Area | Journey | Status at this checkpoint |
| --- | --- | --- |
| Auth | Fresh signed-out launch → welcome; restored session → app; lost session closes routes; other-account local-data block; explicit adoption | **VERIFIED** (iOS + widget tests) |
| Auth | Google OAuth return (native/web), web sign-in, reload persistence | **UNVERIFIED / BLOCKED** |
| Trainer | Availability editor → client slots → booking → conflict/out-of-window rejection | **IMPLEMENTED, UI RUN PENDING** |
| Trainer | Invitation/share/revocation UI | **API-ONLY** |
| Messaging | Two-device send/reply/edit/reaction/pin/receipt; outbox across restart | **VERIFIED** (two simulators) |
| Messaging | Push, WhatsApp delivery, live voice note, E2E encryption | **BLOCKED / UNVERIFIED / NOT IMPLEMENTED** |
| Coaching | Workout assignment/acceptance, check-in, meal plan, consultation join, form review | **VERIFIED** (development UI) |
| Skin | Explore → collection → lesson → checklist; portion → diary → Undo; saved/history | **VERIFIED** (catalog-gated) |
| Skin | Released original video playback, measured recipes, plan adoption, reminders | **BLOCKED / PARTIAL** |
| Privacy | Web session-only private data; scoped wipe; export; backup exclusion | **PARTIAL** (real web migration pending) |
| Design | Narrow width, 2.0× text, RTL, light/AMOLED | **WIDGET-VERIFIED**; VoiceOver pending |
| Builds | Web release, iOS simulator, Android compile | **VERIFIED** at prior checkpoint; re-run if affected |

## Double-verification record format

```
Bug: <ID and one-line description>
Regression test: <file::test name> (fails before: <evidence>; passes after: <log>)
Runtime check: <simulator/DB/log evidence>
Commit: <hash>
```

## Evidence locations

- `build/acceptance-flutter-*.log`, `build/acceptance-connect-api-*.log`, `build/acceptance-*.log`
- `build/acceptance-evidence/`, `build/connect-captures/` (screenshots/recordings)
- `docs/youcan-acceptance.md`, `docs/youcan-connect-handover.md`, `docs/skin-nutrition/TEST_EXECUTION_REPORT.md`

`build/` is Git-ignored; summarize durable results in the docs instead of committing large artifacts.
