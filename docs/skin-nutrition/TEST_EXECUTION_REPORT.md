# Test and build evidence

Toolchain: Flutter 3.47.9 / Dart 3.13.7; Xcode 27.2; Android Gradle Plugin 8.11.1. Android compilation only; no emulator was installed or launched.

| Check | Evidence |
|---|---|
| `flutter gen-l10n` | Completed; outstanding localized translations use the repository's existing English fallback. Output: `~/YouCan-recovery/gen-l10n.log`. |
| `dart format` | Applied to changed Skin Dart files and test fixtures; unchanged app screens were not reformatted wholesale. |
| Baseline analyzer | Four undefined accesses plus other diagnostics, `analyze-baseline.log`. |
| Analyzer after fixes | `analyze-delivery.log` and final-source checkpoint evidence: **No issues found**. |
| Earlier full suite | `tests.log`: **1,348 passed, 3 skipped** before the final verification additions. |
| Focused suite after restart | `focused-final.log`: **27 passed**, covering the Skin scope and the existing backup completeness test. A prior disk-constrained run failed to restore photo entries; the same backup tests passed on retry. |
| Full suite at implementation milestone | `tests-current.log`: **1,358 passed, 3 skipped**. Earlier attempts were interrupted; one earlier run hit a timeout during ZIP restore. |
| Final full suite | `tests-final-source.log`: **1,359 passed, 3 skipped**. |
| Cross-feature focused suite | `focused-delivery.log`: **63 passed** across Skin, backup completeness, backup round trip, and localization; includes the written lesson fixture, revised portion gate and coach rules. |
| Final-source focused suite | `skin-current-source.log`: **22 passed**, including in-place diary inspection and Undo. |
| iOS | `ios-fixture.log` records the successful Simulator build. `ios-verification.log` records the passing Home Tools navigation, silent video play/pause and chapter synchronization. The harness uses a bundled exercise clip as a fixture. |
| Android | `apk-arm64-final.log`: `build/app/outputs/flutter-apk/app-release.apk` built successfully for `arm64-v8a`. ZIP and signature checks passed. This is a debug-signed release-mode verification APK. |
| Web | `web-post-restart.log`: self-hosted WebAssembly release built in `build/web`. Browser smoke test opened Skin & Nutrition from Tools and confirmed an active route filter could be cleared back to Explore. |
| Bundle privacy | `bundle-audit-final.json`: zero held-media hash matches and zero unexpected Flutter asset paths in the ARM64 APK, WebAssembly build and iOS Simulator bundle. |
| Diary handoff regression | The app-level widget test confirms a serving explicitly, opens the same diary entry without leaving the lesson or changing the diary date, and undoes the entry. |
| Source validation | `python3 scripts/validate_skin_sources.py …` matches 110 media with no errors, only a metadata change. |

All referenced logs are under `~/YouCan-recovery/`. A passing build does not establish native camera, notification or video behavior.
