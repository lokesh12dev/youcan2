# YouCan bug register

Last updated: 2026-12-20. Only record defects that are observed or explicitly unverified; never mark a fix verified without evidence. Historical detail for Skin & Nutrition is in `docs/skin-nutrition/MISTAKE_REGISTER.md` (SN-01…SN-15) and is not duplicated here.

Status: **PLANNED** · **IMPLEMENTED** · **AUTOMATED-TEST VERIFIED** · **RUNTIME-VERIFIED** · **OPEN** · **FIXED / AUTOMATED** · **FIXED / VERIFIED** · **BLOCKED** (external) · **NOT IMPLEMENTED**.

## Authentication

| ID | Severity | Defect | Status | Evidence / next action |
| --- | --- | --- | --- | --- |
| AUTH-B01 | Critical | An OAuth callback URL could be exchanged twice when delivered on cold start and again as a warm intent, corrupting the sign-in/session state. | **FIXED / AUTOMATED** | `OAuthCallbacks` serializes exchange per URL and logs no URLs; `auth_gate_test.dart` covers duplicate delivery. Interactive Google return remains unverified. |
| AUTH-B02 | Critical | Returning from Google could leave a valid session created but inactive, appearing as a redirect back to sign-in. | **FIXED / AUTOMATED** | `reconcileSession` activates only the session created by this attempt; never a historical session. Needs interactive Google verification. |
| AUTH-B03 | Critical | Beta SDK could renew a JWT without updating its Client after token rejection, leaving an expired identity on screen. | **FIXED / AUTOMATED** | `SessionValidity` observes expiry and terminal token errors without restarting the racing refresh timer; tests cover expiry, 401, old-session rejection. |
| AUTH-B04 | High | Web sign-in cannot complete in the development Clerk instance (`dev_browser_unauthenticated`). | **PARTIAL / RUNTIME-VERIFIED HANDSHAKE** | Web adapter rewritten against clerk-js 6.50.1 ES module: `new Clerk(pk)` + `load()`, `client.signIn.authenticateWithRedirect`, `handleRedirectCallback`. At `http://localhost:8650`: welcome renders with zero console errors and the Google button navigates to `accounts.google.com/signin/oauth` (verified 2026-12-09). Final callback/session completion needs the owner's Google account selection. |
| AUTH-B05 | High | Web Clerk persistence is in-memory (`ConnectStorage` web path); session survival across page reload is unverified. | **OPEN / UNVERIFIED (design in place)** | Web session is now held by clerk-js browser storage/cookies; `AuthGate` refreshes the Dart SDK client over the credentialed browser transport on reload. Reproduce: complete Google sign-in on web, reload, observe state. |
| AUTH-B06 | Medium | Google provider interactive flow has never been executed end-to-end on iOS or web. | **UNVERIFIED (web handshake verified)** | Web: Google redirect from the app verified; account selection/return pending owner. iOS: build runs, waiting for owner account selection. Capture the result once completed. |
| AUTH-B09 | Medium | Existing-account linking/migration not verified for phone-only and email accounts before disabling Clerk legacy methods. | **BLOCKED (audited 2026-12-09)** | Dev-instance audit: 5 users (4 email test accounts + 1 phone-only with no email, social account or password); no Google identities exist yet, so a Google sign-in cannot match the phone-only user automatically. Migration path: user adds the same email first, or the owner links identities in the dashboard; verify the original ID/data/roles afterwards. Legacy methods (email OTP, phone) stay enabled until proven; never delete accounts. Production instance users are unreachable from this checkout. |
| AUTH-B10 | Medium | Apple sign-in support reserved behind `YOUCAN_ENABLE_APPLE_SIGN_IN`; need to ensure provider config matches when enabled for App Store. | **OPEN** | Apple provider must be manually enabled in Clerk dashboard for App Store release; UI already gated by env flag. |
| AUTH-B07 | Medium | Apple sign-in unavailable (provider disabled). | **BLOCKED** | Owner must enable the provider; UI already hides/disables it when absent. |
| AUTH-B08 | Medium | `.env.local` was ignored only by the local `.git/info/exclude`, not the tracked `.gitignore`, so another clone could commit secrets. | **FIXED** | Tracked `.gitignore` now excludes `.env`, `.env.local`, `.env.*.local`. Never commit secret values. |

## Connect / Trainer

