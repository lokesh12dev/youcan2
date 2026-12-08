# Assurance matrix

Status reflects the evidence obtained, including requirements that are gated by content.

| Requirement | Implementation | Runtime evidence | Test evidence | Status |
|---|---|---|---|---|
| Recovery, private checkpoint, scanner retained | `~/YouCan-recovery/checkpoint.py`; `food_scanner.dart`, `scanner.dart` | Source restored in a fresh clone | SHA comparison and checksum manifest | VERIFIED |
| Source reconciliation and separation of alternate edits | `scripts/validate_skin_sources.py` | Offline command on actual source files | Hash and catalog report for all 110 assets | VERIFIED |
| Home Tools / Nutrition phone and desktop | `tools_screen.dart`, `nutrition_screen.dart`, `skin_hub.dart` | Simulator Tools route with Nutrition disabled | Hub widget route coverage; source entry paths | PARTIAL |
| Preserve date, scroll, query/filter and workout | Pushed routes, in-place diary entry sheet and `IndexedStack` | Device coverage incomplete | Widget routes and diary handoff; no combined active-workout test | PARTIAL |
| Eight categories, honest counts, search, filters | `skin_explore.dart`, `skin_category.dart`, `skin_catalog.dart` | Member catalog loads with no approved entries | Exclusions fail closed; draft IDs absent | VERIFIED |
| Localized aliases, translated copy and content cross-links | `skin_heading.dart`, `skin_catalog.dart` | English fallback where translations are pending | l10n suite and route lookup | PARTIAL |
| Put only approved records on every surface | `skin_release.dart`, `skin_catalog.dart` | Withheld guide route displays unavailable | Draft IDs and all 94 source IDs denied | VERIFIED |
| Read/Do, chapter/player and revision recovery | `skin_lesson.dart`, `skin_player.dart` | Silent fixture playback and rapid chapter seek on iPhone 17 Simulator | Written lesson workflow, media gate and unavailable state | PARTIAL |
| Approve a real written guide, video and supporting evidence | `skin_release.dart` | None approved | No fixtures in release catalog | BLOCKED |
| Measured units, edible yield, preview, idempotent log/undo | `skin_nutrition.dart`, `skin_lesson.dart`, `nutrition_state.dart` | No production recipe measurements | Portion scaling and diary operation tests, interrupted commit not proved | PARTIAL |
| Plan-day preview and opt-in adoption | `skin_plan.dart`, `skin_release.dart` | Empty until sign-off | No populated flow evidence | IMPLEMENTED BUT UNVERIFIED |
| Product/ingredient review and distinct intended uses | `skin_library.dart`, `skin_release.dart`, `skin_catalog.dart` | Empty until sign-off | Draft graph and alias lookup tests | PARTIAL |
| Optional setup, deterministic reviewed suggestions, completion history | `skin_setup.dart`, `skin_routine.dart`, `skin_saved.dart`, `skin_state.dart` | No reviewed coaching content | Completion mechanics exercised; recommendation population pending | PARTIAL |
| Irritation pause and reminder lifecycle | `skin_routine.dart`, `skin_reminder.dart` | Platform interaction pending | Settings, pause and undo state checked | PARTIAL |
| Separate private export, scoped wipe, standard backup/sync exclusion | `skin_state.dart`, `skin_hub.dart`, `settings_screen.dart` | Review of web session path; cross-device paths not exercised | JSON/ZIP and old restore + wipe marker test | PARTIAL |
| Visual at target widths, themes, text scale, RTL | Skin screens and `AppTheme` | See visual report | Widget configuration matrix | PARTIAL |
| Verified iOS launch, Android build, self-host build | Flutter Simulator, ARM64 release-mode APK and WebAssembly builds | iPhone 17 and desktop browser smoke tests; Android build only | Build logs and bundle audit | VERIFIED |
| Intake of arbitrary reviewed recipe units and full structured editorial authoring | Validator is reconciliation-only | None | None | NOT IMPLEMENTED |
