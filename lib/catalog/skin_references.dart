import '../models/skin_nutrition.dart';

// Original reference articles based on public guidance. These are general
// education, not signed lessons, product labels, diet plans or coaching inputs.
final skinReferences = List<SkinLesson>.unmodifiable([
  _reference(
    'daily-care',
    SkinCategory.routines,
    ContentRoute.routine,
    'Make sense of a morning and evening routine',
    'Identify the basic roles of products you already use and lay out your own AM and PM checklist.',
    'morning routine evening skin type oily dry balanced combination sensitive cleanse cleanser moisturizer sunscreen post workout',
    'American Academy of Dermatology · Order of application',
    'https://www.aad.org/public/everyday-care/skin-care-basics/care/apply-skin-care-certain-order',
    [
      (
        'Take stock',
        'Gather the products you already use and read their labels. Write down which are cleansers, which moisturize, which provide sun protection, and which have instructions from a clinician.',
      ),
      (
        'Separate morning and evening',
        'Make two lists. Copy timing and directions from the package or your clinician. Sun protection belongs in the daytime discussion; a prescribed product follows its own directions.',
      ),
      (
        'Keep your checklist manageable',
        'Start by tracking the care you already do. Oiliness, dryness and sensitivity describe different experiences; a checklist is not a skin assessment or a reason to add a new treatment.',
      ),
    ],
  ),
  _reference(
    'product-label',
    SkinCategory.products,
    ContentRoute.product,
    'Read a cleanser, moisturizer or sunscreen label',
    'Tell product types apart and identify the information that actually matters on your package.',
    'cleanser moisturizer sunscreen spf serum toner exfoliant lip care body care fragrance',
    'American Academy of Dermatology · Choosing sunscreen',
    'https://www.aad.org/public/everyday-care/sun-protection/shade-clothing-sunscreen/how-to-select-sunscreen',
    [
      (
        'Identify the job',
        'A cleanser is used to remove material from the skin. A moisturizer helps limit water loss. A sunscreen has a sun protection label. A serum or toner is a product format, not evidence that it is necessary.',
      ),
      (
        'Read the actual directions',
        'Check the application area, warnings, and whether to rinse or leave the product on. Similar names or packaging do not mean two products share the same directions.',
      ),
      (
        'Compare cleanser labels',
        'Look for where the cleanser can be used, whether it removes makeup, and how it should be rinsed. Check any fragrance and exfoliating ingredients against products you already use.',
      ),
      (
        'Compare moisturizer labels',
        'Check whether the directions are for the face, body or another area. Gel, lotion, cream and ointment describe different product formats. A format name does not tell you whether a product contains fragrance or has sun protection.',
      ),
      (
        'Know what to compare',
        'For sunscreen, the AAD recommends checking for broad-spectrum coverage, SPF 30 or higher and water resistance. Use the directions on your own package; a texture or finish does not tell you how much UV protection it provides.',
      ),
    ],
  ),
  _reference(
    'wash-off',
    SkinCategory.commercial,
    ContentRoute.topical,
    'Wash-off and leave-on masks',
    'A label-reading guide for optional face masks, without recommendations for specific products.',
    'sheet mask clay face masks contact time label',
    'American Academy of Dermatology · Facial masks and skin care',
    'https://www.aad.org/public/everyday-care/skin-care-secrets/routine/facial-masks-and-skin-care',
    [
      (
        'Find the removal instructions',
        'Look for explicit instructions on whether to rinse, peel or remove a sheet, and what to do with any residue. Never infer timing from a video of another product.',
      ),
      (
        'Check what overlaps',
        'Compare the ingredients with products you already use. Adding another exfoliating product can increase irritation. A mask is optional and does not replace everyday care.',
      ),
      (
        'Recognize a reason to stop',
        'Burning, itching or stinging is not a sign a mask is working. Remove the product and stop using it if it irritates your skin.',
      ),
    ],
  ),
  _reference(
    'kitchen-and-skin',
    SkinCategory.homemade,
    ContentRoute.topical,
    'Why kitchen ingredients are different on skin',
    'Evaluate DIY mask claims without copying an unverified preparation.',
    'homemade mask food topical citrus raw milk irritation',
    'DermNet · Phytophotodermatitis',
    'https://dermnetnz.org/topics/phytophotodermatitis',
    [
      (
        'Check the route',
        'Something familiar in a drink does not automatically belong on the skin. Some plant juices, including some citrus juices, can react with sunlight after skin contact.',
      ),
      (
        'Separate a claim from evidence',
        'Lighting, filters and differences between before-and-after photos cannot establish a treatment effect. A clip also cannot establish safe contact time or storage.',
      ),
    ],
  ),
  _reference(
    'meal-building',
    SkinCategory.plans,
    ContentRoute.food,
    'Build a flexible meal outline',
    'Use food groups to plan meals around your usual foods, schedule and budget.',
    'diet plan balanced plate india indian breakfast lunch dinner affordable dal roti',
    'ICMR–National Institute of Nutrition · Dietary Guidelines for Indians',
    'https://www.nin.res.in/dietaryguidelines/pdfjs/locale/DGI_2024.pdf#page=18',
    [
      (
        'Start with dishes you already make',
        'List a few meals you can cook and afford. For each, check which food groups are represented. For example, rice, dal and a vegetable dish each play a different role.',
      ),
      (
        'Plan a practical substitution',
        'Choose an alternative from a similar food group based on what you can buy and tolerate. Use the whole day to think about variety rather than treating any single meal as a prescription.',
      ),
      (
        'Leave portions personal',
        'This is a planning exercise without calorie or gram targets. Medical, growth and other individual dietary needs may call for advice from a qualified professional.',
      ),
    ],
  ),
  _reference(
    'recipe-measurement',
    SkinCategory.food,
    ContentRoute.food,
    'Measure a home recipe and its servings',
    'Turn a batch into repeatable portions without mistaking an estimate for a measurement.',
    'recipe portion kitchen scale edible weight yield serving cooking fat',
    'USDA · FoodData Central data documentation',
    'https://fdc.nal.usda.gov/data-documentation/',
    [
      (
        'Write down what goes in',
        'Tare your bowl before weighing ingredients. Note whether the weight is raw or cooked, and weigh the amount actually used. Record oil separately rather than leaving it out of your notes.',
      ),
      (
        'Weigh what comes out',
        'Weigh the finished edible batch with the container weight removed. If you split it into equal portions, divide the finished weight by the number of portions. Otherwise weigh each portion.',
      ),
      (
        'Keep estimates separate',
        'Match food data to the same ingredient and preparation state. If you do not know an amount or how much cooking oil remains in the dish, mark it unknown; do not enter zero.',
      ),
    ],
  ),
  _reference(
    'drink-labels',
    SkinCategory.drinks,
    ContentRoute.drink,
    'Compare drinks by ingredients and serving size',
    'Look past the name and compare what goes into a drink and how much you actually pour.',
    'hydration smoothie juice added sugar water fruit beverage glow drinks',
    'CDC · Rethink your drink',
    'https://www.cdc.gov/healthy-weight-growth/rethink-your-drink/index.html',
    [
      (
        'Check the base',
        'Write down whether a drink starts with water, milk, juice or another base. Record what is added. Plain water or unsweetened sparkling water are options if you want a drink without added sugar.',
      ),
      (
        'Compare equal amounts',
        'On packaged drinks, check the serving size and added sugars together. The amount in the bottle may differ from one listed serving. For homemade drinks, note the total batch and the portion you pour.',
      ),
      (
        'Treat “glow” as a category name',
        'A drink name does not tell you its nutritional values or predict a skincare outcome.',
      ),
    ],
  ),
  _reference(
    'oats',
    SkinCategory.ingredients,
    ContentRoute.food,
    'Oats: rolled, quick and steel-cut',
    'Recognize common oat labels and know what to compare when choosing an ingredient.',
    'oats oatmeal porridge jai जई rolled steel cut quick gluten wheat allergen',
    'FDA · Gluten and food labeling',
    'https://www.fda.gov/food/nutrition-education-resources-materials/gluten-and-food-labeling',
    [
      (
        'Identify the form',
        'Rolled oats are flattened. Steel-cut oats are cut into pieces. Quick oats are processed for faster cooking. Check the package directions when substituting, as texture and cooking times differ.',
      ),
      (
        'Read the package for exclusions',
        'An oat ingredient name is not proof that a product meets a gluten-free standard. Look for the applicable package claim when avoiding gluten, and check other ingredients in any flavored mix.',
      ),
    ],
  ),
]);

SkinLesson _reference(
  String id,
  SkinCategory category,
  ContentRoute route,
  String title,
  String summary,
  String keywords,
  String source,
  String url,
  List<(String, String)> sections,
) => SkinLesson(
  id: 'reference:$id',
  category: category,
  name: title,
  format: LessonFormat.written,
  isReferenceArticle: true,
  route: route,
  detail: summary,
  searchTerms: keywords,
  reference: (source, url),
  steps: [
    for (final (index, (heading, body)) in sections.indexed)
      LessonStep(index: index, label: heading, description: body, amounts: ''),
  ],
);