| ID | Severity | Defect | Status | Evidence / next action |
| --- | --- | --- | --- | --- |
| CON-B01 | High | Structured availability editor and client slot picker lack an interactive two-account UI run. | **OPEN (IMPLEMENTED, UNVERIFIED)** | API/PostgreSQL tests pass. Run trainer → client booking on iOS Simulator; verify conflict and out-of-window rejection. |
| CON-B02 | High | Invitation, Skin sharing and revocation are verified only at the API layer. | **OPEN** | Full member/trainer UI run needed. |
| CON-B03 | High | Live microphone recording and waveform generation abort on the simulator (`AURemoteIO` timeout); per-format device save unverified. | **OPEN / HARDWARE-BLOCKED** | Fixture audio playback is verified. Retry on a physical iPhone before changing code. |
| CON-B04 | High | Push notification delivery/routing is unverified. | **BLOCKED** | Firebase/APNs credentials + physical device. Opt-in, coalescing and routing code exist. |
| CON-B05 | Medium | WhatsApp delivery and in-app WhatsApp inbox merge. | **BLOCKED / NOT IMPLEMENTED** | OpenWA adapter verified locally; live handset/webhook missing; inbox merge is not implemented. |
| CON-B06 | Medium | Connect messages are server-readable; native E2E encryption is absent. | **NOT IMPLEMENTED** | Product/security decision required before implementation. |
| CON-B07 | Medium | LiveKit physical-device camera/microphone and network transitions unverified. | **OPEN / HARDWARE-BLOCKED** | Simulator call setup/history verified; test on physical devices. |
| CON-B08 | Medium | After first-time profile setup an approved trainer was sent to tab index 3, which is now Schedule instead of Profile (stale index after Schedule was inserted). | **FIXED / AUTOMATED** | `ConnectWorkspace.tabAfterProfile` resolves by actual role: trainer → Profile (4), pending applicant → Profile (3), client → My trainer (0). `test/connect_navigation_test.dart` covers all cases. iOS runtime check pending. |
| CON-B09 | Medium | Connect acceptance drivers still referenced the removed OTP/role-switch UI (`connect-auth-email`, `connect-auth-otp`, `As a trainer`, `Client/Trainer sign-in`), so they could not run under Google-only authentication. | **FIXED / ANALYZED; RUN BLOCKED** | `connect_screenshot_driver.dart` now detects the Google-only welcome, optionally starts OAuth (`YOUCAN_TEST_GOOGLE=1`) and waits for owner completion; `live_connect_driver.dart` checks the current second-login labels. `flutter analyze` clean. Execution needs a Clerk publishable key and owner Google sign-in. |

## Skin & Nutrition

