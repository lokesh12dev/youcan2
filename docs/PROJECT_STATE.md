# YouCan project state

Snapshot: **2026-12-20** (V21 care library relaunch: 420 skin + hair demonstrations from the YouCan 2.7.0 APK live in the web app; YouCan 2.7.0 APK published as GitHub release `v2.7.0`). This is the fast-recovery view; details and evidence are in `docs/youcan-acceptance.md`, `docs/youcan-connect-handover.md` and `docs/skin-nutrition/` (V21 library: `V21_CARE_LIBRARY.md`).

Status vocabulary: **PLANNED** (specified, no code) · **IMPLEMENTED** (code exists, no test/runtime proof) · **AUTOMATED-TEST VERIFIED** · **RUNTIME-VERIFIED** (actual UI/device evidence) · **PARTIAL** · **BLOCKED** (external dependency) · **NOT IMPLEMENTED**.

## Repository checkpoint

| Item | Value |
| --- | --- |
| Authorized repository | `lokesh12dev/youcan2` |
| Local checkout | `/Users/m.lokesh/youcan2` |
| Branch | `main` |
| Code checkpoint | `cb34d6f` — `feat(skin): V21 care library relaunch with 420 demonstrations` |
| Previous checkpoint | `9de9115` — merge of PR #1 (V20 video-first Skin & Nutrition relaunch) |
| Previous checkpoint | `323f7a5` — `feat(skin): V20 video-first Skin & Nutrition relaunch` |
| Previous checkpoint | `7c3ec0c` — `feat(skin): publish all 94 video lessons with hosted media` |
| V18 auth checkpoint | `792766f` — `feat(auth): V18 Google-only public authentication` |
| Pull request | **PR #1 merged** into `main` at `9de9115` — https://github.com/lokesh12dev/youcan2/pull/1 |
| Release | **`v2.7.0`** GitHub release with `YouCan.apk` (338,179,914 bytes) — https://github.com/lokesh12dev/youcan2/releases/tag/v2.7.0 |
| Working tree | Clean after `cb34d6f`; confirm with `git status`. |
| Live web | https://youcan2.vercel.app/ serves production `dpl_BJRjXrGM2MeS2K4AQJwTMy7gqfh3` with the V21 care library (Skin · 210 / Hair · 210, Skin and Hair playback verified in the browser 2026-12-20). |

## What works (verified)

