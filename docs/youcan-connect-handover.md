# YouCan Connect handover — December 8, 2026

See the [current acceptance report](youcan-acceptance.md) for launch instructions, current tests, UI evidence and external blockers.

**V18 override, 2026-12-09:** Public authentication is now Google-only. Earlier OTP instructions/evidence below are historical. Trainers use the same Google identity and apply in Connect → Profile. Existing IDs, approvals and relationships must survive account linking before Clerk legacy methods are disabled. See [Google migration](GOOGLE_AUTH_MIGRATION.md).

YouCan Connect is implemented in the Flutter app and the new PostgreSQL-backed service. The local coaching path passed with a Clerk-authenticated client, an approved trainer, and an outside account. Production readiness remains **PARTIAL**.

| Area | Status | Evidence and limits |
| --- | --- | --- |
| Clerk and access control | **VERIFIED** in development (now root-owned) | The single Clerk session is owned by the application-wide `AuthGate`, not by Connect; Connect consumes it through `YouCanAuthScope`. Development accounts exercised email and phone OTP, session restore and conversation membership enforcement. Trainer approval is server-controlled. Production OTP delivery is **BLOCKED BY EXTERNAL CONFIGURATION**. |
| YouCan Direct | **VERIFIED** in member/trainer UI and at API layer | Two open threads synced text, replies, edits, reactions, pins and receipts with OpenWA stopped. A queued message survived app termination during a Connect service outage and reached both devices after recovery with one database row. API checks verified same-ID retries and outsider denial. |
| Trainer portal and coaching | **PARTIAL** | Simulator evidence covers workout delivery and acceptance, check-in request and response, meal-plan authoring and save, and consultation request and confirmation. API tests cover trainer gating, Skin & Nutrition sharing, appointment conflicts and access revocation. Full invitation UI verification is open. |
| Private attachments | **PARTIAL** | Tests cover upload retry, authorization, image thumbnails, byte ranges, and invalid-file rejection. Real accounts exchanged MP4, M4A and PDF files; the outside account could not read them. The simulator verified native video selection, PDF Quick Look and audio playback with waveform, seek and speed controls. Live voice recording and device save across all formats are open. |
| LiveKit calls | **PARTIAL** | Two iPhone 17 simulators accepted, joined and ended a voice call in the app. The API verified scoped grants, outsider denial and room teardown. Two earlier headless clients received synthetic audio in both directions and video to the trainer. Physical microphone, camera, routing and production-network behavior are **UNVERIFIED**. |
| OpenWA adapter | **VERIFIED** at the gateway/adapter boundary | OpenWA source `8b1ef58337362ff3ff4c9837cd77c234ac14c62d` (0.36.0, MIT) and SDK `@rmyndharis/openwa` 0.16.1. [Operator log](../build/acceptance-openwa-operator.log) covers authenticated readiness, session listing, unpaired status and empty events. Tests verify signed webhook, allowlist and replay deduplication in a separate external-event store. |
| WhatsApp delivery | **BLOCKED** | No authorized paired account and webhook destination were available. Sending, receiving, and delivery receipts on WhatsApp are **UNVERIFIED**. WhatsApp is an operator integration; an in-app WhatsApp inbox and history merge are **NOT IMPLEMENTED**. |
| Push notifications | **BLOCKED** | Opt-in registration, coalescing/muting, opaque FCM payloads, and routing from the notification into Connect are implemented. Live FCM and APNs delivery is **UNVERIFIED** without a configured Firebase project, send credentials, APNs provisioning, and a physical iOS device. |
| Offline fitness, nutrition, and Skin & Nutrition | **VERIFIED** by regression | Full Flutter run: 1,378 passed, 3 skipped, 0 failed. When Clerk is configured, the whole app is behind the root gate (no anonymous entry). A returning user who cannot restore the session may continue offline with local fitness data only; Connect, trainer tools and any server resource stay locked until the session is verified. Local records are bound to one account, and another account cannot view them. Skin & Nutrition has seven independently authored written guides, eight reference articles and three structured ingredient records. |
| iOS simulator | **VERIFIED** for local debug runs | Use the primary navigation to open Connect. The signed simulator build is `build/ios/iphonesimulator/Runner.app`. See the [acceptance report](youcan-acceptance.md) for current screenshots. No Android emulator was run; iOS distribution is **BLOCKED BY HARDWARE OR SIGNING**. |
| Native end-to-end encryption | **NOT IMPLEMENTED** | Native messages are server-readable. |
| Connect in main navigation | **VERIFIED** | Connect is in the primary mobile navigation and desktop sidebar. The member workspace opens on My trainer and includes Connect, Schedule and Profile. The trainer workspace has Today, Clients, Connect, Schedule and Profile. |
| Skin & Nutrition content | **VERIFIED IN ACTUAL MEMBER UI** | The Greek yogurt bowl is the measured and loggable recipe. The citrus infusion is a written guide. No original video, diet template or branded profile has approval for release. |

