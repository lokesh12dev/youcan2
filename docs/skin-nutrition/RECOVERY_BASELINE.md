# Recovery baseline — December 7, 2026

`main` at `340dad7`, no staged changes; 35 modified tracked files and 17 untracked source/test files. Restored byte-for-byte outside checkout before repairs. The original audit, inventory, catalog, evidence ZIP, evidence notes, design brief, repository contract and HTML concept were present. The initial checkout could not compile: baseline analyzer log identified four missing localization accesses and two other diagnostics. No baseline simulator screenshot of this revision was possible.

| Area | Weight | Baseline /10 | Basis |
|---|---:|---:|---|
| Visual |15|4|Existing theme tokens; marquee heading and constrained horizontal controls|
| Navigation |10|4|Diary push preserves parent; Home Tools missing|
| Completeness |15|4|Eight categories and routine flow; hardcoded preview, placeholder media|
| Video |12|0|`_LessonMedia` has no controller|
| Research integrity |12|2|Source media withheld; unreleased text and generic product directions discoverable|
| Nutrition/personalization |8|4|Portion confirmation and entry IDs; identical suggestions for all answers|
| Architecture |8|6|Uses existing food diary and separate skin keys|
| Reliability |7|3|Build errors, stale bookmarks, unbounded saved chapter|
| Privacy/safety |8|2|Web writes profiles, wipe omits reminder, preview persists draft|
| Testing/accessibility |5|3|Existing portion/unit tests; no current passing runtime baseline|

Weighted baseline: **3.16/10** (engineering judgment, not a measured user rating).
