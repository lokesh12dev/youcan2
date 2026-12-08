# YouCan acceptance — December 8, 2026

**Local acceptance is partial.** Skin & Nutrition's member catalog, personal checklist and recipe diary workflow have app evidence. Connect passed native messaging with Clerk development accounts and OpenWA stopped. Production authentication, delivery and physical-device checks remain open.

## Launch

From `YouCan/`, run `python3 -m http.server 8646 --bind 127.0.0.1 --directory build/web-acceptance` if the preview is not already running. Open [Skin & Nutrition](http://127.0.0.1:8646/#/skin-nutrition). Web checklist and bookmark activity is session-only. Enable **Nutrition** in Preferences for the serving-to-diary path.

For iOS, select a booted simulator using `flutter devices`. Open **Skin & Nutrition** from Home or Nutrition and **Connect** from the primary navigation. For local Connect, follow the [service setup](../connect-server/README.md), set `SIMULATOR_ID` and your development `CLERK_PUBLISHABLE_KEY`, then launch from `YouCan/`:

```sh
flutter run -d "$SIMULATOR_ID" \
  --dart-define=CLERK_PUBLISHABLE_KEY="$CLERK_PUBLISHABLE_KEY" \
  --dart-define=YOUCAN_CONNECT_URL=http://127.0.0.1:4175
```

Leave simulator signing enabled for the Keychain entitlement. No Android emulator was used.

## Journey evidence

| Acceptance item | Status | Evidence |
| --- | --- | --- |
| Existing workout, nutrition and scanner regression | **VERIFIED WITH FIXTURE** | The Flutter suite ran the existing workout, diary and scanner tests. Physical camera verification is **BLOCKED BY HARDWARE OR SIGNING**. |
| Home → Explore → categories → article → back | **VERIFIED IN ACTUAL MEMBER UI** | All eight collections opened on iPhone 17. [Explore](../build/acceptance-evidence/ios-skin/iphone17-skin-rebuild-explore.png), [article](../build/acceptance-evidence/ios-skin/iphone17-skin-rebuild-article.png), [Food Recipes](../build/acceptance-evidence/web/food-recipes.jpg). |
| Assessment, personal AM/PM checklist, completion and Undo | **VERIFIED IN ACTUAL MEMBER UI** | [Assessment](../build/acceptance-evidence/web/assessment.jpg), [preview](../build/acceptance-evidence/web/routine-preview.jpg), [saved checklist](../build/acceptance-evidence/web/saved-routine.jpg). The simulator also verified completing and undoing a personal step. |
| Serving scale → Nutrition diary → View log → Undo | **VERIFIED IN ACTUAL MEMBER UI** | iPhone 17: **307 g** at 1×, [**614 g / 760 kcal** at 2×](../build/acceptance-evidence/ios-skin/iphone17-recipe-scaled.png), [one new diary entry](../build/acceptance-evidence/ios-skin/iphone17-diary-entry.png), removed by Undo. The green tea infusion remains readable; only the measured bowl supports logging. |
| Ingredient graph and product education | **VERIFIED IN ACTUAL MEMBER UI** | Three FoodLibrary-linked ingredient records; cleanser, moisturizer, sunscreen and sheet-mask label education. No branded profiles asserted. |
| Adoptable Diet Plans, branded profiles, DIY topical protocols and original member videos | **BLOCKED BY CONTENT APPROVAL** | Eight reference articles and seven independently authored written guides are visible across the collections. Published plan templates, brand-specific profiles and original member videos: **0**. A diet-plan candidate is below. |
| Private editorial review | **BLOCKED BY CONTENT APPROVAL** for publication | Owner-only local page: 94 unique source records with evidence notes and candidate chapters. Chromium verified playback, chapter seeking, visible notes and category filtering. V052 is the only source clip with a lesson draft. The member player ran separately with an exercise-video fixture: **VERIFIED WITH FIXTURE**. The [bundle audit](../build/acceptance-evidence/bundle-audit.json) found zero held-clip matches in both iOS and web. |
| Client Connect access and native messaging | **VERIFIED IN ACTUAL MEMBER UI** | iPhone 17: primary navigation, [personal trainer workspace](../build/acceptance-evidence/ios-connect/iphone17-client-workspace.png), Home → reopen with the existing Clerk session, and [native send](../build/acceptance-evidence/ios-connect/iphone17-client-thread.png) with OpenWA stopped. Earlier development testing exercised email OTP. Production email/SMS behavior is **BLOCKED BY EXTERNAL CONFIGURATION**. |
| Trainer access and native messaging | **VERIFIED IN ACTUAL TRAINER UI** | Approved Clerk development email OTP, session restore on reopening and [Clients workspace](../build/acceptance-evidence/ios-connect/iphone17-trainer-clients.png). The same native test message appeared in the [trainer thread](../build/acceptance-evidence/ios-connect/iphone17-trainer-thread.png) with OpenWA stopped. |
| Unapproved account isolation | **VERIFIED IN ACTUAL MEMBER UI** | A third Clerk account could sign in, but had an [empty inbox](../build/acceptance-evidence/ios-connect/iphone17-outsider-inbox.png) and no trainer workspace. Membership denial was also exercised at the API. |
| Replies, edits, reactions, pinning and read receipts | **VERIFIED ON TWO IOS SIMULATORS** | [Client recording](../build/connect-captures/final-direct-client.mov), [trainer recording](../build/connect-captures/final-direct-trainer.mov), [shared pin](../build/connect-captures/pinned-message-client.png). Both threads stayed open; text, reply and edit rendered across devices in 337 ms, 226 ms and 215 ms on this local run. The OpenWA acceptance container was stopped; [driver log](../build/acceptance-direct-current.log). |
| Branded authentication and professional workspaces | **VERIFIED IN DEVELOPMENT UI** | [Welcome](../build/connect-captures/welcome.png), [phone identifier](../build/connect-captures/phone-sign-in.png), [OTP](../build/connect-captures/phone-otp.png), [trainer email registration](../build/connect-captures/trainer-registration-otp.png), [application awaiting review](../build/connect-captures/trainer-approval-pending.png), [approved Trainer Today](../build/connect-captures/trainer-today.png) and [Personal trainer](../build/connect-captures/client-personal-trainer.png). Both development sessions survived installation over the existing apps. [Auth recording](../build/connect-captures/client-auth-interaction.mov). |
| Coaching check-in | **VERIFIED IN ACTUAL TRAINER UI** and **VERIFIED IN ACTUAL MEMBER UI** | Trainer sent a [structured check-in](../build/acceptance-evidence/ios-connect/iphone17-trainer-check-in.png); the member submitted an answer after the prompt layout fix, and the [response appeared as sent](../build/acceptance-evidence/ios-connect/iphone17-client-check-in-response.png). |
| Workout assignment and acceptance | **VERIFIED IN ACTUAL TRAINER UI** and **VERIFIED IN ACTUAL MEMBER UI** | The trainer's [assignment](../build/connect-captures/trainer-workout-delivered.png) appeared in the client thread and the [client accepted](../build/connect-captures/client-workout-accepted.png). |
| Meal plan authoring and save | **VERIFIED IN ACTUAL TRAINER UI** and **VERIFIED IN ACTUAL MEMBER UI** | The trainer [previewed a FoodLibrary-based plan](../build/connect-captures/trainer-nutrition-preview.png); the member [accepted and saved it](../build/connect-captures/client-nutrition-saved.png). This was a private test plan, separate from public Skin & Nutrition content. |
| Consultation request, confirmation and join | **VERIFIED ON TWO IOS SIMULATORS** | The member [requested a consultation](../build/connect-captures/client-in-window-requested.png), the trainer [confirmed it](../build/connect-captures/trainer-in-window-confirmed.png), and both [client](../build/connect-captures/client-consultation-connected.png) and [trainer](../build/connect-captures/trainer-consultation-connected.png) joined its video room in the allowed window. Camera and microphone stayed off. Conflict and out-of-window rejection were verified at the API. |
| Invitations, Skin & Nutrition sharing, and revocation | **VERIFIED AT API LAYER ONLY** | The API covered membership and access changes, sharing, and receipt behavior. |
| Exercise form review | **VERIFIED ON TWO IOS SIMULATORS WITH A VIDEO FIXTURE** | Client [selected a video from Photos](../build/connect-captures/client-native-video-current.png), [previewed](../build/connect-captures/client-form-upload-preview.png) and [sent it](../build/connect-captures/client-form-video-sent.png). Trainer [annotated at 1 second and attached a catalog demonstration](../build/connect-captures/trainer-form-with-reference.png). The client tapped the [annotation](../build/connect-captures/client-form-review.png) and opened the original [at 00:01](../build/connect-captures/client-form-seek.png), then [fullscreen](../build/connect-captures/client-form-fullscreen.png). |
| Private attachment transfer and access | **VERIFIED AT API LAYER ONLY** | Earlier real Clerk sessions exchanged byte-identical MP4, M4A and PDF payloads; outsider reads returned 404. Fixture tests cover range, thumbnail, invalid file and retry. |
| Media picker, voice capture, playback and device save | **PARTIALLY VERIFIED IN IOS SIMULATOR** | Native video selection, preview, upload, receiving and fullscreen playback were exercised through form review. iOS displayed the [microphone prompt](../build/connect-captures/trainer-recording-current.png); the simulator's `AURemoteIO` initialization timed out and aborted the recorder process after permission was granted. Voice recording, recorded waveform and physical microphone/camera behavior are unverified. |
| LiveKit audio/video | **VERIFIED IN IOS SIMULATOR** for voice call setup | [Incoming request](../build/connect-captures/client-incoming-call.png), [client connected](../build/connect-captures/client-livekit-connected.png), [trainer connected](../build/connect-captures/trainer-livekit-connected.png), [ended call history](../build/connect-captures/client-call-history.png). An earlier headless run used scoped grants with synthetic audio both ways and video to the trainer. Physical camera/microphone, mobile network transitions and production routing remain unverified. |
| OpenWA adapter and WhatsApp | **VERIFIED FOR LOCAL OPERATOR ACCESS**; live delivery **BLOCKED BY EXTERNAL CONFIGURATION** | [Operator log](../build/acceptance-openwa-operator.log): ready, authenticated, session created/listed, status `created`, empty events. Tests cover signed webhook, allowlist and replay deduplication. Native messages work without the gateway. [Owner setup](../connect-server/README.md#openwa-owner-setup) requires an authorized handset and webhook destination. |
| Push and live iOS release | **BLOCKED BY EXTERNAL CONFIGURATION** for push; **BLOCKED BY HARDWARE OR SIGNING** for distribution | Firebase send credentials, APNs/device tests and production signing are unavailable. `security find-identity` found zero valid signing identities. |

## Defects fixed and verification

- Restored three real collection → lesson → back widget tests and the skip-assessment test. Skipping now offers a personal checklist even when the release catalog contains recommended steps.
- Replaced nonexistent FoodLibrary IDs and optional amounts in the bowl with seven exact edible ingredient weights. Added the real-catalog scale regression and accessible portion controls. Kept the confirmation visible and improved macro contrast. Removed the infusion's unsubstantiated finished yield and unsupported claims from written guides.
- Separated reference labels from a guide's source link and removed contradictory empty-gallery messages when articles are visible.
- Fixed narrow primary navigation sizing and separated the mobile Connect workspace navigation from the app's floating bar. Connect now waits for secure session restoration before displaying sign-in controls and preserves the Clerk session across workspace visits.
- Initialized the iOS widget App Group before reading queued nutrition-widget data. Fixed compile errors in the Connect reply preview and workout import. Imported workouts retain both the per-exercise cue and the coach's instructions.
- Corrected workout-send validation for case-sensitive exercise IDs and omitted an unset upper rep bound from the payload. The retried assignment reached the member and was accepted.
- Moved coaching check-in questions above their response fields so long prompts remain readable on smaller screens.

**Tests:** [Flutter full run](../build/acceptance-flutter-current.log): **1,364 passed, 3 skipped because optional fixtures are absent, 0 failed**. A focused rerun passed **42 tests** after the workout import fix. Connect static analysis, the Skin & Nutrition web release build, the current Connect iOS simulator build, and [Connect type checking and PostgreSQL integration](../build/acceptance-connect-api-current.log) passed. The backend integration run measured **15.8 ms** from send through WebSocket notice and catch-up on loopback; this is separate from simulator render timing.

## Release scores

Scores reflect observed acceptance coverage, with 10 requiring the relevant release checks.

| Area | /10 | Limiting evidence |
| --- | ---: | --- |
| Existing workout, nutrition, diary and scanner | 8 | Full Flutter regression; physical scanner/camera not rechecked. |
| Skin & Nutrition browsing and checklist | 8 | Browser and simulator journeys; no external accessibility review. |
| Skin & Nutrition editorial depth | 6 | Seven written guides, eight articles and three structured ingredients; plan, media and product gates pending. |
| Native Connect and access control | 8 | Real member/trainer development UI and API; production provider verification pending. |
| Training and structured coaching | 8 | Workout assignment, check-in, meal-plan save, timestamped form review and consultation confirmation have app evidence. Invitations still need a full UI run; availability is shown as trainer-entered profile text. |
| Private media, voice and calls | 6 | Two open iOS simulators joined and ended a voice call; physical-device media and call quality pending. |
| External delivery and release operations | 4 | Pinned OpenWA gateway and operator CLI exercised; live WhatsApp, push and signing pending. |

### Unpublished candidate: two breakfast templates

**BLOCKED BY CONTENT APPROVAL.** Editorial candidate for a general adult breakfast rotation; no calorie target or full-day plan. Day A: 40 g dry rolled oats (`a:oats`), 150 g plain yogurt (`a:plain-yogurt`), 120 g edible banana (`a:banana`). Day B: 170 g plain Greek yogurt (`a:greek-yogurt`), 40 g strawberries, 30 g blueberries, 30 g raspberries and 12 g chia seeds from the same FoodLibrary records used in the released bowl. Both contain milk; check oat cross-contact on the actual package. Before member adoption, a qualified reviewer must approve eligibility, actual quantities, substitutions, allergen handling and nutrition basis. No `ReviewedPlan` was released from this draft.

**Checkpoint:** `/Users/m.lokesh/newyoucan1/YouCan`, working tree based on `340dad7279a497eacf3158530e9c55fa940e9497`. Screenshots are under `build/acceptance-evidence/` and `build/connect-captures/`; logs are under `build/acceptance-*.log`. The editorial page is stored owner-only outside the app tree. No release or Git commit was made.
