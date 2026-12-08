# Private-source validation

`scripts/validate_skin_sources.py` was run against the original CSV, JSON and Desktop library. All **94 MP4s and 16 JPEGs** match their recorded SHA-256 and size. The 116 inventory rows reconcile with no extra or missing paths. One `.DS_Store` changed; the four reports match. All 94 catalog occurrences match the inventory; all 579 candidate ranges passed structural ordering and duration checks. This does not establish seek precision, timecode accuracy or approval. The result is retained locally as `~/YouCan-recovery/reconciliation-final.json`.

| Videos | Editorial decision and technical guard |
|---|---|
| V001, V041 | Keep hot steam and eye paste out of member guides and coaching; no released occurrence, recommendation needs a reviewed routine rule. |
| V003/V018 and V086/V094 | Separate inventory identities and hashes. No approval inheritance. |
| V017/V048 | Topical and edible routes remain distinct. No conversion to drink or use in a routine. |
| V044 | ~127 kcal whole modeled mixture is conditional only; no member value or diary entry. |
| V052 | Oats and suji are audited observations. Confirm ingredient/allergen identity, edible base, yield and cooking fat before approval or logging. |
| V053 | Audio claim remains withheld. Requires complete AV review. |
| V064 | Board’s 450 kcal/15 g protein values are source claims only. |
| V072 | Bread, dairy and pistachio make unchecked exclusion ineligible. Verify wheat, dairy and tree-nut data before release. |
| V079 | No inferred spice amounts. |
| V081 | Seven beverage variants, not a balanced seven-day plan. Revalidate encoded day boundaries before release. |
| V086 | Silent video would need reviewed descriptive text. No audio/caption control for silent media. |

The command checks paths, hashes, duplicate file/occurrence IDs, source-to-catalog links and structural candidate ranges. It produces a private report and does not fetch URLs or create release assets. Validated recipe-unit import, review tooling and final encoded frame verification remain separate work.