## Root authentication model

`YouCanApp` builds the whole product inside `AuthGate` (`lib/auth/`). The gate creates the one `ClerkAuthState`, restores it from `SecureClerkPersistor`, and renders a branded welcome screen while signed out. Connect, the trainer workspace, the member app and Skin & Nutrition are therefore never reachable before an account is resolved (except the documented offline continuation for local fitness data).

- **OAuth:** Google and Apple buttons call `ClerkAuthState.ssoSignIn` for the providers actually enabled in the Clerk environment. Native apps use the external browser with the `youcan://auth-callback` redirect (iOS URL type and Android intent filter registered) and complete through `parseDeepLink`. Web uses the current page as the redirect. The Clerk dashboard must allow that redirect and enable the providers.
- **Other factors:** public phone/email/OTP/manual registration are superseded by Google-only. Legacy recovery implementation is not routed publicly and remote methods remain pending the account-linking inventory.
- **Local record ownership:** an existing installation with unowned workouts, nutrition history or settings is asked once whether to associate them with the signed-in account. A different account sees a lock screen instead of those records. Nothing is uploaded silently and nothing is erased without confirmation.
- **Offline:** only after a failed restore with a previously stored session and local records; server-backed surfaces remain locked and no trainer privilege is granted.
- **Sign-out:** available from the Connect profile and from Settings → account row; both detach the device's push registration first and return to the global welcome screen.


## Simulator identities

The driver exercised the existing development client/trainer relationship, plus a separate signed-in account whose inbox remained empty. All three reopened Connect from Home with their existing session and signed out in the app. The [acceptance report](youcan-acceptance.md) links the role-by-role screenshots.

## Latest iPhone 17 evidence

