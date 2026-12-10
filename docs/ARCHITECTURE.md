# YouCan architecture

Last updated: 2026-12-09. This describes the existing structure; do not restructure it without an owner decision.

## System overview

```
Flutter app (iOS, Android, web, watch)
  ├─ root Clerk AuthGate → shared identity for every signed-in surface
  ├─ offline fitness / nutrition / Skin & Nutrition (local stores)
  └─ Connect client ──HTTP/WebSocket──► connect-server (Node/TypeScript, PostgreSQL)
                                            └─ optional OpenWA gateway (WhatsApp)
Vercel: Flutter web static build (scripts/build-vercel.sh → build/web)
```

## Flutter application

- Entry point: `lib/main.dart` initializes stores, media, alarms, routines, reminders and background services, then runs `YouCanApp`.
- Root widget: `lib/app/youcan_app.dart` builds `MaterialApp`, the root `Navigator`, theme/locale handling, push routing and the `AuthGate`.
- Shell/navigation: `lib/app/app_shell.dart` (mobile), `lib/app/desktop.dart` (wide layout).
- State: `lib/state/` uses plain Dart state objects (`fit`, `nutrition`, `skin`, `workout`, routines, settings, …) persisted through `lib/services/local_store.dart` and `shared_preferences`/secure storage. There is no external state-management package.
- Themes: `lib/theme/app_theme.dart`, `lib/theme/app_colors.dart`; Inter 4.1 variable font is bundled in `assets/fonts`.
- Localization: `lib/l10n/` with generated `AppLocalizations`; new UI text goes through the localization architecture.
- Fitness features: `lib/screens/`, `lib/services/`, `lib/models/`, `lib/catalog/` (exercise catalog, body maps, programs), `lib/wear/` (watch app and sync).
- Media: `lib/services/media_store.dart`, `lib/widgets/photo_source_sheet.dart`, `lib/widgets/photo_crop.dart`, `lib/screens/session_photos.dart`.

## Authentication

- `lib/auth/youcan_auth.dart`: `AuthGate`, the single `ClerkAuthState`, `YouCanAuthScope`, session restore, OAuth deep-link completion, offline fallback and signed-in/out screens.
- `lib/auth/oauth_callbacks.dart`: serializes OAuth callbacks so a cold-start and warm-intent copy of the same URL is exchanged once; callback URLs are never logged.
- `lib/auth/session_validity.dart`: detects session expiry/revocation without restarting the beta SDK's racing client-refresh timer.
- `lib/auth/auth_welcome.dart`: Google-only public welcome; Apple reserved behind an explicit build flag for an owner-approved iOS release.
- `lib/auth/auth_code_screen.dart`: legacy recovery code retained during account migration; not reachable from the public gate or app routes.
- `lib/auth/account_actions.dart`: sign-out and account deletion.
- `lib/auth/web_redirect*.dart`, `http_client*.dart`: platform-specific web redirect and browser-safe HTTP transport.
- Clerk is configured with `--dart-define=CLERK_PUBLISHABLE_KEY=…`. Native redirect: `youcan://auth-callback`; web redirect: current page URL. Connect never creates its own auth state.

## Connect client

`lib/connect/` contains the API/session layer (`connect_api.dart`, `connect_session.dart`), workspace UI (`connect_workspace.dart`, `connect_entry.dart`), messaging and outbox (`connect_thread.dart`), coaching (`connect_coaching.dart`), availability/scheduling (`connect_availability.dart`, `connect_schedule.dart`), calls/media (`connect_media.dart`), Skin sharing (`connect_skin.dart`) and push (`connect_push.dart`). Server-backed features require the shared Clerk session and server-side authorization.

## Connect server

`connect-server/` is a Node/TypeScript service with PostgreSQL migrations (`connect-server/sql`), route modules for messages, coaching, availability, appointments, calls, attachments, push, OpenWA, account deletion/retention and realtime WebSocket notices. It verifies Clerk tokens server-side. Optional providers: Firebase push, LiveKit, OpenWA/WhatsApp. See `connect-server/README.md`.

## Skin & Nutrition

Lives under `lib/screens/nutrition/` (`skin_hub`, `skin_explore`, `skin_category`, `skin_lesson`, `skin_player`, `skin_plan`, `skin_library`, `skin_routine`, `skin_saved`, `skin_setup`, `skin_search`, video library), with catalog/release gating in `lib/catalog/skin_release.dart`, `lib/services/skin_catalog.dart`, models in `lib/models/skin_nutrition.dart`, state in `lib/state/skin_state.dart` and reminders in `lib/services/skin_reminder.dart`. Member surfaces only read approved release records; private data is local/session-scoped on web.

## Platforms and deployment

- iOS is the interactive acceptance platform (Xcode + iOS Simulator, signed simulator build with Keychain entitlement). No Android emulator.
- Android and wear targets remain buildable.
- Web: Vercel project `youcan2`, live at `youcan2.vercel.app`, built by `scripts/build-vercel.sh` with a pinned Flutter revision. Environment variables are supplied by Vercel (`CLERK_PUBLISHABLE_KEY`, `YOUCAN_CONNECT_URL`, legal URLs, `YOUCAN_SKIN_VIDEO_BASE`).

## Testing architecture

- `test/` widget/unit/integration-style Flutter tests (126 test files at this checkpoint), including `auth_gate_test.dart`, `oauth_callbacks_test.dart`, Connect outbox and Skin suites.
- `integration_test/` on-device simulator drivers (live auth, session, Connect, screenshots/captures).
- `connect-server/test/` PostgreSQL-backed API integration tests.
- Acceptance evidence and logs live under `build/` (ignored by Git) and are summarized in `docs/youcan-acceptance.md`.

## Extension points

- New Skin content: add release records in `lib/catalog/skin_release.dart` only after approval; never bypass the release gate.
- New Connect endpoints: add route module, migration, authorization check and integration test.
- New auth providers: configure in Clerk first, then rely on `ClerkAuthState.ssoSignIn`; do not add a second auth system.
