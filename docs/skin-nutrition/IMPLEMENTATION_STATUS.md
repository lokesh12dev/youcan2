# Implementation status

| Screen | Current behavior |
|---|---|
| S01 Explore | Category-first hub; eight categories, reviewed counts, search, strict allergen filters, saved/resume sections when populated |
| S02 Collection | Editorial title, collection-wide filters and title sort, honest empty state |
| S03 Search | Inline in Explore; title, route, type, item and aliases, explicit exclusions, retained state on push/pop. Complete localized content synonyms are pending. |
| S04 Setup | Optional local draft and explicit save; reviewed rules choose generic/compatible AM/PM steps. Unavailable with no reviewed steps. |
| S05 Lesson | Written and guided modes, warnings, ingredient checklist, equipment, storage, substitutions, reviewed evidence fields, bookmark, unavailable direct route |
| S06 Chapter | Hash-bound controller, action-card sync, seek queue, speed, captions, descriptive text, retry, fullscreen and app lifecycle. Simulator-tested play/pause and chapter seek using a silent fixture; no released video. |
| S07 Portion | Verified serving factor/meal/date/revision confirmation, separate finished yield and ingredient weights, FoodLibrary, in-place diary entry inspection and undo; production measurement unavailable |
| S08 Plans | Reviewed day-template screen with eligibility, meal slots, portions/substitutions and explicit save into existing Meal Plans. No reviewed plan to publish. |
| S09 Library | Ingredient index/detail, route-safe linked guide data, product shelf and reviewed variant gate; no release records |
| S10 My routine | Step index/revision validation, Done/Skip/Undo, edit, reminders and locally persisted history |
| S11 Feedback | Structured too-long/skip/irritation, confirmation and immediate pause, resync; shorter compatible routine preview when the reviewed rule set permits it. No reviewed escalation copy is available. |
| S12 Saved/history | Active and withdrawn bookmarks, revision-aware resumes, daily counts |

Existing scanner, exercise playback, workout state, app shell, nutrition data model and global tabs remain in place. Scanner dependencies and localization from the recovered tree are preserved.