- Offline fitness logging, workout sessions, routines, history, nutrition diary, scanner flows and local backup/export.
- Root Clerk authentication on iOS: historically verified email/phone OTP sign-in, session restore from the Keychain, shared Connect identity, signed-out welcome, deep-link guard and destination resumption. The public OTP experience is **superseded by V18 Google-only**; the legacy screen is not routed.
- Local record ownership: explicit adoption of unowned history; another account is blocked.
- Connect member/trainer development workspaces and native messaging between two iOS simulators (text, replies, edits, reactions, pins, receipts), including cold-restart outbox recovery with a PostgreSQL row check.
- Coaching journeys: workout assignment/acceptance, check-in request/response, meal-plan authoring/save, consultation request/confirmation/video-room join.
- Private attachments: real MP4/M4A/PDF exchange, outsider denial, native PDF Quick Look, video form review, fixture audio playback.
- Skin & Nutrition member shell: Explore categories, search, filters, written/guided lessons, routine checklist, recipe portion → diary → Undo, saved/history, privacy scoping. Member catalog is intentionally approval-gated for guides/recipes.
- Public Skin & Nutrition video library: all 94 source lessons and 94 posters served from the Vercel Blob store, with the publication basis recorded as owner-confirmed written permission (not independently verified). Live playback verified on the public web build.
- **V20 video-first Skin & Nutrition landing (this session)**: `/#/skin-nutrition` opens an editorial video home (`skin_video_home.dart`) instead of the Explore/guide grid. The hero is deliberately configured to V006 (never `visible.first`; V001 is not promoted), eight photographic category banners render from `assets/skin/categories/` (1600×900, provenance in `manifest.json`), each collection shows three-up sub-collections, and a card opens one integrated lesson page with player, synchronized current action, previous/replay/next, an expandable step checklist, materials, quantities, safety notes and a descriptive transcript. The Watch/Follow/Read selector is removed; routine and saved remain secondary header actions. All 94 source records are partitioned exactly once across the eight collections (21/28/18/11/4/6/4/2), and no source IDs, candidate counts or publication statuses appear on the landing. Acceptance matrix and directive: `docs/specifications/V20_VIDEO_FIRST_RELAUNCH.md`; 94-row record matrix: `docs/skin-nutrition/V20_SOURCE_MATRIX.md`.
- Design system: bundled Inter 4.1, graphite/warm-peach palette, responsive layouts.
- **V18 Google-only public authentication**: Single "Continue with Google" button for new/returning users and trainers; phone/SMS/email/OTP/password/country selector/registration removed from public experience; Apple reserved behind `YOUCAN_ENABLE_APPLE_SIGN_IN`.
- **Web Clerk JS adapter (this session)**: `lib/auth/clerk_web_auth*.dart` loads clerk-js 6.50.1 as a pinned ES module, constructs `new Clerk(pk)` + `load()`, starts Google OAuth with `client.signIn.authenticateWithRedirect`, and processes returns with `handleRedirectCallback()`; the Dart SDK then `refreshClient()`s the cookie-authenticated client. Runtime-verified in the browser at `http://localhost:8650` (profile web build): welcome screen renders with zero console errors and "Continue with Google" navigates to `accounts.google.com/signin/oauth` for the Clerk instance's Google client. Final session completion awaits the owner's Google account selection.
- **Real Connect inbox end-to-end (this session)**: against the actual Connect API (`127.0.0.1:4175`) and a fresh PostgreSQL database, not the in-memory demo: trainer workspace opened with a loopback-guarded dev identity, trainer profile created and approved (request review in UI -> operator `trainer.ts approve`), client invited from the Clients UI (single-use code), client accepted via the real API, trainer sent a message from the UI (row in `message`), client replied via the API and it appeared in the app in realtime (WebSocket), client reaction/edited text appeared live, read receipt `Sent -> Read` and pinned-message banner updated live, and a message queued while the server was stopped was delivered automatically after restart with no duplicate row (client-id idempotency). Dev identity: `lib/connect/connect_dev.dart`, compiled only from `--dart-define`s, ignored in release and for non-loopback backends.
- **Local video playback (owner demo, this session)**: media server on `127.0.0.1:8651` (`scripts/serve_skin_review_media.py`, authoritative audit mapping) serves all 94 source clips, 94 posters and ranges; the app at `localhost:8650` detects it ("Local source playback is ready") and plays clips in the chapter-synced player. Verified in the browser: `V003` video element `readyState 4`, 45.7 s duration, position advancing 15.5 s → 16.9 s. Posters are real frames (JPEG 480x854). Local owner-review playback only; public publication stays gated.
- **Trainer demo without Clerk (this session)**: with `--dart-define=YOUCAN_DEV_BYPASS_AUTH=true` the Connect tab opens the isolated demo; Enter Trainer Demo shows the real workspace with Today, Clients (Alex Rivera, Jordan Blake), Connect conversations, Schedule and Profile. In-memory synthetic data only; no production authorization bypassed.
- **No-login release decision (owner, V19)**: a release build with NO Clerk key runs the local app; a present-but-invalid key (typo or test key in release) still refuses so authentication can never silently disappear.
- **Motion & UX layer (this session)**: `lib/motion/` implements the owner's full interaction list, each principle as a reusable, tested widget: rolling numbers (`RollingCounter`), stack ranks (`StackRank`/`RankBadge`), exaggeration (elastic overshoot), shared-element transition (`SharedOrigin`/Hero), origin awareness (`OriginRoute` grows from the tapped rect), morph (`MorphCard`), scroll snap (`SnapScrollPhysics`/`SnapRail`), squash & stretch (`SquashPressable`), rubber banding (`RubberBandScrollPhysics`, `rubberBand`), lever illusion (`LeverSwitch`), Doherty threshold (`DohertyBuilder`, 400 ms), anticipation (`Anticipate`/`AnticipateCurve`), skeleton screens (`SkeletonBox`/`SkeletonList`), Fitts' law (`FittsTarget`, ≥48 dp), Von Restorff (`VonRestorffHighlight`), change blindness (`ChangeFlash`), interruptible motion (`SpringMotion`), pick and roll (`PickAndRollList`), fling (`FlingDismissible`). Demo: **Settings → Motion → Motion lab**; 15 widget tests in `test/motion_test.dart`.
- Current verification (this checkpoint):
  - `flutter analyze --no-pub`: **No issues found**.
  - Full Flutter suite: **1,435 passed, 3 skipped (optional fixtures absent), 0 failed** (`build/v20-full-test-final.log`).
  - V20 Skin suite: **30 passed** (`skin_nutrition_test.dart`), including the 94-record/eight-category partition, landing-removal assertions, home → collection → lesson navigation at 390/320 RTL 2×/1120, and the integrated lesson details at 320 px with 2× text.
  - V20 responsive browser evidence: home rendered at **320/390/768/1024/1440 px** with no horizontal overflow and no page errors (`build/evidence/v20/home-*.png`), captured from the local web build.
  - V20 local playback: the loopback review server served `V006`; the browser video element reached `readyState 4` and `currentTime` advanced **0 → 1.78 s** after pressing Play.
  - Web build: **success** (dart2js, `--no-web-resources-cdn` so CanvasKit is local); the public build contains no loopback media URL (see V20-19 below).
  - iOS Simulator debug build: **success** on the merged tree (`✓ Built build/ios/iphonesimulator/Runner.app`, `build/ios-build-merge.log`) before the V20 UI change; the V20 UI has not been run on iOS.
  - Focused auth suite: **30 passed** (`auth_gate_test.dart`, `oauth_callbacks_test.dart`).

