# V20 — Video-first Skin & Nutrition relaunch

Status: **authoritative owner directive, archived 2026-12-10.** This document records the relaunch direction that replaces the rejected Explore/guide-grid landing. It does not widen media rights: the 94 source clips remain watchable only under the recorded permission basis and the publication gates in `assets/skin/video_candidates.json`.

## 1. Owner decision

The owner rejected the deployed landing at `https://youcan2.vercel.app/#/skin-nutrition` and the reference experience supplied on 2026-12-09.

The member entry point must be a **premium, video-first editorial collection**, not an internal catalogue or a guide library. It must look and behave like the supplied reference:

- near-black canvas (`#0D0D0D`) with warm peach-gold accent (`#D9A184`);
- an editorial hero — *“The everyday wellness edit / Small rituals. Better habits.”* — with a single **Start watching** action;
- large photographic category banners, each a real asset;
- compact category sub-collections (for example *Beetroot drinks*, *Fresh green blends*, *Warm infusions*);
- premium food, skincare, body-care and hair-care photography;
- one obvious path from the landing page to a playable lesson.

## 2. Non-negotiable removals

Remove from the landing surface:

1. **Explore / My Routine / Saved** primary tabs.
2. The Explore-by-topic grid.
3. “Build my routine” and “Start assessment” primary banners.
4. The separate **Original video library** entry button.
5. Editorial catalogue navigation (articles, guide cards, guide counts).
6. Internal source IDs (`V001…V094`), candidate chapter counts, publication statuses, review dispositions and media-server instructions.
7. Generic purple placeholders and repetitive article grids.

Routine and saved videos remain available as secondary header actions; they are not primary tabs.

## 3. One canonical path

```
/#/skin-nutrition  →  video collection  →  individual video  →  learn / follow
```

There must be no `Skin & Nutrition → Explore → library → category` chain. Category banners open a category collection; a video card opens the integrated lesson. Playback and guidance live on the same page.

## 4. Integrated lesson page

- Remove the **Watch / Follow / Read** mode selector.
- Keep one lesson page containing:
  - the player;
  - a **current action** card synchronized to the playing chapter;
  - previous / replay / next step controls;
  - an expandable step checklist with jump-to-step;
  - expandable details for materials, quantities, preparation, safety and the descriptive transcript;
  - related lessons from the same category.
- Chapter cues remain labelled as sampled/estimated. They are not verified captions.
- Held techniques keep their safety warning.

## 5. Featured content and photography

- The hero is **deliberately configured**. It must never default to `visible.first`.
- `V001` (hot-bowl facial steaming) must not be the default promotion.
- Every category banner is an actual local asset, not a prompt, placeholder or generated icon.
- Eight collections are covered: Glow Drinks, Food Recipes, Homemade Face Masks, Skincare Products, Daily Routines, DIY Topical, Body Care, Hair Care.
- The asset manifest records path, category, source, permission basis, alt text, crop and dimensions: `assets/skin/categories/manifest.json`.
- Creator attribution stays visible where a source demonstration is promoted.
- Do not invent counts or collections for Diet Plans, Commercial Face Masks or Ingredient Library while they have no source videos.

## 6. Source library preservation

All **94** source records stay in their factual categories:

| Category | Records |
|---|---:|
| Glow Drinks | 21 |
| Food Recipes | 28 |
| Homemade Face Masks | 18 |
| Skincare Products | 11 |
| Daily Routines | 4 |
| DIY Topical | 6 |
| Body Care | 4 |
| Hair Care | 2 |
| **Total** | **94** |

Real totals are reported separately from any acceptance-matrix pass count. No count is fabricated.

## 7. Playback and publication

- Playback is verified by advancing `video.currentTime` in the actual player, not by an HTTP 200/206 response alone.
- Local review availability is separate from public eligibility. A loopback media server may serve uncleared source media for owner review; that media must never be uploaded to the public repository or bundled into the deployed build.
- The hosted media origin is supplied at build time through `YOUCAN_SKIN_VIDEO_BASE`.
- No `localhost` or `127.0.0.1` media URL may appear in a deployed build.
- Private localhost builds additionally require `--dart-define=YOUCAN_SKIN_LOCAL_REVIEW=true`. This is **never** forwarded by `scripts/build-vercel.sh`; its absence keeps the loopback review server out of the public build.
- Production authentication, access control, privacy and the isolated Connect/Trainer demo must not regress.

## 8. Responsive and quality gates

Verify at 320, 390, 768, 1024 and 1440 CSS pixels. Capture evidence for each width. The layout must not overflow, clip the hero action, or lose the category hierarchy.

## 9. Acceptance matrix

| ID | Criterion | Evidence required |
|---|---|---|
| V20-01 | `/#/skin-nutrition` is the single canonical video-first landing | screenshot + route |
| V20-02 | Explore / My Routine / Saved primary tabs removed | screenshot + code |
| V20-03 | Explore-by-topic grid removed | screenshot + code |
| V20-04 | Build-routine / start-assessment primary banners removed | screenshot + code |
| V20-05 | Separate “Original video library” entry removed | screenshot + code |
| V20-06 | Watch / Follow / Read selector removed | screenshot + code |
| V20-07 | Integrated lesson page: player + synchronized guidance + expandable details | screenshot + runtime |
| V20-08 | Featured hero is deliberately configured, never `visible.first` | code + screenshot |
| V20-09 | V001 is not the default promotion | code + screenshot |
| V20-10 | All 94 source records preserved | automated count |
| V20-11 | 8 real category totals match the JSON | automated count |
| V20-12 | Eight distinct category banner assets exist and render | manifest + screenshots |
| V20-13 | Asset manifest has path, category, source, permission basis, alt text, crop, dimensions | manifest |
| V20-14 | Creator attribution preserved on the promoted feature | screenshot |
| V20-15 | Posters are real extracted frames, not generic placeholders | screenshot + media log |
| V20-16 | Local playback advances `video.currentTime` | runtime measurement |
| V20-17 | Local review availability separated from public eligibility | code + document |
| V20-18 | No uncleared source media committed or uploaded | git/asset audit |
| V20-19 | No localhost media URL in deployed app | build inspection |
| V20-20 | Auth, privacy and Connect demo unchanged | focused tests |
| V20-21 | 320 px layout verified | screenshot |
| V20-22 | 390 px layout verified | screenshot |
| V20-23 | 768 px layout verified | screenshot |
| V20-24 | 1024 / 1440 px layouts verified | screenshots |
| V20-25 | No member-facing source IDs, candidate counts or publication statuses | screenshot + code |
| V20-26 | Commit, push, PR #1 and live deployment verified | git/PR/live evidence |

## 10. Reference palette

| Token | Value |
|---|---|
| Page | `#0D0D0D` / existing `GymColors.bg` |
| Raised | `#1C1C1C` |
| Accent | `#D9A184` |
| Text | `#FFFFFF` |
| Secondary text | `#9A9A9A` |
| Hairline | `#3E3E3E` |

Use the existing `AppTheme`/`AppColors` and bundled Inter variable font. Do not introduce a competing design system.

## 11. Source-record evidence

`docs/skin-nutrition/V20_SOURCE_MATRIX.md` lists **94 distinct rows** and distinguishes record/category preservation from per-video playback, rights provenance and chapter validation. The automated partition test in `test/skin_nutrition_test.dart` verifies all eight category totals and exactly-once placement. A successful HTTP response does not count as a playback pass.
