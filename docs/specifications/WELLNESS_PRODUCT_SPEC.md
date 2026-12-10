# YOUCAN V19 - Final owner decision and complete wellness specification

Status: **owner-supplied specification, received 2026-12-09.** This is the authoritative wellness product specification. It supersedes earlier partial records for the wellness surfaces and is referenced from `AGENTS.md`. It does not authorize public redistribution of unreviewed media.

## 1. Main priority - actual video playback

The application must be video-first, not article-first.

Use all 94 existing source videos and their previously completed research.

Start the local media server on port 8651 and integrate it with the localhost application on port 8650.

Make every available original video playable in the private owner demo.

Implement actual thumbnails extracted from the videos.

Organize every video into its correct category:

- Food Recipes - 28 videos.
- Glow Drinks - 21 videos.
- Homemade Face Masks - 18 videos.
- Skincare Products - 11 videos.
- DIY Topical - 6 videos.
- Daily Routines - 4 videos.
- Body Care - 4 videos.
- Hair Care - 2 videos.

Do not confuse local owner-review playback with public redistribution approval.

Keep public publication safeguards separate from the local demo.

## 2. Individual video lessons

Every video must have its own:

- Actual thumbnail and playable video.
- Meaningful title.
- Detailed individual explanation.
- Ingredients or products.
- Verified quantities where available.
- Preparation instructions.
- Step-by-step actions.
- Verified chapter timestamps.
- Relevant precautions.
- Captions or descriptive transcript.
- Related videos.
- Save and Resume.

Reuse the existing 579 candidate chapter ranges and verify them against the source videos.

Implement automatic synchronization:

VIDEO PLAYBACK POSITION -> CURRENT CHAPTER -> CURRENT ACTION -> DETAILED EXPLANATION.

Provide Watch, Follow and Read modes.

Implement pause, seek, replay, previous step, next step, playback speed, fullscreen and appropriate timers.

Do not deliver another internal editorial catalogue.

## 3. Complete Recipe Studio

Recipe Studio is a professional interactive cooking and Nutrition experience, not merely a recipe-authoring form.

Required features:

- Category-wise recipe browsing.
- Premium individual recipe photographs.
- All 28 food-video records.
- All 21 drink-video records in their appropriate collections.
- Search and filters.
- Individual recipe pages.
- Actual cooking demonstration.
- Ingredients with verified measurements.
- Interactive ingredient checklist.
- Equipment required.
- Preparation time where verified.
- Cooking instructions.
- Synchronized guided cooking.
- Step-by-step Cooking Mode.
- Appropriate cooking timers.
- Serving-size adjustment where supported.
- Calories, protein, carbohydrates and fat where verified.
- Allergen information.
- Suitable substitutions.
- Storage instructions.
- Save recipe.
- Log to existing Nutrition diary.
- Edit and Undo.

Prioritize useful Indian recipes.

Do not fabricate nutrient measurements, serving sizes or ingredient quantities.

The user must be able to watch the video and prepare the recipe by following the synchronized instructions.

## 4. Complete Personal Skin Coach

Build a genuine personalized, rule-based skincare guidance experience.

Optional assessment:

- Age range.
- Skin type.
- Sensitivity.
- Skin concerns.
- Personal goals.
- Existing products.
- Current routine.
- Available time.
- Preferences.

Use reviewed recommendations to produce:

- Personalized morning routine.
- Personalized evening routine.
- Individual routine steps.
- Relevant product categories.
- Ingredient explanations.
- Appropriate demonstration videos.
- Instructions on how to perform each step.
- Appropriate frequency and precautions.

Interactive daily routine:

- Start routine.
- Watch demonstration.
- Follow instructions.
- Mark Done.
- Skip.
- Undo.
- Pause.
- Edit routine.
- Save routine.
- Track completion.
- Provide irritation feedback.

If irritation is reported, provide appropriate reviewed recovery guidance rather than encouraging continued use.

Do not diagnose medical conditions or promise unsupported cosmetic outcomes.

Do not return the same generic routine for every user.

## 5. Complete category interfaces

The eight primary categories are mandatory:

1. Glow Drinks.
2. Food Recipes.
3. Diet Plans.
4. Homemade Face Masks.
5. Commercial Face Masks.
6. Skincare Products.
7. Daily Routines.
8. Ingredient Library.

Additional collections:

- Body Care.
- Hair Care.
- DIY Topical Education.

Every category must have a distinctive, useful interface appropriate to its content.

Use photography, actual video posters, meaningful descriptions and functional navigation.

Include featured videos, Continue Watching, Saved Lessons, search and related content.

Diet Plans must contain useful reviewed meal-plan templates linked to appropriate recipes.

Ingredient Library must distinguish edible ingredients from topical applications.

## 6. Premium UI/UX

Use Inter typography throughout.

Preserve the graphite, warm-peach and ivory YouCan design identity.

Use actual source-video frames as local thumbnails rather than waiting for an external image-generation provider.

Eliminate generic purple video icons as normal thumbnails.

Move source IDs, candidate counts, publication status and technical editorial metadata into a separate development inspector.

Retain meaningful safety warnings where appropriate.

Make the actual experience visually professional, intuitive and responsive.

## 7. Emergency Trainer and Connect demo

The trainer portal must be accessible without Google or Clerk inside the explicitly isolated local demo.

Implement:

- Enter Member Demo.
- Enter Trainer Demo.
- Switch demo role.
- Reset demo data.

Reuse the actual Trainer and Connect screens.

Provide synthetic demonstration accounts through an isolated demo service.

Expose all five trainer destinations:

Today, Clients, Connect, Schedule and Profile.

Make the following interactive:

- Client management.
- Workout assignments.
- Nutrition assignments.
- Check-ins.
- Form reviews.
- Progress.
- Appointments.
- Messaging.
- Replies.
- Reactions.
- Attachments.
- Voice-note controls.
- Audio/video call interface.
- WhatsApp/OpenWA demonstration.

Clearly distinguish simulated communication from actual delivery.

Never bypass production backend authorization or expose real private account records.

## 8. Immediate implementation order

FIRST: Make actual local videos playable and open the Trainer Demo.

SECOND: Complete category-wise video browsing and individual thumbnails.

THIRD: Complete synchronized video lessons, Recipe Studio and Personal Skin Coach.

FOURTH: Complete interactive trainer-client and messaging demonstrations.

FIFTH: Inspect the actual interfaces, fix discovered bugs and double-check functionality.

SIXTH: Commit, push and verify delivery.

Do not spend another session investigating Google authentication.

Do not ask the owner for additional product-design decisions already covered here.

Use reasonable implementation defaults for noncritical details.

## 9. Mandatory verification and delivery

Verify actual runtime behavior, not merely successful compilation.

Report:

- Original videos playable locally: __/94.
- Individual thumbnails: __/94.
- Completed individual lessons: __/94.
- Verified synchronized lessons: __/94.
- Working category interfaces.
- Recipe Studio functionality.
- Personal Skin Coach functionality.
- Trainer Demo accessibility.
- Messaging interactions.
- Actual screenshots.
- Tests passed and failed.
- Working localhost URL.
- Git commit and verified remote commit.

Use one integration owner to prevent concurrent checkout conflicts.

Update AGENTS.md and the persistent project handover.

Commit and push exclusively to lokesh12dev/youcan2.

Preserve production authentication and public media publication safeguards.

Use Xcode and iOS Simulator for interactive native testing. No Android emulators.