## Unverified functionality (implemented but not proven end-to-end)

- Google OAuth interactive account selection on iOS and web (web handshake now verified to Google consent; final return needs the owner).
- Web sign-in completion and reload persistence in a real browser (clerk-js callback → Dart `refreshClient` path implemented; needs a completed Google sign-in to prove).
- Structured trainer availability editor and the client slot picker (API-tested, UI run pending).
- Full invitation/share/revocation UI.
- Live microphone voice capture, waveform from a real recording, per-format save to device.
- LiveKit on physical devices/network transitions; camera and microphone quality.
- Push notification delivery and routing (no Firebase/APNs credentials/device).
- WhatsApp delivery through OpenWA (no paired handset/webhook).
- Apple sign-in (provider disabled).
- Production Clerk delivery, production Connect database, App Store signing.

## Incomplete features

- **Recipe Studio** — no implementation exists (`PROD-01`).
- **Personal Skin Coach** — no implementation under that name; only partial Skin setup/routine (`PROD-02`).
- **Photography / editorial imagery** — six Skin category images and generic ingredient art exist; premium editorial imagery for authentication, trainers, individual recipes, drinks, products and video posters is missing (`PROD-03`). This is an imagery requirement, not photo capture.
- Native end-to-end encryption for Connect messages (`CON-12`).
- Approved original member videos, diet plans, branded product profiles and measured recipes (`SKIN-05` etc.).
- Skin plan adoption UI, reminder delivery edge cases and cross-device privacy paths.

## Authentication defects and limits

**Google authentication**
- Provider button is wired to Clerk `ssoSignIn`; it is disabled when the Clerk environment does not list Google.
- OAuth callback double-exchange race (cold start + warm intent) and inactive-session-after-return are **fixed in the current checkpoint** with automated coverage. The interactive Google return is still **unverified**.
- The Clerk instance must allow the redirect URL (`youcan://auth-callback` native, current page web) and enable Google. Apple is disabled in the development instance.
- No production Clerk publishable key is stored in the repository.

