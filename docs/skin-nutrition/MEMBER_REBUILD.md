# Skin & Nutrition member preview

Open **Home → Skin & Nutrition**. The enabled Nutrition diary and Tools also link to the module. See the [acceptance report](../youcan-acceptance.md) for simulator evidence and release blockers.

```sh
flutter build web --release --no-pub --no-web-resources-cdn --output build/web-acceptance
python3 -m http.server 8646 --bind 127.0.0.1 --directory build/web-acceptance
```

Open `http://127.0.0.1:8646/#/skin-nutrition`. Routine and bookmark activity on this static web preview lasts for the session.

## Member catalog

| Category | Available in the member app |
| --- | --- |
| Daily Routines | Basic morning and evening care guide, reference article and optional routine setup. Skip assessment to enter your own AM/PM steps. |
| Food Recipes | Greek Yogurt Bowl with Berries & Nuts and a portion reference article. The seven FoodLibrary-linked ingredients make one 307 g serving. The 2× diary and Undo journey passed in the iPhone simulator. |
| Glow Drinks | Green Tea Citrus Infusion and a drink reference article. The infusion is read-only because its finished yield has not been measured. |
| Diet Plans | A flexible meal-outline article. No adoptable plans have been released. |
| Homemade Face Masks | Oat and honey education and a reference article on food versus skin use. No released topical recipe. |
| Commercial Face Masks | Sheet-mask label guide and a reference article. |
| Skincare Products | Sunscreen and hyaluronic acid guides plus cleanser and moisturizer label education. No released branded profiles. |
| Ingredient Library | A reference article and three FoodLibrary-linked ingredient records: plain Greek yogurt, chia seeds and almonds. |

Seven authored guides and eight reference articles are available. None of the 94 original clips is eligible for member publication. Bundle audit evidence is linked from the acceptance report. The separate player exercise used a fixture.

## Owner-only editorial review

The owner-only local review page opens original files on the source Mac. It covers 94 unique source records with candidate chapters; the V052 sample played and sought to a chapter in Chromium. Observations and evidence notes are distinct from editorial candidates and publication decisions. V052 is the only source clip with a lesson draft. No publication approval has been recorded.

To regenerate a review page, run `scripts/prepare_skin_review.py <video-catalog.json> <media-directory> <new-html-path>` with an output path outside the repository. Keep review HTML, media and exported notes in the owner's private workspace.

An original requires rights clearance plus review of the exact written and encoded revisions, intended use, safety and accessibility. Bind verified captions or descriptive text and chapters to the rendition hash. For a scaling or logging recipe, verify edible quantities, cooking fat where applicable, finished yield, servings and nutrition basis before enabling the relevant capabilities in `lib/catalog/skin_release.dart`. Notes entered during review do not change member eligibility.
