# YouCan product requirements

Last updated: 2026-12-09. Statuses describe verified evidence at this checkpoint, not intentions.

## Provenance and precedence

The V12–V18 requirement prompts were delivered in past conversations and are **not archived in this repository**. This document preserves the applicable requirements from the existing project reports plus the V18 instruction set, without inventing details that cannot be traced. Authoritative detail lives in:

- `docs/specifications/` (owner-supplied V12–V18 text, verbatim; currently partial)
- `docs/youcan-acceptance.md` (acceptance, evidence, blockers, scores)
- `docs/youcan-connect-handover.md` (Connect/Trainer detail)
- `docs/youcan-account-deletion.md` (deletion/retention)
- `docs/skin-nutrition/` (Skin & Nutrition implementation, traceability, mistakes, publication)

If the owner supplies missing V12–V18 prompt text, store it verbatim in `docs/specifications/` and link it here. Never mark a requirement complete merely because it is absent from this summary.

Status legend: **PLANNED** (specified, no code) · **IMPLEMENTED** (code exists, no test/runtime proof) · **AUTOMATED-TEST VERIFIED** · **RUNTIME-VERIFIED** (actual UI/device evidence) · **PARTIAL** · **NOT IMPLEMENTED** · **BLOCKED** (external dependency).

## Authentication and identity

**Mandatory V18 owner override (2026-12-09):** Google-only public authentication. One button handles new/returning users and trainer identity. Remove phone/SMS/country selection, email/OTP, passwords and manual registration from the public experience. Existing IDs/data/roles/relationships must survive; verify linking before disabling legacy methods in the existing Clerk instance. Google must not require extra phone/password/profile fields. Preserve an owner-approved Apple alternative for future iOS distribution without enabling paid services. See [migration and acceptance matrix](GOOGLE_AUTH_MIGRATION.md). Earlier OTP requirements and OTP screenshots are historical evidence, not current acceptance.

| ID | Requirement | Status | Evidence / limit |
| --- | --- | --- | --- |
| AUTH-01 | Clerk authentication is mandatory at the application root; no anonymous dashboard when configured. | **VERIFIED** (tests + simulator) | `AuthGate`, `YouCanAuthScope`; release without config refuses entry. |
| AUTH-02 | One shared identity for app, Connect and Trainer surfaces; no second auth system. | **VERIFIED** | `lib/connect/connect_auth.dart` removed; Connect consumes the root scope. |
| AUTH-03 | Secure session restore before any protected UI; distinct restoring/slow/failure/offline states. | **VERIFIED** (iOS simulator) | `SecureClerkPersistor`, `auth_gate_test.dart`. |
| AUTH-04 | One Google button for new/returning members and trainers; no manual registration. | **IMPLEMENTED; LIVE AUTH UNVERIFIED** | Google-only welcome; trainer application remains in Connect → Profile under the same identity. |
| AUTH-05 | Apple sign-in where the provider is enabled. | **BLOCKED** | Disabled in the current Clerk development instance. |
| AUTH-06 | No public phone/email/OTP/password/country-selector authentication. | **AUTOMATED VERIFICATION PASSING** | Root welcome and pending states no longer mount legacy forms or Clerk's generic authentication widget. Clerk legacy-method disablement is pending safe migration. |
| AUTH-07 | Native OAuth callback (`youcan://auth-callback`) completes exactly once and activates the created session. | **IMPLEMENTED, AUTOMATED VERIFICATION PASSING**; interactive Google return unverified | `OAuthCallbacks`, `reconcileSession`; `auth_gate_test.dart` covers cold-start/warm duplicates, sign-out invalidation, SDK error. |
| AUTH-08 | Web OAuth uses the page URL; web auth must work in a real browser. | **BLOCKED / PARTIAL** | Web build renders the real Clerk environment; full sign-in is blocked by Clerk's development browser check (`dev_browser_unauthenticated`). Use `localhost`, not `127.0.0.1`. |
| AUTH-09 | Session expiry/revocation closes protected routes and never revives a session after sign-out. | **VERIFIED** (unit/widget) | `SessionValidity`; tests cover expiry, 401, terminal error codes, old-session rejection. |
| AUTH-10 | Local records are bound to one account; adoption of unowned history is explicit; another account is blocked. | **VERIFIED** | `local_data_owner_test.dart`, `auth_gate_test.dart`. |
| AUTH-11 | Sign-out and account deletion work from Settings and Connect profile, with push detach. | **VERIFIED** in development | Clerk identity deletion requires live instance; policy retention needs owner approval. |
| AUTH-12 | Production Clerk instance, domain, providers and real delivery are configured. | **BLOCKED** by owner/external configuration | Vercel env state cannot be confirmed from the repo. |

## Trainer and Connect

