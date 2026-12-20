# AGENTS.md — YouCan persistent instructions

These instructions apply to every coding agent and model working on YouCan, regardless of vendor or conversation history. Read them before touching code.

## Repository authorization

- Authorized repository: **`lokesh12dev/youcan2` only**. Local checkout: `/Users/m.lokesh/newyoucan1/YouCan`.
- **Never modify `youcan` or `youcan1`** or any other repository. `OpenWA` is a separate upstream gateway project; touch it only when a Connect/WhatsApp task explicitly requires it.
- Work on the existing implementation branch (`codex/skin-video-library-local-review`, PR #1) unless the owner says otherwise. Never force-push.

## Mandatory startup

1. Read this file.
2. Read `docs/PROJECT_STATE.md`.
3. Read `docs/AGENT_HANDOVER.md`.
4. Read the relevant part of `docs/PRODUCT_REQUIREMENTS.md` and the linked detailed report.
5. Check `git status`, `git branch`, `git log -1` and the remote checkpoint.
6. Continue the highest-priority unfinished task. Do not restart the project, repeat completed investigations, or trust a previous model's memory over the files and evidence.

## Product and architecture

- Keep the existing **Flutter/Dart** architecture. Do not rewrite or restructure the app. See `docs/ARCHITECTURE.md`.
- **Clerk authentication is mandatory at the application root** (`AuthGate` in `lib/auth/youcan_auth.dart`). No anonymous entry when Clerk is configured. Connect and every server-backed surface consume the one shared identity via `YouCanAuthScope`; never create a second auth state.
- **V18 owner override: Google-only public authentication.** One “Continue with Google” button serves new and returning members and trainers. No public phone/SMS, email/OTP, country selector, password or separate manual registration. This supersedes earlier OTP requirements. Keep Application A and existing Clerk IDs, data, roles and relationships. Before disabling legacy methods in Clerk, verify account linking/migration for existing users; never delete accounts. See `docs/GOOGLE_AUTH_MIGRATION.md`.
- Native Google uses Clerk (`ssoSignIn`) and `youcan://auth-callback`; web needs a supported browser integration and reload persistence. Removing OTP does not resolve the redirect loop. Apple support is reserved behind `YOUCAN_ENABLE_APPLE_SIGN_IN` for an owner-approved App Store release; do not enable paid services.
- **Trainer and Connect**: preserve and complete the documented requirements in `docs/youcan-connect-handover.md` and `docs/PRODUCT_REQUIREMENTS.md` (member/trainer portals, messaging, coaching, consultations, structured availability, attachments, calls, push, WhatsApp gateway, access control, account deletion).
- **Skin & Nutrition is video-first**: preserve the video library, guided lessons, chapter-synced player, recipe/portion logging, plans, products, routine and privacy model. Content is approval-gated; never publish unreviewed media or claims. See `docs/skin-nutrition/` and the authoritative owner specification `docs/specifications/WELLNESS_PRODUCT_SPEC.md` (V19: real local playback on port 8651, individual lessons, Recipe Studio, Personal Skin Coach, category interfaces, isolated Trainer demo).
- **Recipe Studio** and **Personal Skin Coach** are required product surfaces specified in `docs/specifications/WELLNESS_PRODUCT_SPEC.md`. Do not claim them complete until implemented and runtime-verified.
- **Design system**: bundled **Inter** variable font, graphite/warm-peach palette, premium responsive layout. Use `AppTheme`/`AppColors`; do not introduce a competing style.
- **Editorial imagery (Photography)** is a required premium visual layer across authentication, trainers, Skin & Nutrition, recipes, drinks, ingredients, products and video posters. It is not merely photo capture. Use owner-approved licensed assets with graceful fallbacks.

## Platforms and testing

- Interactive native testing uses **Xcode and the iOS Simulator**. **Never use an Android emulator.** Android builds may be compiled but are not an interactive acceptance target.
- Web builds are for Vercel deployment and browser checks. Use `localhost`, not `127.0.0.1`, for Clerk on web.
- **Mandatory runtime verification**: a feature is not complete from compilation or unit tests alone when it has a user journey. Exercise it in the actual UI or document exactly why it is blocked.
- **Double verification for important bug fixes**: (1) an automated regression test that fails before and passes after, and (2) an independent runtime or log-level check. Record both in the bug register.

## Preservation, security and privacy

- Inspect `git status` before editing. Never discard, overwrite or revert uncommitted owner/agent work. If the tree is dirty, understand the changes first and preserve them.
- Multiple agents/models may share this checkout concurrently. Prefer **one primary implementation agent per checkout**; for parallel work use **isolated Git worktrees** with a designated integration owner. Never let two agents edit the same file concurrently. Stage only files you changed (`git add <paths>`), never `git add -A` while another session is active, and never commit or revert someone else's uncommitted work.
- Do not commit secrets, tokens, keys, private user data, `.env.local`, or unredacted logs. Keep production credentials in the deployment environment.
- Server resources are authorized by the Connect API, never by a hidden route or client-side check.
- Skin/Nutrition private data stays local or in the account's own server data; respect the web session-only rules and the scoped wipe/export paths.
- Report privacy or access-control regressions immediately.

## Verification commands

Run from `YouCan/`:

```sh
flutter analyze --no-pub
flutter test --no-pub test/auth_gate_test.dart test/oauth_callbacks_test.dart
flutter test --no-pub                     # full suite; log under build/
flutter build web --release --no-pub --no-web-resources-cdn
```

Connect backend: see `connect-server/README.md`; run its type check and PostgreSQL integration tests when changing server code. iOS: `flutter devices`, then `flutter run -d <SIMULATOR_ID>` with the required `--dart-define`s.

## Delivery procedure

- Commit coherent changes with an accurate message; never claim verification you did not run.
- Push to the authorized branch, update PR #1, and verify the files exist on GitHub. No force-push.
- Deployment is Vercel (`youcan2.vercel.app`) via `scripts/build-vercel.sh`; production environment variables live in Vercel, not the repo. Confirm a deployment only from the Vercel/GitHub result or the live site.
- After every meaningful milestone, update `docs/PROJECT_STATE.md`, `docs/BUG_REGISTER.md` and `docs/AGENT_HANDOVER.md` with actual changes, evidence, remaining defects and the exact next action.

## Time and credit discipline

- Inspect first; do not rebuild, re-run expensive suites or regenerate evidence that already exists and is still valid.
- Prefer the smallest sufficient build/test for the change, then the full suite before delivery.
- Stop repeating an investigation that is already recorded. If evidence is stale, say so and re-run only the affected part.

## Honesty rule

- **Never fabricate completion reports.** Every status must be backed by a command result, a log, a screenshot, a test name or a linked report.
- Mark unverified work as unverified and blocked work as blocked. An unverified feature is never "done".
- Do not silently drop an unfinished requirement; record it in `docs/PROJECT_STATE.md` or `docs/BUG_REGISTER.md`.

## Requirement provenance

The V12–V18 prompt series is not fully archived in this repository. Owner-supplied specification text is preserved verbatim in `docs/specifications/` (currently partial: V12–V17 not supplied), with consolidated status in `docs/PRODUCT_REQUIREMENTS.md` and the existing detailed reports. Do not reconstruct missing requirements from memory; ask the owner and record the gap.