| Journey | Simulator evidence |
| --- | --- |
| Branded Clerk flow | [Welcome](../build/connect-captures/welcome.png), [phone sign-in](../build/connect-captures/phone-sign-in.png), [phone OTP](../build/connect-captures/phone-otp.png), [profile setup after verification](../build/connect-captures/phone-signed-in.png), [trainer application pending](../build/connect-captures/trainer-approval-pending.png), [auth recording](../build/connect-captures/client-auth-interaction.mov). |
| Client and trainer portals | [Personal trainer](../build/connect-captures/client-personal-trainer.png), [client coaching overview](../build/connect-captures/client-coaching-overview.png), [Trainer Today](../build/connect-captures/trainer-today.png), [Clients](../build/connect-captures/trainer-clients.png), [trainer client workspace](../build/connect-captures/trainer-client-workspace.png). |
| Two-way messaging | [Client recording](../build/connect-captures/final-direct-client.mov), [trainer recording](../build/connect-captures/final-direct-trainer.mov), [edited reply, reaction and read receipt](../build/connect-captures/two-way-trainer.png), [shared pin](../build/connect-captures/pinned-message-client.png). The threads stayed open without manual refresh while the OpenWA acceptance container was stopped. |
| Outbox recovery | [Queued before restart](../build/connect-captures/client-offline-queued.png), [still queued after restart](../build/connect-captures/client-outbox-after-restart.png), [trainer received](../build/connect-captures/trainer-outbox-recovered.png) and [client read receipt](../build/connect-captures/client-outbox-recovered.png). [Database and driver log](../build/acceptance-outbox-current.log). |
| Coaching | [Workout prescription](../build/connect-captures/trainer-workout-preview.png) → [client acceptance](../build/connect-captures/client-workout-accepted.png); [trainer meal plan](../build/connect-captures/trainer-nutrition-preview.png) → [client save](../build/connect-captures/client-nutrition-saved.png); [client check-in response](../build/connect-captures/client-check-in-sent.png); [consultation request](../build/connect-captures/client-consultation-requested.png). |
| Call and schedule | [Trainer Schedule](../build/connect-captures/trainer-schedule.png), [trainer confirmation](../build/connect-captures/trainer-in-window-confirmed.png), [client in the appointment video room](../build/connect-captures/client-consultation-connected.png), [trainer in the same room](../build/connect-captures/trainer-consultation-connected.png) and [trainer call history](../build/connect-captures/trainer-call-history.png). Camera and microphone stayed off. |
| Form review | [Client upload](../build/connect-captures/client-form-video-sent.png), [trainer timestamp and exercise reference](../build/connect-captures/trainer-form-with-reference.png), [client annotation seek](../build/connect-captures/client-form-seek.png) and [fullscreen](../build/connect-captures/client-form-fullscreen.png). |
| Received documents and audio | [Native PDF preview](../build/connect-captures/client-pdf-quicklook.png), [waveform playback](../build/connect-captures/client-voice-waveform-playing.png) and [seek and 1.5× control](../build/connect-captures/client-voice-waveform-seek.png). The audio was a synthetic fixture because the simulator recorder aborted during audio-input initialization. |

The simulator caught a production-code defect in the workout send path: YouCan catalog IDs are case-sensitive and can contain uppercase letters. After correcting schema validation, retrying the queued assignment delivered it and the client accepted it. Existing local workout and Nutrition APIs are used to save the accepted plans.

## Reproduce and operate

- [Service setup and provider configuration](../connect-server/README.md)
- [OpenWA owner setup and delivery verification](../connect-server/README.md#openwa-owner-setup)
- [Backend integration test](../connect-server/test/connect.test.ts)
- [Flutter outbox regression](../test/connect_outbox_test.dart)
- [iOS simulator screenshot driver](../integration_test/connect_screenshot_driver.dart)
- [Two-simulator capture driver](../integration_test/connect_capture_driver.dart)

Development acceptance counts: 3/3 required identity roles exercised, 3/3 headless audio/video directions tested successfully, and 0/2 optional external delivery channels verified (WhatsApp and FCM/APNs).

The iOS build uses CocoaPods with LiveKit Flutter 2.12.0 and `app_settings` 7.0.0 for compatible native packages. The simulator build includes Xcode's simulated Keychain entitlement.

## Owner release setup

- **Clerk:** Configure Google on the existing authorized Clerk application and verify account linking before disabling legacy factors. Build with the environment's public `CLERK_PUBLISHABLE_KEY` and live HTTPS `YOUCAN_CONNECT_URL`; configure matching server-side issuer/JWKS credentials. Preserve existing IDs, relationships and approvals. Verify the Google-only acceptance matrix using the release build.
- **iOS and push:** In Apple Developer and Xcode, configure the distribution team, `com.youcan.app` App ID, capabilities and distribution profile. For push, provision APNs for the Firebase iOS app and use `RunnerPush.entitlements` with a matching profile. [Service and build variables](../connect-server/README.md#optional-providers) cover the remaining Firebase and LiveKit configuration. Test push and camera/microphone on physical iPhones.
- **WhatsApp:** Pair a consented WhatsApp handset and configure the separate webhook using the [OpenWA owner steps](../connect-server/README.md#openwa-owner-setup).