| ID | Requirement | Status | Evidence / limit |
| --- | --- | --- | --- |
| CON-01 | Member and Trainer workspaces with server-role gating and approval/revocation states. | **VERIFIED** in development UI | `docs/youcan-connect-handover.md`. |
| CON-02 | Direct messaging: text, replies, edits, reactions, pins, read receipts, multi-device sync. | **VERIFIED** on two iOS simulators | Text/reply/edit rendered across devices in ~215–337 ms on the local run. |
| CON-03 | Durable outbox across cold restart and service outage, exactly-once delivery. | **VERIFIED** on two simulators + PostgreSQL row check | `connect_outbox_test.dart`, `docs/youcan-acceptance.md`. |
| CON-04 | Coaching: workout assignment/acceptance, check-ins, meal plans, form review with timestamped annotations. | **VERIFIED** in member/trainer UI (core journeys) | Invitation UI still needs a full run. |
| CON-05 | Structured trainer availability: weekly windows, time zone, duration, buffer, blocked dates, real bookable slots, server-side booking checks. | **IMPLEMENTED AND API-TESTED; UI UNVERIFIED** | Trainer editor and client slot picker compile; two-account interactive run pending. |
| CON-06 | Consultation request, trainer confirmation, in-window video join, conflict/out-of-window rejection. | **VERIFIED** on two simulators + API | Camera/mic stayed off in the evidence. |
| CON-07 | Private attachments (video/audio/PDF/image) with authorization, ranges, thumbnails, retry. | **PARTIAL** | Real accounts exchanged MP4/M4A/PDF; outsider reads 404; live microphone recording and per-format device save unverified. |
| CON-08 | LiveKit audio/video calls with scoped grants, history and teardown. | **PARTIAL** | Two simulators joined; physical camera/mic/network and production routing unverified. |
| CON-09 | Invitations, Skin & Nutrition sharing and revocation. | **API-VERIFIED ONLY** | Full invitation UI run open. |
| CON-10 | Push notifications: opt-in, coalescing, opaque payloads, routing into Connect. | **BLOCKED** | No configured Firebase/APNs credentials or physical device. |
| CON-11 | WhatsApp via OpenWA: signed webhook, allowlist, replay dedupe, delivery receipts. | **PARTIAL / BLOCKED** | Adapter verified locally; no paired handset/webhook for live delivery. In-app WhatsApp inbox merge is **NOT IMPLEMENTED**. |
| CON-12 | Native end-to-end encryption. | **NOT IMPLEMENTED** | Messages are server-readable by design at this checkpoint. |

## Skin & Nutrition (video-first)

| ID | Requirement | Status | Evidence / limit |
| --- | --- | --- | --- |
| SKIN-01 | Eight-category Explore hub, search, filters, saved/resume, honest counts, localized content. | **VERIFIED** (catalog gate + UI) | Member catalog counts derive from releases, not audit totals. |
| SKIN-02 | Only approved release records reach member surfaces; drafts and all 94 source clips are denied. | **VERIFIED** | Release-gate tests. |
| SKIN-03 | Video-first lessons with chapter-synced player, seeking, speed, captions, descriptions, lifecycle, retry, fullscreen. | **IMPLEMENTED; FIXTURE-VERIFIED** | `skin_player.dart`; no approved source video exists to play. |
| SKIN-04 | Guided lesson mode plus written lesson mode. | **IMPLEMENTED** | `skin_lesson.dart`; V052 is the only source clip with a lesson draft, not released. |
| SKIN-05 | Original video library available to members. | **BLOCKED** | 94 originals (537,474,203 bytes) inventoried and hash-matched; **0 approved**. Rights unverified for all 94, 34 with technique/claim holds. No Vercel Blob store configured. |
| SKIN-06 | Portion scaling, verified measurements, diary logging and Undo. | **PARTIAL** | Greek yogurt bowl verified (307 g; 2× = 614 g / 760 kcal); other recipes need measured yield and nutrition basis. |
| SKIN-07 | Plan preview and opt-in adoption into existing Meal Plans. | **IMPLEMENTED BUT UNVERIFIED** | No reviewed plan published. |
| SKIN-08 | Ingredient/product education with distinct intended uses and no unsubstantiated claims. | **PARTIAL** | Three structured ingredients, label education; no branded profiles. |
| SKIN-09 | Optional setup, deterministic reviewed suggestions, AM/PM routine, Done/Skip/Undo, history, reminders, irritation pause. | **PARTIAL** | Mechanics tested; no reviewed coaching content; native reminder delivery pending. |
| SKIN-10 | Private export, scoped wipe, session-only web privacy, backup/sync exclusion. | **PARTIAL** | Web session path reviewed; real web migration and cross-device paths pending. |
| SKIN-11 | Accessibility and responsive visual quality (widths, themes, text scale, RTL). | **PARTIAL** | Widget matrix exists; external accessibility review absent. |
| SKIN-12 | Rights-cleared, reviewed, captioned, chapter-validated media publication. | **BLOCKED** | Content approval is the gate; see `docs/skin-nutrition/CONTENT_PUBLICATION_STATUS.md`. |