**Web authentication**
- Full web sign-in is **blocked** by Clerk's development-instance browser check (`dev_browser_unauthenticated`); this is external configuration, not an app crash.
- Use `localhost`, not `127.0.0.1` (Clerk rejects the latter).
- Web Clerk persistence uses `ConnectStorage`'s in-memory map. Session survival across a page reload is **unverified** and must be checked before claiming complete web auth.

## Trainer acceptance

**PARTIAL.** Verified in development UI: trainer approval gate, Clients workspace, workout delivery, check-in, meal plan, consultation confirmation and Schedule. Structured availability is implemented and PostgreSQL-tested; the trainer editor and client slot picker still need a two-account interactive run. Invitation/share UI is API-only. Push and live WhatsApp are blocked.

**V18 trainer/Connect continuation (worktree `codex/trainer-connect-v18`, 2026-12-09):** The T01–T30 matrix is archived at `docs/specifications/TRAINER_ACCEPTANCE_T01_T30.md`. Static audit confirmed the Connect server enforces authentication on all `/v1` routes and `requireTrainer` on trainer-only endpoints (`/trainer`, `/invitations` management, work dashboard). Real server suites were executed against the development PostgreSQL database: **connect.test.ts** (three identities: realtime, durable history, idempotency, receipts, media, coaching, revocation), **availability.test.ts** (structured availability → bookable slots → server-side booking limits), **account_deletion.test.ts** and **retention.test.ts** — all passing. The Connect service is healthy at `127.0.0.1:4175`. Fixed the stale post-profile trainer tab (CON-B08, 5 regression tests) and corrected the Connect drivers to resolve root authentication before opening Connect and to detect the actual role (CON-B09, analyzed). Interactive T01–T30 UI journeys remain **BLOCKED**: no restored session is available in this worktree, and Google sign-in needs owner account selection on a simulator not owned by the auth agent. Per-journey status is in `docs/ACCEPTANCE_TESTS.md`.

## Messaging acceptance

**VERIFIED for the core native path** on two simulators: direct messages, replies, edits, reactions, pins, read receipts, sync while open, and outbox across app termination/service outage. Remaining: live push, WhatsApp delivery/inbox merge, native E2E encryption, live voice attachments on a real microphone.

**V18 trainer/Connect worktree audit (2026-12-09):** reviewed outbox persistence, optimistic-message de-duplication (`client_id`), retry/failure handling and realtime reconciliation in `connect_session.dart`/`connect_thread.dart`; no new provable defect was found, and the existing outbox tests pass in the 1,415-test suite. Real-time send/receive, replies, edits, reactions, receipts, offline recovery, voice notes, photos, video/documents and audio/video consultations still require the interactive simulator run, which is blocked by the authentication integration.

## Original video availability

**PUBLISHED — owner-authorized.** All 94 original MP4s (537,474,203 bytes) and 94 matching posters are hosted in the public Vercel Blob store `youcan-media` (region `iad1`). `assets/skin/video_candidates.json` carries `publicVideoUrl`, `publicPosterUrl`, `textApproved`, `mediaApproved` and `publicationEligible` for every record. `scripts/verify_skin_video_publication.py` verified **94/94 clips** answer a range request with HTTP 206 + `video/mp4` and **94/94 posters** answer HTTP 200 + `image/jpeg` on 2026-12-09; public web playback of V003 was exercised in the browser. The publication basis is the owner's explicit written permission, recorded as `owner-confirmed written permission 2026-12-09`; provenance was **not** independently verified (the source audit still marks the files unverified and most are third-party creator clips, some carrying TikTok/Pinterest watermarks). The 34 clips whose disposition holds a technique or claim keep the member safety warning; all 579 chapter cues remain candidate/unverified sampling anchors.

## Guided lesson implementation

