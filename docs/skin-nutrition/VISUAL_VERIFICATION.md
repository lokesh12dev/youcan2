# Visual verification

The original checkout did not compile and has no comparable baseline Simulator screenshot. Source was compared against the Codex design brief and HTML concept. The revised design uses a single Instrument Serif heading, Nunito controls, existing theme colors, three solid editorial category tiles and a compact five-row index, with live eligible counts. Images were held with source rights; the category cues are type and color.

The narrow, standard-phone and wide widget configurations are recorded in [TEST_EXECUTION_REPORT.md](TEST_EXECUTION_REPORT.md). Widget layout evidence is separate from iOS Simulator evidence. Screen reader, keyboard focus restoration, long localized content and complete reduced-motion coverage have not been independently verified.

## iPhone 17 Simulator

`ios-verification.log` records the passing Home Tools → Explore → Daily Routines collection → My Routine flow with the Nutrition diary disabled. Captures in `~/YouCan-recovery/`:

| Capture | Verified state |
|---|---|
| `iphone17-explore.png` | Graphite and peach shell, category hierarchy and released counts. The search placeholder was clipped in this capture; it was shortened after review. |
| `iphone17-collection-empty.png` | Daily Routines shows zero guides and the reviewed-content empty state. |
| `iphone17-routine-empty.png` | My Routine describes the catalog dependency and offers no unreviewed steps. |
| `iphone17-test-video.png` | Test-only silent exercise encoding; playback, pause and rapid chapter seeking were exercised. |

Widget tests cover 390 dp light, 320 dp dark RTL at 200% text, and 1120 dp AMOLED for Explore → collection → back. Populated routine reminders, VoiceOver, and the full device/theme/locale matrix remain unverified.

The desktop WebAssembly build shows Explore in the three-column layout and the web session-only notice. The browser smoke test confirmed entry from Tools, all eight category controls, and the route filter reset. Capture: `~/YouCan-recovery/web-explore.jpeg`.