## Required product surfaces not yet built

| ID | Requirement | Status | Notes |
| --- | --- | --- | --- |
| PROD-01 | **Recipe Studio** | **NOT IMPLEMENTED** | No named implementation exists in `lib/`. Do not claim it. Next step: owner supplies detailed V12–V18 spec or confirms scope. |
| PROD-02 | **Personal Skin Coach** | **NOT IMPLEMENTED** | The closest existing surfaces are Skin setup/routine, which are partial and content-gated. |
| PROD-03 | **Photography / editorial imagery** | **PARTIAL** | Required: premium integrated editorial images for authentication, trainers, Skin & Nutrition, individual recipes, drinks, ingredients, products and video posters. This is an imagery requirement, **not** merely photo capture. See the per-surface table below. |

## Editorial imagery (Photography)

Owner requirement (2026-12-09): **premium integrated editorial images** for authentication, trainers, Skin & Nutrition, individual recipes, drinks, ingredients, products and video posters. This is an imagery/art-direction requirement, **not** merely a photo-capture feature. The existing workout session-photo flow (`session_photos.dart`, `photo_crop.dart`) is unrelated to it.

| Surface | What exists today | Status |
| --- | --- | --- |
| Authentication | Typographic/drawn welcome composition in `lib/auth/auth_welcome.dart`; no editorial image asset | **PLANNED** |
| Trainers / Connect | No editorial imagery in `lib/connect/` | **PLANNED** |
| Skin & Nutrition hub | Six category JPGs in `assets/skin/editorial/` (daily routines, food recipes, glow drinks, diet plans, homemade masks, ingredients); unmapped categories use a drawn fallback | **PARTIAL** |
| Individual recipes and drinks | No per-item editorial images; only category-level art and generic food/ingredient art | **PLANNED** |
| Ingredients | `assets/food/*.webp` ingredient art via `nutrition_art.dart`; not a curated editorial set | **PARTIAL** |
| Products | No branded product imagery; no approved branded product profiles exist | **PLANNED / BLOCKED** |
| Video posters | `skin_video_library.dart` reads posters from the owner-local media base; none are bundled or approved | **BLOCKED** |

Static asset audit only (2026-12-09); no runtime visual acceptance of a complete editorial set exists. Next: the owner supplies approved, licensed assets; integrate them through the existing theme/widgets with precaching and graceful fallbacks; verify each surface on the iOS Simulator.

## Design system

| ID | Requirement | Status |
| --- | --- | --- |
| UI-01 | Bundled **Inter** typography across app, Connect, cards, PDFs and web loading. | **VERIFIED** (documented) |
| UI-02 | Premium responsive layout with the graphite/warm-peach palette; use `AppTheme`/`AppColors`. | **VERIFIED / ONGOING** |
| UI-03 | Narrow-width, large-text and RTL usability. | **PARTIAL** (widget coverage; no external review) |

## Platform, process and delivery

| ID | Requirement | Status |
| --- | --- | --- |
| PLAT-01 | Interactive native testing on **Xcode + iOS Simulator**; signed simulator build. | **REQUIRED** |
| PLAT-02 | **No Android emulator**; Android compiles only. | **REQUIRED** |
| PLAT-03 | Web build deployed on Vercel. | **VERIFIED** live HTTP 200 at `youcan2.vercel.app`; latest source revision must be checked for each deployment. |
| PLAT-04 | Preserve existing functionality and owner changes; never overwrite uncommitted work. | **REQUIRED** |
| PLAT-05 | Security/privacy: no secrets in Git, server-side authorization, scoped private data. | **REQUIRED** |
| PLAT-06 | Runtime verification is mandatory; important bug fixes are double-verified. | **REQUIRED** |
| PLAT-07 | Commit, push to the authorized branch, update PR #1, never force-push. | **REQUIRED** |
| PLAT-08 | Strict time/credit management: no repeated investigations or redundant expensive builds. | **REQUIRED** |
| PLAT-09 | No fabricated completion reports; unverified is never marked complete. | **REQUIRED** |

## Highest-priority unfinished work

1. Google authentication repair: complete the Google-only migration safely (account-linking inventory before disabling legacy Clerk methods), fix the web redirect/persistence path, then interactively verify Google OAuth on iOS and web.
2. Complete the two-account UI run for structured trainer availability and consultation slots.
3. Verify the full invitation UI and live voice capture.
4. Deliver the premium editorial-imagery set across authentication, trainers, Skin & Nutrition, recipes, drinks, ingredients, products and video posters (owner-supplied licensed assets).
5. Obtain content approval/rights clearance for the 94 original videos; implement measured portions for remaining recipes.
6. Implement Recipe Studio and Personal Skin Coach from the owner's detailed specification.
7. Complete production Clerk/Firebase/APNs/LiveKit/OpenWA configuration and physical-device checks.