**IMPLEMENTED, FIXTURE-VERIFIED.** `skin_lesson.dart` supports written and guided modes; `skin_player.dart` implements hash-bound playback, chapter/action sync, serialized seeking, speed, captions/description gates, retry, fullscreen and lifecycle handling. There is no approved source video, so member playback of an original is unverified; only a fixture and the owner-only V052 draft exist.

## Recipe Studio / Personal Skin Coach / Photography

See `docs/PRODUCT_REQUIREMENTS.md` §Editorial imagery and §Required product surfaces not yet built. Recipe Studio and Personal Skin Coach must not be reported as implemented. "Photography" means the required premium editorial-imagery layer across the product, not the existing workout session-photo feature.

## Production configuration

- Flutter reads `CLERK_PUBLISHABLE_KEY`, `YOUCAN_CONNECT_URL`, `YOUCAN_CONNECT_TERMS_URL`, `YOUCAN_CONNECT_PRIVACY_URL` and `YOUCAN_SKIN_VIDEO_BASE` through `--dart-define`; `scripts/build-vercel.sh` forwards them from the Vercel environment.
- Local `.env.local` exists and is excluded from Git (tracked `.gitignore`); `.vercelignore` also excludes every `.env*` file so deployment source never carries tokens.
- Vercel currently has one environment variable, `BLOB_READ_WRITE_TOKEN` (Production/Preview/Development, auto-added when the store was created). No Clerk/Connect defines are present, so the live web build runs the approved no-login release and Connect is not configured in this deployment.
- Connect server production database, Clerk production instance, Firebase/APNs, LiveKit and OpenWA credentials are owner-side external configuration.

## Deployment status

- **Production (2026-12-20, V21 care library)** `https://youcan2.vercel.app` serves deployment `dpl_BJRjXrGM2MeS2K4AQJwTMy7gqfh3` (`youcan2-1q9qd31q8-lokesh-online.vercel.app`, target `production`, **Ready** 2026-12-20), built from `main` `cb34d6f`. Browser verification on the alias: Skin · 210 / Hair · 210 home, category grid, Skin and Hair lesson playback (`readyState 4`, advancing `currentTime`), saved/recent/resume persistence, zero console errors.
- **Production (2026-12-10, V20)** `https://youcan2.vercel.app` served deployment `dpl_6XULr5v2YYZHZNqbectWohrYU6t4` (`youcan2-6cqckp5yr-lokesh-online.vercel.app`, target `production`, **Ready** 2026-12-10 11:02 IST), built from branch tip `323f7a5` (V20). The live V20 landing was opened in the browser: editorial hero, `THE COLLECTIONS`, eight photographic category banners and `94 demonstrations`; opening a lesson shows the integrated player and detail sections.
- **Previous production:** `dpl_Bc3MqbVBjvquypEtuuvRDmvBPDGH` (`youcan2-924l3ybos-lokesh-online.vercel.app`) served the public 94-clip library from `b1c53d1`; it is superseded by the V20 deployment. The 2026-12-09 preview `dpl_Dd1jURYfs7ubLDYrcxVojTTNpq2n` and the 2026-12-08 production `dpl_4wF9GFBKG7wc1fsUQRCNATnuiMAG` are also superseded.
- **Runtime proof for the public video launch:** the pre-V20 library showed `94 video lessons · free to watch`; 35 real Blob posters rendered on the first screen; `V003` loaded `clips/V003.mp4` (readyState 4, duration 45.7 s) and played past 0:03 with no login. Evidence: `build/evidence/public-video-V003.jpeg` and `build/vercel-public-videos.log`.
- **V20 runtime proof:** home and lesson checked in the live production browser; the deployed DOM contains no `127.0.0.1`/`localhost:8651`; local evidence for responsive widths and `currentTime` playback is under `build/evidence/v20/`.
- **Not deployed by this project:** the Connect API/PostgreSQL backend; Connect production configuration remains owner-side.
- iOS distribution: **blocked** by signing certificates/profiles and App Store configuration.

