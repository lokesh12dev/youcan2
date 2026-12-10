# YouCan acceptance tests

Last updated: 2026-12-09. This is the repeatable verification procedure. Detailed historical evidence and screenshots are in `docs/youcan-acceptance.md`.

## Principles

- Trainer/Connect journey IDs **T01–T30** are defined in `docs/specifications/TRAINER_ACCEPTANCE_T01_T30.md`.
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

## T01–T30 trainer/Connect status (2026-12-09)

Legend: **API PASS** = exercised against the real Connect service + development PostgreSQL by the server suites this checkpoint; still needs UI acceptance. **PRIOR UI** = earlier simulator evidence exists in `docs/youcan-acceptance.md`, not re-run now. **BLOCKED** = cannot run in this environment. **NOT RUN** = no evidence this checkpoint.

Server evidence: `connect.test.ts` (three signed identities: native realtime, durable history, idempotency, receipts, media, coaching, revocation), `availability.test.ts` (structured availability → bookable slots → server-side booking limits), `account_deletion.test.ts`, `retention.test.ts` — all passing against `youcan_connect` on the local development database.

| ID | Journey | Status this checkpoint |
| --- | --- | --- |
| T01 | Trainer dashboard actual counts | **API PASS** (`/trainer`, `/trainer/work`); UI not run |
| T02 | Dashboard actions open correct destinations | **NOT RUN** (UI); landing-tab logic covered by `connect_navigation_test.dart` |
| T03 | Trainer creates client invitation | **API PASS**; UI not run |
| T04 | Independent client accepts invitation | **API PASS**; UI not run |
| T05 | Both accounts see correct relationship | **API PASS**; UI not run |
| T06 | Trainer creates/assigns workout | **API PASS**; **PRIOR UI** |
| T07 | Client accepts workout into tracker | **API PASS**; **PRIOR UI** |
| T08 | Trainer creates Nutrition plan | **API PASS**; **PRIOR UI** |
| T09 | Client accepts plan into Nutrition | **API PASS**; **PRIOR UI** |
| T10 | Client submits exercise video | **API PASS** (attachment/media); **PRIOR UI** |
| T11 | Trainer adds timestamped correction | **API PASS** (coaching); **PRIOR UI** |
| T12 | Client opens correction at exact timestamp | **PRIOR UI** (simulator seek); not re-run |
| T13 | Trainer creates check-in | **API PASS**; **PRIOR UI** |
| T14 | Client responds to check-in | **API PASS**; **PRIOR UI** |
| T15 | Trainer receives/reviews response | **API PASS**; **PRIOR UI** |
| T16 | Authorized progress sharing | **API PASS** (sharing/authorization); UI not run |
| T17 | Trainer creates structured availability | **API PASS** (real DB); UI not run |
| T18 | Client requests actual available slot | **API PASS** (real DB); UI not run |
| T19 | Trainer confirms appointment | **API PASS**; UI not run |
| T20 | Rescheduling and cancellation | **NOT RUN** (UI); API conflict rules covered |
| T21 | Concurrent booking cannot double-book | **API PASS** for server-side booking limits; concurrency-specific assertion not separately confirmed |
| T22 | Authorized audio/video consultation | **PRIOR UI** (two simulators joined); physical devices unverified |
| T23 | Live voice recording and delivery | **BLOCKED** (physical microphone; simulator recorder aborts) |
| T24 | Photo, video, document sharing | **API PASS** (media authorization/range); **PRIOR UI** for video/PDF; live capture pending |
| T25 | Trainer shares eligible wellness lesson | **API PASS** (sharing authorization); UI not run |
| T26 | Client opens exact shared lesson revision | **PRIOR UI/API**; not re-run |
| T27 | Two-way real-time messaging | **API PASS** (WebSocket notice + history); **PRIOR UI** on two simulators |
| T28 | Offline queue survives restart without duplication | **API PASS** (idempotency) + Flutter outbox tests; **PRIOR UI** restart recovery |
| T29 | Relationship termination removes access | **API PASS** (revocation + deletion suites) |
| T30 | Professional trainer profile saves/persists | **API PASS** (trainer application); profile UI not run |

**Why the UI rows are not executed here:** this isolated worktree has no restored Clerk session and the only simulator with the installed app is potentially in use by the authentication agent. The owner-supplied Clerk key allows a build, but Google sign-in needs interactive owner account selection. Per the assignment, API-level and regression work continued instead of abandoning the task.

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
