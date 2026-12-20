# YouCan agent handover

Last updated: 2026-12-20, V21 care library relaunch (420 demonstrations) committed and the YouCan 2.7.0 APK published as release `v2.7.0`.

**Read order:** `AGENTS.md` → `docs/PROJECT_STATE.md` → this file → `docs/PRODUCT_REQUIREMENTS.md` → the relevant detailed report.

## Current checkpoint

- Repository: `lokesh12dev/youcan2`, local `/Users/m.lokesh/youcan2`.
- Branch: `main` (PR #1 merged at `9de9115`).
- Code checkpoint: **`cb34d6f`** (`feat(skin): V21 care library relaunch with 420 demonstrations`).
- Previous checkpoint: `9de9115` (V20 video-first Skin & Nutrition relaunch merged).
- V18 auth checkpoint: `792766f` (`feat(auth): V18 Google-only public authentication`).
- Release: `v2.7.0` with `YouCan.apk` (338,179,914 bytes) at https://github.com/lokesh12dev/youcan2/releases/tag/v2.7.0.
- Working tree: clean after `cb34d6f`; confirm with `git status` before editing.
- Production: https://youcan2.vercel.app/ serves the V21 care library (Skin · 210 / Hair · 210 verified in the browser).

## What changed in this checkpoint (V18 Google-only)

1. **Public welcome is now Google-only**: Single "Continue with Google" button for new/returning members and trainers (Inter, graphite, warm peach palette). Phone/SMS, email/OTP, country selector, passwords, and separate manual registration removed from public experience.
2. **Trainer path preserved via Google identity**: Same Google sign-in → Connect → Profile → Request trainer review. No separate trainer registration.
3. **Clerk Application A preserved**: `app_3N8Hppv2IGKejPdvGTo05Vi3fo9`, `ins_3N8Hpt8jY8P1vOO9IFzoiR6dbvL`. Existing user IDs, data, roles, relationships retained.
4. **Account-linking migration gate** (`docs/GOOGLE_AUTH_MIGRATION.md`): Legacy Clerk methods (email OTP, phone) remain enabled until migration is verified. Never delete accounts.
5. **OAuth callback serialization + SessionValidity retained**: Cold-start queue, duplicates/concurrency, failure/retry/cancel/logout handled; expiry/revocation guard without SDK refresh race.
6. **Apple support reserved**: Behind `YOUCAN_ENABLE_APPLE_SIGN_IN` (false by default) + provider setting; no paid provider enabled.
7. **AuthGate signed-in child keyed `auth-signed-in-app`**: Live drivers wait for this key; `live_session_driver.dart` waits for `auth-google`.
8. **Welcome pending panel simplified**: Legal links, start-over, callback failure/retry/cancel diagnostics retained.
9. **30 focused auth tests pass**; full suite 1,409 pass; `flutter analyze --no-pub` clean; web release build succeeds.
10. **Committed and pushed**: Remote SHA `792766f`, PR #1 updated.

## Verification evidence

| Check | Result |
| --- | --- |
| `flutter analyze --no-pub` | **No issues found** |
| Full Flutter suite | **1,409 passed, 3 skipped, 0 failed** (`build/acceptance-flutter-google-only.log`) |
| Focused auth tests | **30 passed** (`auth_gate_test.dart`, `oauth_callbacks_test.dart`) |
| Web release build | **Success** (`build/web-release-google-only.log`) |
| Web live site | HTTP 200 at `https://youcan2.vercel.app/` (does not prove current revision or auth) |
| iOS Simulator Google build | Running — waiting for owner's interactive account selection (up to 10 min) |

Not yet run/verified: Interactive Google OAuth return on iOS, web sign-in (blocked by `dev_browser_unauthenticated`), reload persistence, physical-device checks. Do not claim them.

## Remaining defects / gaps

See `docs/BUG_REGISTER.md`. Highest priority:

1. **AUTH-B06 / AUTH-B09** Google OAuth interactive verification (native + web) and account-linking migration before disabling legacy Clerk methods.
2. **AUTH-B04/B05** Web sign-in blocked by Clerk's development browser check; needs supported Clerk JS adapter (`SignIn.sso` + `handleRedirectCallback`) and reload persistence verification.
3. **CON-B01** Two-account UI run for structured trainer availability + consultation slots.
4. **CON-B02** Invitation/share/revocation UI run.
5. **SKIN-B01/B02** Content approval and released-video playback (external editorial gate).
6. **GAP-01/02/03** Recipe Studio and Personal Skin Coach are not implemented; premium editorial imagery is only partial (this is not photo capture).

## Exact next action

**V20 follow-ups:** run the V20 home → collection → lesson journey on the iOS Simulator (never Android emulator), then localize the video surfaces and remove the SKIN-B10 exemption. Keep the owner-gated Clerk work in `docs/PROJECT_STATE.md` separate: finish Google web sign-in return/persistence only with the owner present.

## Rules for the next agent

- Do not restart the project or repeat completed investigations.
- Do not discard uncommitted work; inspect it first.
- Do not mark a feature complete without runtime evidence.
- Update `PROJECT_STATE.md`, `BUG_REGISTER.md` and this file after every meaningful milestone.
- Commit and push to the authorized branch; update PR #1; never force-push.
- No Android emulator; use Xcode + iOS Simulator for interactive native testing.

## Handover template (append after a milestone)

```
### <date> — <milestone>
- Changes: <files/features>
- Verification: <commands and actual results>
- Bugs fixed: <IDs>  Bugs remaining: <IDs>
- Commit: <hash>  PR: #1
- Exact next action: <one task>
- Blockers: <external only>
```

### 2026-12-09 — V18 Google-only public authentication committed
- Changes: `lib/auth/auth_welcome.dart`, `lib/auth/youcan_auth.dart`, `lib/auth/auth_code_screen.dart`, `test/auth_gate_test.dart`, `integration_test/live_auth_driver.dart`, `integration_test/live_session_driver.dart`, `docs/GOOGLE_AUTH_MIGRATION.md`, `docs/youcan-connect-handover.md`, `docs/PROJECT_STATE.md`, `docs/BUG_REGISTER.md`, `docs/AGENT_HANDOVER.md`
- Verification: `flutter analyze --no-pub` clean; focused auth tests 30 passed; full suite 1,409 passed; web release build success; iOS build running
- Bugs fixed: AUTH-B01, B02, B03 (automated); AUTH-B08 (gitignore)
- Bugs remaining: AUTH-B04, B05, B06, B09, B10; CON-B01, B02, B03, B04, B05, B06, B07; SKIN-B01–B06; GAP-01–03
- Commit: `792766f`  PR: #1
- Exact next action: Implement Clerk JS web adapter for `dev_browser_unauthenticated` + reload persistence; verify web sign-in at localhost:8650; complete iOS Google live verification with owner
- Blockers: Clerk JS adapter implementation; owner's interactive Google account selection on iOS; Clerk dashboard web persistence behavior

### 2026-12-09 — V18 continuation: verified Google-only HEAD, spec archive, imagery correction, search-detail fix
- Changes: `AGENTS.md` (worktree/concurrency and editorial-imagery rules); `docs/specifications/README.md` + `V18.md`; `docs/PRODUCT_REQUIREMENTS.md` editorial-imagery section and status legend; `docs/BUG_REGISTER.md` GAP-03 + SKIN-B07; `docs/PROJECT_STATE.md`; `lib/screens/nutrition/skin_search.dart` and `skin_library.dart` (catalog injection, ingredient-detail navigation); `test/skin_nutrition_test.dart`; `integration_test/live_auth_driver.dart` (unused variable removed).
- Verification: `flutter analyze --no-pub` clean; full suite independently re-run at `3559d03` → **1,409 passed / 3 skipped / 0 failed** (`build/acceptance-flutter-v18-head.log`); focused auth **30 passed**; Skin suite **27 passed** including the new search → ingredient-detail regression.
- Bugs fixed: SKIN-B07 (automated test); analyzer unused-variable warning.
- Bugs remaining: AUTH-B04, B05, B06, B09, B10; CON-B01–B07; SKIN-B01–B06; GAP-01/02/03.
- Commit: `e294cca` (code)  PR: #1
- Vercel verification: `youcan2.vercel.app` (HTTP 200) serves production deployment `dpl_4wF9GFBKG7wc1fsUQRCNATnuiMAG`, Ready but created 2026-12-08 23:03 IST; the latest Preview is `dpl_Dd1jURYfs7ubLDYrcxVojTTNpq2n` from 2026-12-09 15:25 IST. No production promotion was performed (owner authorization required).
- Exact next action: repair web Google authentication (supported Clerk browser integration or approved production-instance configuration) and verify reload persistence at `http://localhost:8650`; fall back to the two-account trainer-availability UI run if Clerk access is unavailable.
- Blockers: Clerk dashboard/browser integration; owner's interactive Google account selection; content rights and approved editorial assets.

### 2026-12-09 — Web Clerk JS adapter: real Google handshake verified at localhost:8650
- Changes: `lib/auth/clerk_web_auth.dart`, `clerk_web_auth_stub.dart`, `clerk_web_auth_web.dart` (new); `lib/auth/auth_welcome.dart`, `web_redirect_web.dart`, `youcan_auth.dart`.
- Discovery: the `@latest` clerk-js UMD bundle no longer exposes `window.Clerk`; the ES module build does (`new Clerk(pk)` + `await load()`). The current `SignIn` resource has no `sso()`; the supported call is `client.signIn.authenticateWithRedirect({ strategy, redirectUrl, redirectUrlComplete })`. `handleRedirectCallback()` exists on the instance.
- Verification: `flutter analyze --no-pub` clean; focused auth 30 passed. Browser at `http://localhost:8650` (profile web build, `--no-web-resources-cdn` so CanvasKit is local): welcome screen renders with zero console errors; "Continue with Google" navigates to `accounts.google.com/signin/oauth` for the Clerk instance's Google client. Callback completion needs the owner's Google account selection.
- Bugs: AUTH-B04 downgraded to PARTIAL with handshake evidence; AUTH-B05 design documented (clerk-js cookies + credentialed FAPI refresh); AUTH-B06 web handshake verified.
- Exact next action: with the owner present, finish the Google consent, then verify session, reload persistence, logout, account switching and Connect; mirror on iOS Simulator.
- Blockers: owner's interactive Google account selection; Clerk production instance for pk_live deployment.
- Merge verification (trainer/Connect + web adapter): full suite **1,415 passed / 3 skipped / 0 failed** (`build/acceptance-flutter-merge.log`); iOS Simulator debug build **success** (`build/ios-build-merge.log`); PR #1 body refreshed.

### 2026-12-09 — Trainer/Connect V18 continuation (isolated worktree)
- Branch/worktree: `codex/trainer-connect-v18` at `/Users/m.lokesh/newyoucan1/youcan-trainer-v18`, based on `bbb0560`. The auth agent's checkout was not touched.
- Scope: trainer portal navigation/role resolution, Connect/messaging audit, acceptance-driver maintenance.
- Changes: `lib/connect/connect_workspace.dart` (role-aware landing tab), `test/connect_navigation_test.dart` (5 cases), `integration_test/connect_screenshot_driver.dart` (Google-only orchestration; optional `YOUCAN_TEST_GOOGLE=1` owner sign-in), `integration_test/live_connect_driver.dart` (current second-login labels), `docs/BUG_REGISTER.md`, `docs/PROJECT_STATE.md`.
- Verification: `flutter analyze --no-pub` **clean**; full worktree suite **1,415 passed / 3 skipped / 0 failed** (`build/acceptance-trainer-v18.log`); `test/connect_navigation_test.dart` **5 passed**; Connect server `npm run check` **passes**; Connect service healthy at `127.0.0.1:4175` (`/health/ready` → ok).
- Not executed: T01–T30 (the matrix is not archived in the repository); interactive trainer/Connect journeys (no Clerk publishable key in this checkout and the auth agent owns the Google sign-in files); Connect PostgreSQL integration tests (no `DATABASE_URL`/`.env` in this checkout).
- Bug fixed: CON-B08 (automated); CON-B09 (analyzed, run blocked).
- Messaging audit: outbox persistence/dedup/retry and realtime reconciliation reviewed; no new provable defect, existing outbox tests pass. Interactive messaging/media/call verification blocked.
- Commit: `c2aed7b` (code)
- Exact next action: after the auth work is integrated, run `connect_screenshot_driver.dart` on the "YouCan Trainer" simulator with a restored session and execute the trainer/Connect journeys (clients, invitations, coaching work, availability/booking, messaging).
- Blockers: authentication integration; owner Google sign-in; database env for server integration tests.

### 2026-12-09 — Trainer/Connect continuation 2: T01–T30 archived, server acceptance executed
- Supplied configuration: the owner's Clerk development application/issuer and `YOUCAN_CONNECT_URL`; values are not stored in the repository. The existing Connect backend was used as-is.
- Changes: `docs/specifications/TRAINER_ACCEPTANCE_T01_T30.md` (+ index); T01–T30 status matrix in `docs/ACCEPTANCE_TESTS.md`; `integration_test/connect_screenshot_driver.dart` now resolves root authentication (restored session vs Google welcome) before opening Connect and detects the actual role from the UI.
- Verification: `flutter analyze --no-pub` clean; full Flutter suite **1,415 passed / 3 skipped / 0 failed**; Connect server suites against the development PostgreSQL: `availability.test.ts` **2 passed**, `connect.test.ts` **1 passed** (three identities: realtime, history, idempotency, receipts, media, coaching, revocation), `account_deletion.test.ts` + `retention.test.ts` **2 passed**; `/health/ready` ok.
- Not executed: T01–T30 UI journeys. No restored session exists in this worktree; Google sign-in needs owner account selection on a simulator not owned by the auth agent.
- Bugs fixed: CON-B08 (automated); CON-B09 (driver corrected, run blocked).
- Commit: see `git log` on `codex/trainer-connect-v18`.
- Exact next action: with an owner-authenticated simulator session, run `connect_screenshot_driver.dart` for client and trainer roles and execute T01–T30; then integrate this branch into PR #1 after the auth branch lands.
- Blockers: interactive Clerk session; physical microphone/camera; content approval.

### 2026-12-09 — Motion & interaction layer (19 principles) + Motion lab
- Changes: new `lib/motion/` toolkit (`motion.dart` tokens, `spring.dart`, `press.dart`, `transitions.dart`, `scroll.dart`, `controls.dart`, `feedback.dart`, `collections.dart`, `rolling_counter.dart`, `motion_library.dart`); new `lib/screens/motion_lab_screen.dart`; Settings gains a Motion category (App group) with the lab; 8 new l10n keys (en/es, others pending); `test/motion_test.dart` (15 tests).
- Principles implemented: rolling numbers, stack ranks, exaggeration, shared-element transition, origin awareness, morph, scroll snap, squash & stretch, rubber banding, lever illusion, Doherty threshold, anticipation, skeleton screens, Fitts' law, Von Restorff, change blindness, interruptible motion, pick and roll, fling.
- Verification: `flutter analyze --no-pub` clean; motion suite **15 passed**; i18n **29 passed**; settings **15 passed**; full suite **1,432 passed / 3 skipped / 0 failed** (`build/acceptance-flutter-motion.log`); web runtime at `http://localhost:8650`: Settings shows Motion → lab renders every section with **zero console errors**; iPhone 18 Pro simulator run available.
- Not verified: per-effect visual polish judgement on a physical device; iOS run of the motion build re-launched but not re-checked interactively.
- Exact next action: owner reviews Settings → Motion → Motion lab and names any effect to tune; then continue the remaining V18 audit items.

### 2026-12-09 - V19 spec received: local video playback and Trainer demo verified
- Specification archived verbatim at `docs/specifications/WELLNESS_PRODUCT_SPEC.md` and referenced from `AGENTS.md`.
- Local media server: `python3 scripts/serve_skin_review_media.py --audit ~/YouCan-recovery/skin-editorial-review.html --media-root "~/Desktop/ skincare and recipe " --port 8651` (audit holds the authoritative V-ID mapping and file sizes). Verified: `/health` 94 records, Range request 206, poster JPEG.
- App (web build at localhost:8650): video library detects the server and plays; `V003` readyState 4, duration 45.7 s, position advancing. Trainer Demo opened via `YOUCAN_DEV_BYPASS_AUTH=true`: five destinations and interactive clients/messages.
- `youcan_auth.dart`: no-key release builds now run the local app (owner V19 decision); invalid or test keys in release still show the configuration screen.
- Verification: `flutter analyze --no-pub` clean; focused auth/motion suite 45 passed.
- Next: category-wise browsing polish, individual lesson completion, Recipe Studio, Personal Skin Coach, trainer messaging depth - per the spec's implementation order.

### 2026-12-09 - Real Connect inbox end-to-end (no Clerk, real API + PostgreSQL)
- Infrastructure used: Homebrew PostgreSQL 16 at 127.0.0.1:5432, fresh database `youcan_connect_e2e` migrated with `node src/migrate.ts`; Connect API on 127.0.0.1:4175 with `CLERK_JWT_KEY` = a locally generated RSA public key, `CLERK_ISSUER` = the dev Clerk issuer, `CLERK_AUTHORIZED_PARTIES=http://localhost:8650`, `ATTACHMENT_ROOT=/tmp/youcan-e2e/attachments`.
- Dev identity: tokens are RS256 JWTs minted locally (header `cat: cl_B7d4PD111AAA` is required by `@clerk/backend`; claims iss/sub/sid/sts/azp/exp). The app reads `YOUCAN_DEV_CONNECT_JWT` + `YOUCAN_DEV_CONNECT_USER`; `lib/connect/connect_dev.dart` ignores them in release builds and for non-loopback `YOUCAN_CONNECT_URL`.
- Web build: `flutter build web --profile --no-pub --no-web-resources-cdn --dart-define=YOUCAN_DEV_BYPASS_AUTH=true --dart-define=YOUCAN_CONNECT_URL=http://127.0.0.1:4175 --dart-define=YOUCAN_DEV_CONNECT_JWT=... --dart-define=YOUCAN_DEV_CONNECT_USER=user_e2etrainer000000000000001`, served on localhost:8650.
- Journey executed: profile named Coach Lokesh -> trainer review requested -> operator approved -> client invited from UI (code captured from the app's clipboard write) -> client accepted via API -> trainer message from UI -> client reply via API -> realtime in UI -> reaction + edit live -> receipt read + pin live -> server stopped, message queued -> server restarted -> delivered automatically, single row.
- Verification: `flutter analyze --no-pub` clean; `connect_navigation_test` + `connect_outbox_test` 6 passed.
- Cleanup note: `/tmp/youcan-e2e` holds the run's private key/tokens and the database is `youcan_connect_e2e`; delete both when the run is no longer needed.

### 2026-12-09/10 — Public 94-clip Skin & Nutrition video library deployed
- Authorization: the owner explicitly directed publication of the complete library on 2026-12-09 and confirmed in writing that written permission exists. The catalog records `rightsStatus: "owner-confirmed written permission 2026-12-09"`; this is the owner's representation, **not** independent provenance verification (source audit remains "Unverified; internal reference only"; clips show TikTok/Pinterest watermarks).
- Media: public Vercel Blob store `youcan-media` (`store_QgDSXE4e7PZ4VQAF`, `iad1`), paths `clips/V001.mp4`…`clips/V094.mp4` and `posters/V001.jpg`…`posters/V094.jpg`; 537,474,203 bytes of clips + 4.18 MB of generated posters. Upload script: `node /tmp/youcan-e2e/blob-upload/upload.mjs` (resumable, `allowOverwrite`); result **188/188 uploaded, 0 failed**.
- Catalog: all 94 records now carry HTTPS `publicVideoUrl`/`publicPosterUrl` and open `textApproved`/`mediaApproved`/`publicationEligible`; 579 chapter cues remain candidate anchors and the 34 held-technique clips keep the member safety warning.
- Code: `SkinVideoCandidate.publicPosterUrl`; hosted poster rendering and public related-lesson playback in `skin_video_library.dart`; public entry point text localized as `skinExplorePublishedLessons` in all 22 languages (20 new ARB translations added); repeatable `scripts/publish_skin_video_library.py` and `scripts/verify_skin_video_publication.py`.
- Localization debt: the video-library screen chrome and the 94 catalog records are still English-only; `test/i18n_test.dart` exempts only `skin_video_library.dart` for this launch and SKIN-B10 tracks removal of the exemption.
- Security: `.vercelignore` previously did not exclude `.env.local`, so `vercel deploy` could upload the Blob write token with deployment source. Commit `b1c53d1` excludes every `.env*` file. If deployment source is shared beyond the owner, rotate the Blob token in the Vercel dashboard and update the project env.
- Verification: `python3 scripts/verify_skin_video_publication.py` → **94/94 clips HTTP 206 `video/mp4`, 94/94 posters HTTP 200 `image/jpeg`**; `flutter analyze --no-pub` clean; full suite **1,432 passed / 3 skipped / 0 failed** (`build/acceptance-flutter-public-videos-2.log`); `flutter build web --release` succeeded with 188 Blob URLs in the bundled catalog.
- Deployment: `dpl_Bc3MqbVBjvquypEtuuvRDmvBPDGH` (`youcan2-924l3ybos-lokesh-online.vercel.app`), target production, Ready 2026-12-10 00:12 IST, aliased to `https://youcan2.vercel.app` (HTTP 200). Browser run on the alias: Explore shows `94 video lessons · free to watch`; library loaded 35 real Blob posters; V003 played `clips/V003.mp4` past 0:03 without login. Evidence: `build/evidence/public-video-V003.jpeg`, `build/vercel-public-videos.log`.
- Commits: `7c3ec0c` (publication), `b1c53d1` (Vercel env exclusion), both pushed; PR #1 head = `b1c53d1`. Docs update follows.
- Bugs: SKIN-B01 **FIXED / RUNTIME-VERIFIED (WEB)**; SKIN-B02 **PARTIAL / RUNTIME-VERIFIED (WEB)** (iOS and chapter sync unverified); SKIN-B10 **OPEN / DOCUMENTED EXEMPTION**.
- Not verified: iOS playback of a published Blob clip; chapter/caption accuracy against the encoded renditions; independent rights clearance; 34 held techniques and all creator claims remain editorial work.
- Exact next action: finish the V19 product surfaces (Recipe Studio, Personal Skin Coach, 8 category interfaces), remove SKIN-B10 by localizing the library, and run one published clip on the iOS Simulator. Owner-side: rotate the Blob write token if deployment source is shared, and configure Clerk/Connect production env before enabling auth.

### 2026-12-10 — V20 video-first Skin & Nutrition relaunch
- Owner decision: the deployed `https://youcan2.vercel.app/#/skin-nutrition` Explore/guide-grid landing was rejected. The directive is archived at `docs/specifications/V20_VIDEO_FIRST_RELAUNCH.md` with the V20-01…V20-26 matrix.
- Changes: `lib/screens/nutrition/skin_video_home.dart` (new editorial home, category collection, saved sheet), `skin_video_editorial.dart` (hero V006, eight collections, sub-collections partitioning all 94 records), `skin_video_media.dart` (media URL/playback/personal-state keys, compile-time local review gate), `skin_hub.dart` (no tabs), `skin_video_library.dart` (integrated lesson page; Watch/Follow/Read removed; chips, quantity card, safety list, transcript timeline, step list, 980 px wide layout), `assets/skin/categories/` (8 banners at 1600x900 + `manifest.json`), three new `assets/skin/editorial` photos, `pubspec.yaml`, `test/skin_nutrition_test.dart`, `test/i18n_test.dart`.
- Verification: `flutter analyze --no-pub` clean; full suite **1,435 passed / 3 skipped / 0 failed** (`build/v20-full-test-final.log`); Skin suite **30 passed**; home captured at **320/390/768/1024/1440 px** with no horizontal overflow and no page errors (`build/evidence/v20/home-*.png`); lesson sections captured at 390 px; local playback `V006` reached `readyState 4` and `currentTime` advanced **0 → 1.78 s**; the public web build has **0** occurrences of `127.0.0.1`/`localhost:8651`.
- Bugs fixed: SKIN-B11. Landing defects covered: V20-02…V20-06, V20-08, V20-09, V20-25.
- Bugs remaining: SKIN-B10 (English-only video surfaces; exemption now lists the three V20 files), SKIN-B01…B06, GAP-01…03.
- Not verified: V20 UI on the iOS Simulator; per-video rights provenance or chapter-cue accuracy (the owner-confirmed permission basis is unchanged); individual lesson content beyond the sampled cues.
- Commit: `323f7a5` on `codex/skin-video-library-local-review`. PR: #1.
- Deployment: `dpl_6XULr5v2YYZHZNqbectWohrYU6t4` (`youcan2-6cqckp5yr-lokesh-online.vercel.app`), production, Ready, aliased to `https://youcan2.vercel.app`; the live V20 landing and lesson were opened in the browser.


### 2026-12-20 — V21 care library relaunch (420 demonstrations) + YouCan 2.7.0 release
- Changes: `lib/models/care_video.dart`, `lib/services/care_video_store.dart`, `lib/screens/nutrition/care_home.dart`, `care_category.dart`, `care_lesson.dart`, `care_style.dart`, `care_widgets.dart` (new); `skin_hub.dart` (loads the care catalogue, renders `CareHomeScreen`); `assets/skin/care_catalogue.json` + `assets/care_videos/` (420 JPGs); `pubspec.yaml`; `test/skin_nutrition_test.dart`; `test/i18n_test.dart`; `docs/skin-nutrition/V21_CARE_LIBRARY.md` (new).
- Verification: `flutter analyze` clean; full suite **1,437 passed / 3 skipped / 0 failed**; targeted care/i18n/skin suites **67 passed**; local release web build + Playwright: home Skin · 210 / Hair · 210, category grid, Skin lesson 56.17 s (`readyState 4`, 0 → 5.95 s), Hair lesson 29.68 s (0 → 6.0 s), saved/recent/resume persisted, **420/420** thumbnails decoded, zero console errors. Production re-verified after deploy with the same flows.
- Bugs fixed: OPS-B01 (production alias current). Bugs remaining: SKIN-B10 (English-only care surfaces), SKIN-B12 (upstream CDN dependency), SKIN-B13 (rights provenance), OPS-B02 (motion test flake under load); AUTH/CON/SKIN/GAP items unchanged.
- Commit: `cb34d6f`  Release: `v2.7.0` (YouCan.apk, 338,179,914 bytes)  Deployment: `dpl_BJRjXrGM2MeS2K4AQJwTMy7gqfh3` → https://youcan2.vercel.app
- Exact next action: run one care lesson on the iOS Simulator or the released APK to confirm native playback, then localize the care surfaces and remove the SKIN-B10 exemption.
- Blockers: no Android emulator/aapt in this environment; APK Dart sources are AOT-compiled and not recoverable; upstream pin rights are the owner's basis, not independently verified.
