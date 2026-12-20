# Trainer acceptance matrix T01–T30

Supplied by the owner on 2026-12-09. This is the authoritative journey list for trainer, Connect and messaging acceptance. Statuses and evidence belong in `docs/ACCEPTANCE_TESTS.md`, `docs/PROJECT_STATE.md` and `docs/BUG_REGISTER.md`; this file preserves the requirement text.

| ID | Required actual user journey |
|---|---|
| T01 | Trainer dashboard displays actual counts |
| T02 | Dashboard actions open correct destinations |
| T03 | Trainer creates a client invitation |
| T04 | Independent client accepts invitation |
| T05 | Both accounts see the correct relationship |
| T06 | Trainer creates and assigns a workout |
| T07 | Client accepts workout into actual tracker |
| T08 | Trainer creates Nutrition plan |
| T09 | Client accepts plan into actual Nutrition system |
| T10 | Client submits exercise video |
| T11 | Trainer adds timestamped correction |
| T12 | Client opens correction and seeks to exact timestamp |
| T13 | Trainer creates check-in |
| T14 | Client responds to check-in |
| T15 | Trainer receives and reviews response |
| T16 | Authorized client progress sharing works |
| T17 | Trainer creates structured availability |
| T18 | Client requests an actual available slot |
| T19 | Trainer confirms appointment |
| T20 | Rescheduling and cancellation work |
| T21 | Concurrent booking cannot double-book slots |
| T22 | Authorized audio/video consultation works |
| T23 | Actual live voice recording and delivery work |
| T24 | Photo, video and document sharing work |
| T25 | Trainer shares an eligible wellness lesson |
| T26 | Client opens the exact shared lesson revision |
| T27 | Two-way real-time messaging works |
| T28 | Offline message queue survives restart and reconnects without duplication |
| T29 | Relationship termination removes appropriate access |
| T30 | Professional trainer profile saves and persists |

## Notes

- Journeys must be exercised in the actual UI on Xcode/iOS Simulator, not inferred from API success.
- Physical microphone/camera requirements are separated from simulator-compatible checks.
- If one journey is blocked (auth, content approval, hardware), continue the others and record the block per journey.
