# V21 care library — 420-demonstration Skin & Hair relaunch

Snapshot: 2026-12-20. This document describes the care library that replaced the
V20 Skin & Nutrition landing inside the web app and ships as the in-app APK
release **YouCan 2.7.0** (`/Users/m.lokesh/YouCan.apk`, 338,179,914 bytes,
SHA-256 `8fefb355c3115ccfb77a67408dacfad0d1e06d2a3e061c1ff58434a94699badb`).

## Source and pairing

- The 2.7.0 APK bundles **420 care thumbnails** under
  `assets/flutter_assets/assets/care_videos/`, named
  `<domain>-<pinId>.jpg` (`skin-…` 210, `hair-…` 210). Those filenames are the
  record identity: `id = <domain>-<pinId>`.
- Each pin was resolved to its source video. `assets/skin/care_catalogue.json`
  holds 420 records, each with a unique `id`, `pinId`, `domain`, curated
  `title`, `categoryId`, `category`, bundled `thumb`, streamed `mp4`
  (`https://v1.pinimg.com/videos/…mp4`) and `pinUrl`
  (`https://in.pinterest.com/pin/<pinId>/`).
- One orphan MP4 found during pairing
  (`…/1b31b7a507fb84133c6ccc6175a3e6b5.mp4`) is assigned to
  `353251164528797002` (`S081`, "Full facial gua sha routine"), leaving
  420 thumbnails ↔ 420 MP4s with no duplicates (enforced by the catalogue
  test).
- Titles were cleaned from pin titles into short editorial labels; every
  record was placed in exactly one category by the curated map. The category
  names and order live in the catalogue (`categories.skin`,
  `categories.hair`) and cannot drift from the records.

## Taxonomy (25 categories, 210 + 210)

| Domain | Category id | Name | Count |
| --- | --- | --- | ---: |
| Skin | `cleanse` | Cleansing & makeup removal | 24 |
| Skin | `exfoliation` | Exfoliation | 9 |
| Skin | `serums` | Serums & moisturizers | 16 |
| Skin | `sunscreen` | Sunscreen | 8 |
| Skin | `masks` | Face masks & facials | 26 |
| Skin | `acne` | Acne care | 7 |
| Skin | `eye-aging` | Eye & anti-aging | 7 |
| Skin | `body` | Body care | 13 |
| Skin | `guasha` | Gua sha & face massage | 25 |
| Skin | `glow` | Glass skin & glow | 27 |
| Skin | `routines` | Skincare routines | 28 |
| Skin | `makeup` | Makeup | 19 |
| Skin | `nutrition` | Skin nutrition | 1 |
| Hair | `wash` | Hair wash routine | 20 |
| Hair | `hair-masks` | Hair masks & spa | 25 |
| Hair | `hair-oil` | Hair oil | 12 |
| Hair | `scalp` | Scalp care | 6 |
| Hair | `curly` | Curly hair | 20 |
| Hair | `keratin` | Straightening & keratin | 13 |
| Hair | `blowout` | Blowouts & heat styling | 32 |
| Hair | `styling` | Everyday styling | 14 |
| Hair | `braid` | Braiding | 15 |
| Hair | `color` | Hair color | 14 |
| Hair | `growth` | Hair growth & care | 30 |
| Hair | `cuts` | Cuts & barbering | 9 |

## Code

| File | Role |
| --- | --- |
| `lib/models/care_video.dart` | `CareVideo`, `CareCategory`, `CareCatalogue.load()` from `assets/skin/care_catalogue.json` (manual `rootBundle.load` + `utf8.decode`), lookup helpers. |
| `lib/services/care_video_store.dart` | `CareStore` singleton: saved, recent and resume position in `care_videos_saved_v1`, `care_videos_recent_v1`, `care_videos_resume_v1`; cleared and exported with the existing privacy menu. |
| `lib/screens/nutrition/care_style.dart` | 25 category icons and blurbs, domain labels and icons, the two editorial heroes. |
| `lib/screens/nutrition/care_widgets.dart` | Shared max-width frame (1180), 9:14 portrait `CareVideoTile`, `CareSearchField`, time label. |
| `lib/screens/nutrition/care_home.dart` | `CareHomeScreen`: domain switch with counts, search, hero, category chips, continue watching, per-category carousels, saved sheet, privacy menu. |
| `lib/screens/nutrition/care_category.dart` | `CareCategoryScreen`: category header, in-category search, portrait grid of every video. |
| `lib/screens/nutrition/care_lesson.dart` | `CareLessonScreen`: `video_player` playback with bundled poster, resume, play/pause, replay, slider, speed (0.75×–2×), fullscreen, save, original pin link, related videos. |
| `lib/screens/nutrition/skin_hub.dart` | Loads `[SkinCatalog, SkinState, CareCatalogue]` and renders `CareHomeScreen`. |

`pubspec.yaml` declares `assets/skin/care_catalogue.json` and
`assets/care_videos/` (420 JPGs, 27 MB, varying resolutions rendered with
`BoxFit.cover` and `cacheWidth`).

## Playback and network

- Videos stream from Pinterest's `v1.pinimg.com` CDN inside a standard
  `video_player` (`VideoPlayerController.networkUrl`, `mixWithOthers: true`).
  Verified headers: `HTTP 200`, `content-type: video/mp4`,
  `accept-ranges: bytes` (no CORS header needed because `video_player_web`
  does not set `crossOrigin`). Nothing autoplays; the user taps play.
- The entire 420-record catalogue and all thumbnails are bundled with the app,
  so browsing, categories and search work offline; only playback needs the
  network.
- Playback position is saved every 5 seconds while playing, on leaving the
  lesson, and cleared when the clip reaches its end; "Continue watching"
  surfaces recent clips with a saved position above one second.

## Verification

- `flutter analyze`: clean.
- `test/skin_nutrition_test.dart`: care catalogue integrity (420 records,
  210/210 domains, 13/12 populated categories, unique ids/MP4s/pin ids, all
  thumbnails on disk, hero ids resolve), care store keys, editorial home and
  search, and the home → category → lesson → back journey at 390 px light LTR,
  320 px dark RTL at 2× text, and 1120 px AMOLED.
- `test/i18n_test.dart`: the English-only launch exemption now lists the care
  files alongside the V20 files (SKIN-B10 remains open).
- Browser runtime evidence (local release build and production) is recorded in
  `docs/PROJECT_STATE.md`.

## Limits

- The APK's compiled Dart sources cannot be decompiled back to readable
  source; the care library is a faithful reimplementation in this repository
  from the APK's bundled thumbnails and the resolved pin metadata/videos.
- Video hosting is the upstream Pinterest CDN, not a controlled store. A
  removed or region-blocked pin would fail to play; the lesson shows the
  bundled poster with an error and Retry. There is no offline download.
- Category assignment and title curation are editorial; they are not derived
  from the pin's own hashtags.
- Rights provenance of the 420 upstream clips is unchanged from the pins
  themselves; this library links and streams the same public pins rather than
  rehosting them.