## External blockers

1. Clerk production instance, providers (Google/Apple), redirect URLs and real email/SMS delivery.
2. Vercel environment variables and Clerk web-browser behavior for the beta SDK.
3. Independent rights verification and editorial review of the 94 source clips' chapter cues and held techniques (owner-confirmed written permission recorded; media storage resolved); stills/editorial imagery.
4. Firebase/APNs credentials and a physical iOS device for push.
5. LiveKit production credentials and physical camera/microphone testing.
6. Authorized WhatsApp handset/webhook for OpenWA.
7. Apple signing identity/profiles and App Store Connect configuration.
8. Owner approval of account-deletion retention periods.

## Exact next implementation task

**Owner-gated:** complete and verify the web Google sign-in return. The handshake from `http://localhost:8650` to Google is runtime-verified; the owner must select the Google account so the callback (`__clerk_handshake` / `rotating_token_nonce`) lands on the app. Then verify: session appears without a second sign-in, reload keeps the session (Clerk cookie + Dart `refreshClient`), logout clears it, account switching works, and Connect opens without re-authentication. Mirror the same acceptance on iOS Simulator.

**Otherwise continue V19:** Recipe Studio, Personal Skin Coach and the 8 primary category interfaces; then run one published Blob clip on the iOS Simulator and remove the SKIN-B10 library-localization exemption. The full public video library is already live and browser-verified.

## 2026-12-10 - V20 video-first Skin & Nutrition relaunch

- The landing at `/#/skin-nutrition` is now an editorial video home (`skin_video_home.dart`) instead of the rejected Explore/guide grid. Primary Explore/My Routine/Saved tabs, topic grid, build-routine/start-assessment banners and the separate original-video-library button are gone; routine and saved videos are secondary header actions.
- The hero is deliberately configured (V006, never `visible.first`; V001 is not promoted) and keeps the creator attribution. Eight photographic category banners (1600x900) cover Glow Drinks, Food Recipes, Homemade Face Masks, Skincare Products, Daily Routines, DIY Topical, Body Care and Hair Care, with provenance in `assets/skin/categories/manifest.json`. Each collection has three-up sub-collections.
- The lesson page is integrated: player, synchronized NOW SHOWING action, previous/replay/next, expandable step checklist (done marks + jump), ingredients as readable chips, an honest no-measured-amounts card, a safety checklist and a timeline transcript. Watch/Follow/Read modes are removed. Details are centered at a 980 px maximum width on large screens.
- All 94 source records remain in their eight factual categories (21/28/18/11/4/6/4/2) and are partitioned exactly once across the editorial sub-collections; `docs/skin-nutrition/V20_SOURCE_MATRIX.md` records the 94 rows and states separately what was not re-verified.
- Verification: `flutter analyze --no-pub` clean; full suite **1,435 passed / 3 skipped / 0 failed** (`build/v20-full-test-final.log`); Skin suite **30 passed**; responsive browser evidence at 320/390/768/1024/1440 px with no horizontal overflow (`build/evidence/v20/`); local playback `V006` advanced `currentTime` 0 → 1.78 s; the public web build contains **0** occurrences of `127.0.0.1` or `localhost:8651`.
- Limits: rights provenance remains owner-confirmed, not independently verified; chapter cues remain sampled, not frame-validated; the V20 UI has not been run on the iOS Simulator; SKIN-B10 (English-only video surfaces) remains open.