| ID | Severity | Defect | Status | Evidence / next action |
| --- | --- | --- | --- | --- |
| SKIN-B01 | Critical | No original video is approved for members; the video-first library is effectively empty. | **FIXED / RUNTIME-VERIFIED (WEB)** | 94/94 records published in `assets/skin/video_candidates.json` with HTTPS Blob clip + poster URLs and gates open on the owner's explicit written-permission basis (`owner-confirmed written permission 2026-12-09`; independently unverified). `scripts/verify_skin_video_publication.py`: 94 clips HTTP 206 `video/mp4`, 94 posters HTTP 200 `image/jpeg`. V003 played in the public web build. iOS playback not re-run. |
| SKIN-B02 | High | Member playback of a released original is unverified (only fixture + owner-only draft). | **PARTIAL / RUNTIME-VERIFIED (WEB)** | Public V003 clip initialized (readyState 4, 45.7 s) and advanced in the browser. Chapter cues remain candidate sampling anchors; iOS playback and caption/chapter sync against the encoded rendition remain unverified. |
| SKIN-B03 | High | Most recipes lack verified measured portions/edible yield/nutrition basis. | **OPEN** | Only the Greek yogurt bowl is measured. Requires qualified review. |
| SKIN-B04 | High | Reminder permission denial/DST/travel behavior and web private-data migration are unverified. | **OPEN** | Native platform checks pending; web session-only path needs a real browser check. |
| SKIN-B05 | Medium | Reviewed diet-plan adoption UI has no populated evidence. | **OPEN** | No approved plan exists; add test data only in tests, never member catalog. |
| SKIN-B06 | Medium | External accessibility review absent; width/theme/text-scale/RTL coverage is widget-level. | **OPEN** | Run VoiceOver and large-text review on iOS. |
| SKIN-B10 | Medium | The public video-library screen chrome and its 94 lesson records are English-only in every app language. | **OPEN / DOCUMENTED EXEMPTION** | `test/i18n_test.dart` exempts `skin_video_library.dart`, `skin_video_home.dart` and `skin_video_editorial.dart` for the V20 launch, and since V21 also `care_home.dart`, `care_category.dart`, `care_lesson.dart`, `care_style.dart` and `care_widgets.dart`. Translate the chrome and catalog text, then remove the exemption. The explore entry point is localized. |
| SKIN-B12 | Medium | The 420 care videos stream only from the upstream `v1.pinimg.com` CDN; there is no controlled hosting or offline download, so a removed or region-blocked pin cannot play. | **OPEN / RUNTIME-VERIFIED (WEB)** | 420/420 source MP4s answered HTTP 206 `video/mp4` on 2026-12-20; Skin and Hair clips played in the browser with `readyState 4` and advancing `currentTime`. The lesson falls back to the bundled poster with Retry. A controlled media store or download option would close it. |
| SKIN-B13 | Low | The bundled `assets/skin/care_catalogue.json` streams third-party pin media and the thumbnails were extracted from the 2.7.0 APK; rights provenance of the 420 clips is the pins' own and was not independently verified. | **OPEN / OWNER-CONFIRMED BASIS** | Same basis as SKIN-B01: the owner directed the relaunch; this library links the public pins instead of rehosting them. Independent rights review remains external. |
| SKIN-B07 | Medium | Search-result ingredient tiles had a dead tap handler (`TODO`), so ingredient detail could not be opened from search. | **FIXED / AUTOMATED** | `skin_search.dart` now pushes `SkinIngredientScreen`; catalog injection added for tests. Regression: `skin_nutrition_test.dart` → "a search result ingredient opens its reviewed detail". iOS runtime check pending. |
| SKIN-B11 | Low | Loading the 94-record catalogue with `rootBundle.loadString` offloaded UTF-8 decoding to an isolate (payload over the 50 KB threshold), so widget tests under fake async never completed the load and the video home stayed on its spinner. | **FIXED / AUTOMATED** | `SkinVideoCandidate.loadAll` reads the bundle bytes and decodes them inline; `skin_nutrition_test.dart` navigates home → collection → lesson at three widths and the lesson details at 320 px / 2× text. Runtime: the local web build renders the home and lesson in the browser. |

## Deployment / operations

| ID | Severity | Defect | Status | Evidence / next action |
| --- | --- | --- | --- | --- |
| OPS-B01 | High | The production Vercel alias serves a stale deployment; the latest verified V18 commits exist only as Preview deployments. | **FIXED / VERIFIED** | Superseded: on 2026-12-20 `https://youcan2.vercel.app` serves `dpl_BJRjXrGM2MeS2K4AQJwTMy7gqfh3` (production, Ready) built from `main` `cb34d6f`, with the V21 care library verified in the browser. |
| OPS-B02 | Low | `motion_test.dart` → "RollingCounter rolls to the new value" failed once in a full-suite run while a web release build was compiling on the same machine, then passed in isolation and in the next clean full run (1,437 passed). | **OPEN / FLAKY** | Timing-sensitive animation assertion; reproduce under load before changing the test or the widget. |

## Product gaps (not defects, but required and unfinished)

| ID | Item | Status |
| --- | --- | --- |
| GAP-01 | Recipe Studio | **NOT IMPLEMENTED** |
| GAP-02 | Personal Skin Coach | **NOT IMPLEMENTED** (partial setup/routine only) |
| GAP-03 | Premium **editorial imagery** (Photography) across authentication, trainers, Skin & Nutrition, recipes, drinks, ingredients, products and video posters | **PARTIAL** — six Skin category images and generic ingredient art exist; auth, trainer, per-recipe/drink, product and video-poster editorial imagery is missing. This is not a photo-capture feature. See `PRODUCT_REQUIREMENTS.md` §Editorial imagery. |

## Template for new entries

```
| <ID> | <Critical/High/Medium/Low> | <observed behavior vs expected> | <status> | <test/log/screenshot link; exact next action> |
```

Rules: reproduce before fixing; add a regression test; double-verify important fixes (automated + runtime); record the exact commit when closed.