- Local media server `scripts/serve_skin_review_media.py` runs on loopback `:8651` against the existing private audit (`~/YouCan-recovery/skin-editorial-review.html`) and the source library. Verified with curl: 94/94 clip routes, 94/94 posters, HTTP Range (206 with correct Content-Range) and CORS for `http://localhost:8650`.
- The member video library was rebuilt around real posters, human titles, durations and category collections. Source identifiers, rights and publication state moved to a separate Source review inspector. Lessons offer Watch / Follow / Read modes, chapter synchronization from the actual playback position, pause-at-chapter, resume, saved lessons, speed, fullscreen and replay. Chapter cues are labelled as estimated from source sampling, not verified frame by frame.
- Connect gained an isolated demo service (`connect_demo_data.dart`, `connect_demo.dart`): synthetic Member and Trainer identities, in-memory conversations, bidirectional messaging, read receipts, client list, practice dashboard, availability, appointments and profile editing. It never contacts Clerk or the production Connect service and is only reachable in builds compiled with `YOUCAN_DEV_AUTH` / `YOUCAN_DEV_BYPASS_AUTH`.
- Browser-verified at `http://localhost:8650`: entry without Clerk; Member/Trainer demo entry; trainer workspace with five destinations; trainer-to-member and member-to-trainer messages; direct `#/skin-nutrition`; actual video playback (position advancing on the media element), pause, chapter seek and NOW SHOWING synchronization.
- Remaining: individually authored lesson detail for all 94 records, Recipe Studio, the Skin Coach flow, demo attachments/voice/calls, and the WhatsApp workflow demonstration.

## 2026-12-20 - V21 care library relaunch (420 demonstrations from YouCan 2.7.0)

- The Skin & Nutrition landing now serves the 420-demonstration care library extracted from the YouCan 2.7.0 APK: 210 skin and 210 hair videos across 25 categories (13 skin, 12 hair), each record paired to its source pin MP4 and bundled thumbnail. Catalogue: `assets/skin/care_catalogue.json`; thumbnails: `assets/care_videos/` (420 JPGs, 27 MB). Details: `docs/skin-nutrition/V21_CARE_LIBRARY.md`.
- New surfaces: `care_home.dart` (domain switch Skin · 210 / Hair · 210, search, per-domain hero, category chips, continue watching, per-category carousels, saved sheet, privacy menu), `care_category.dart` (in-category search, portrait grid), `care_lesson.dart` (playback, resume, speed 0.75x-2x, fullscreen, save, original pin, related videos), plus `care_style.dart`, `care_widgets.dart`, `models/care_video.dart` and `services/care_video_store.dart` (`care_videos_saved_v1`, `care_videos_recent_v1`, `care_videos_resume_v1`). `skin_hub.dart` loads the care catalogue and renders `CareHomeScreen`; the V20 screens remain in the tree.
- APK: `/Users/m.lokesh/YouCan.apk` (338,179,914 bytes, SHA-256 `8fefb355c3115ccfb77a67408dacfad0d1e06d2a3e061c1ff58434a94699badb`) published as GitHub release `v2.7.0`. The release artifact is the compiled APK; the care library in this repository is a source reimplementation from the APK's bundled thumbnails and resolved pin metadata.
- Verification: `flutter analyze` clean; full suite **1,437 passed / 3 skipped / 0 failed**; targeted care/i18n/skin suites **67 passed**; local release web build rendered the library and all **420/420** bundled thumbnails decoded in the browser; Skin lesson played 56.17 s 576x1024 clip (`readyState 4`, `currentTime` 0 -> 5.95 s) and Hair lesson played 29.68 s 720x1280 clip (`readyState 4`, 0 -> 6.0 s); saved/recent/resume persisted; zero console errors. Production re-verified the same way (107 care thumbnails loaded during the run, no failed care asset requests).
- Deployment: `dpl_BJRjXrGM2MeS2K4AQJwTMy7gqfh3` (`youcan2-1q9qd31q8-lokesh-online.vercel.app`), target production, Ready 2026-12-20, aliased to `https://youcan2.vercel.app`.
- Limits: playback depends on the upstream `v1.pinimg.com` CDN (no controlled hosting, no offline download); category assignment and titles are editorial; rights provenance is the pins' own and not independently verified; the care surfaces are English-only (SKIN-B10 exemption extended). iOS/APK runtime playback not re-run.
- Bugs: SKIN-B12, SKIN-B13 recorded; OPS-B01 closed (production alias current); OPS-B02 recorded as a load-related test flake.
