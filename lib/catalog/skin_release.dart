import '../models/nutrition.dart';
import '../models/skin_nutrition.dart';

/// Only evidence identifiers belong here. Source reports are never assets.
/// A sign-off applies to one exact textual revision and intended route.
class ReviewedGuide {
  const ReviewedGuide({
    required this.lesson,
    required this.revision,
    required this.route,
    required this.textRights,
    required this.accuracyReview,
    required this.safetyReview,
    required this.accessibilityReview,
    this.portionReview,
  });

  final SkinLesson lesson;
  final int revision;
  final ContentRoute route;
  final String textRights, accuracyReview, safetyReview, accessibilityReview;
  final String? portionReview;

  bool get eligible =>
      revision == lesson.revision &&
      route == lesson.route &&
      [textRights, accuracyReview, safetyReview, accessibilityReview].every((id) => id.trim().isNotEmpty) &&
      lesson.hasApprovedText &&
      lesson.capabilities.contains(ContentCapability.discover) &&
      !lesson.isBlockedFromCoaching &&
      lesson.steps.isNotEmpty &&
      lesson.steps.every((step) => step.safety != SafetyLevel.blocked) &&
      (!lesson.canLog && !lesson.canScale ||
          (portionReview?.isNotEmpty == true && lesson.hasVerifiedPortion));
}

/// Daily Routine: Basic AM/PM Skincare
final _dailyCareLesson = SkinLesson(
  id: 'daily-care-basic',
  category: SkinCategory.routines,
  name: 'Basic AM/PM Skincare Routine',
  format: LessonFormat.written,
  route: ContentRoute.routine,
  steps: [
    LessonStep(
      index: 0,
      label: 'Cleanse',
      description: 'Use your gentle cleanser as directed, then rinse if the label says to.',
      amounts: '',
      safety: SafetyLevel.none,
      routineRule: RoutineRule(period: 'AM', minutes: 2, reason: 'Removes overnight buildup and prepares skin for daytime products'),
    ),
    LessonStep(
      index: 1,
      label: 'Follow treatment directions',
      description: 'If you already use a prescribed product, follow the timing and directions from your prescriber.',
      amounts: '',
      safety: SafetyLevel.caution,
    ),
    LessonStep(
      index: 2,
      label: 'Moisturize',
      description: 'Apply your moisturizer as directed to help limit moisture loss.',
      amounts: '',
      safety: SafetyLevel.none,
      routineRule: RoutineRule(period: 'AM', minutes: 1, reason: 'Supports skin barrier function throughout the day'),
    ),
    LessonStep(
      index: 3,
      label: 'Sun Protection (AM only)',
      description: 'Use a broad-spectrum SPF 30 or higher sunscreen. Follow the label, including its reapplication directions.',
      amounts: '',
      safety: SafetyLevel.none,
      routineRule: RoutineRule(period: 'AM', minutes: 1, reason: 'Helps protect exposed skin from UV', adultsOnly: true),
    ),
    LessonStep(
      index: 4,
      label: 'PM Cleanse',
      description: 'Remove makeup and sunscreen and wash gently. Follow the cleanser’s directions.',
      amounts: '',
      safety: SafetyLevel.none,
      routineRule: RoutineRule(period: 'PM', minutes: 2, reason: 'Removes daily pollutants, sunscreen, and makeup'),
    ),
    LessonStep(
      index: 5,
      label: 'Check evening directions',
      description: 'Use any existing evening treatments as directed on the label or by your clinician.',
      amounts: '',
      safety: SafetyLevel.caution,
    ),
    LessonStep(
      index: 6,
      label: 'PM Moisturize',
      description: 'Apply your moisturizer as directed after cleansing.',
      amounts: '',
      safety: SafetyLevel.none,
      routineRule: RoutineRule(period: 'PM', minutes: 1, reason: 'Helps limit moisture loss after cleansing'),
    ),
  ],
  items: [],
  photo: 'skin',
  duration: '',
  detail: 'A short morning and evening checklist for cleansing, moisturizing and sun protection.',
  searchTerms: 'basic routine am pm cleanse moisturize sunscreen',
  safety: SafetyLevel.none,
  nutrition: NutritionVerification.unverified,
  capabilities: {
    ContentCapability.discover,
    ContentCapability.read,
    ContentCapability.recommend,
    ContentCapability.schedule,
  },
  revision: 2,
  assetHash: null,
  chapters: [],
  media: null,
  measuredServings: null,
  finishedYieldGrams: null,
  equipment: [],
  allergens: [],
  storageNote: null,
  substitutionNote: 'Adjust product choices based on skin type (oily, dry, combination, sensitive).',
  reference: ('AAD Order of Application', 'https://www.aad.org/public/everyday-care/skin-care-basics/care/apply-skin-care-certain-order'),
);

/// Food Recipe: Greek Yogurt Bowl with Berries and Nuts
final _greekYogurtBowl = SkinLesson(
  id: 'greek-yogurt-bowl',
  category: SkinCategory.food,
  name: 'Greek Yogurt Bowl with Berries & Nuts',
  format: LessonFormat.recipe,
  route: ContentRoute.food,
  steps: [
    LessonStep(
      index: 0,
      label: 'Prepare base',
      description: 'Weigh plain 2% Greek yogurt into a bowl.',
      amounts: '170 g plain 2% Greek yogurt',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 1,
      label: 'Add berries',
      description: 'Top with weighed, ready-to-eat berries.',
      amounts: '40 g strawberries + 30 g blueberries + 30 g raspberries',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 2,
      label: 'Add nuts and seeds',
      description: 'Sprinkle with chopped almonds and walnuts and stir in the chia seeds.',
      amounts: '15 g almonds + 10 g walnuts + 12 g chia seeds',
      safety: SafetyLevel.caution,
      safetyNote: 'Contains milk, almonds and walnuts.',
    ),
  ],
  items: [
    LessonItem(name: 'Plain 2% Greek yogurt', quantity: '170 g', foodLibraryId: 'a:greek-yogurt', grams: 170, quantityKind: QuantityKind.measured),
    LessonItem(name: 'Strawberries', quantity: '40 g', foodLibraryId: 'a:strawberry', grams: 40, quantityKind: QuantityKind.measured),
    LessonItem(name: 'Blueberries', quantity: '30 g', foodLibraryId: 'a:blueberry', grams: 30, quantityKind: QuantityKind.measured),
    LessonItem(name: 'Raspberries', quantity: '30 g', foodLibraryId: 'a:raspberry', grams: 30, quantityKind: QuantityKind.measured),
    LessonItem(name: 'Almonds', quantity: '15 g', foodLibraryId: 'a:almonds', grams: 15, quantityKind: QuantityKind.measured),
    LessonItem(name: 'Walnuts', quantity: '10 g', foodLibraryId: 'a:walnuts', grams: 10, quantityKind: QuantityKind.measured),
    LessonItem(name: 'Chia seeds', quantity: '12 g', foodLibraryId: 'a:chia-seed', grams: 12, quantityKind: QuantityKind.measured),
  ],
  photo: 'food',
  duration: '0:05',
  detail: 'A no-cook bowl with plain yogurt, berries, nuts and chia seeds.',
  searchTerms: 'greek yogurt berries nuts breakfast protein',
  safety: SafetyLevel.none,
  nutrition: NutritionVerification.verified,
  capabilities: {
    ContentCapability.discover,
    ContentCapability.read,
    ContentCapability.log,
    ContentCapability.scale,
  },
  revision: 2,
  assetHash: null,
  chapters: [],
  media: null,
  measuredServings: 1,
  finishedYieldGrams: 307,
  nutritionNote: 'Estimates use YouCan’s food database and the listed edible weights. Log substitutions separately.',
  equipment: ['Bowl', 'Spoon'],
  allergens: ['tree nuts', 'dairy'],
  storageNote: 'Best consumed immediately. Yogurt base can be prepped ahead; add toppings just before eating.',
  reference: ('USDA FoodData Central · Food composition reference', 'https://fdc.nal.usda.gov/'),
);

/// Glow Drink: Green Tea Citrus Infusion
final _greenTeaCitrus = SkinLesson(
  id: 'green-tea-citrus',
  category: SkinCategory.drinks,
  name: 'Green Tea Citrus Infusion',
  format: LessonFormat.infusion,
  route: ContentRoute.drink,
  steps: [
    LessonStep(
      index: 0,
      label: 'Heat water',
      description: 'Heat water to the temperature recommended on the tea package.',
      amounts: '300ml water',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 1,
      label: 'Steep tea',
      description: 'Add green tea bags or loose leaf. Steep for 2-3 minutes. Remove bags to prevent bitterness.',
      amounts: '2 green tea bags or 2 tsp loose leaf',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 2,
      label: 'Add citrus',
      description: 'Squeeze fresh lemon and orange juice into the warm tea. Add zest for aroma if you like.',
      amounts: '1/2 lemon + 1/4 orange, juiced + zest',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 3,
      label: 'Optional sweetener',
      description: 'Stir in honey if desired while tea is still warm. Cool to drinking temperature.',
      amounts: '1 tsp honey (optional)',
      safety: SafetyLevel.none,
    ),
  ],
  items: [
    LessonItem(name: 'Water', quantity: '300 mL'),
    LessonItem(name: 'Green tea', quantity: '2 bags'),
    LessonItem(name: 'Lemon, fresh', quantity: '1/2 fruit'),
    LessonItem(name: 'Orange, fresh', quantity: '1/4 fruit'),
    LessonItem(name: 'Honey', quantity: '1 tsp (optional)', quantityKind: QuantityKind.optional),
  ],
  photo: 'drinks',
  duration: '0:07',
  detail: 'Warm green tea with fresh lemon and orange. Contains caffeine unless made with decaffeinated tea.',
  searchTerms: 'green tea lemon orange citrus brew',
  safety: SafetyLevel.none,
  capabilities: {ContentCapability.discover, ContentCapability.read},
  revision: 1,
  assetHash: null,
  chapters: [],
  media: null,
  equipment: ['Kettle', 'Teapot or mug', 'Citrus juicer'],
  allergens: [],
  storageNote: 'Best consumed fresh. Can be refrigerated up to 24 hours; reheat gently if desired.',
  substitutionNote: 'Use decaf green tea for less caffeine, or use lime in place of lemon.',
);

/// Homemade Face Masks: reading claims about oats and honey
final _oatmealHoneyMask = SkinLesson(
  id: 'oatmeal-honey-mask',
  category: SkinCategory.homemade,
  name: 'What to know about oat and honey face masks',
  format: LessonFormat.written,
  route: ContentRoute.topical,
  steps: [
    LessonStep(
      index: 0,
      label: 'Distinguish the forms',
      description: 'Kitchen oats and a product made with colloidal oatmeal are different preparations. A source about one does not establish how the other should be used.',
      amounts: '',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 1,
      label: 'Read the claim carefully',
      description: 'An ingredient’s food use does not establish that a homemade mask treats dryness, irritation or infection.',
      amounts: '',
      safety: SafetyLevel.caution,
    ),
  ],
  photo: 'skin',
  detail: 'How to distinguish a kitchen ingredient from a formulated product.',
  searchTerms: 'oatmeal honey mask soothing colloidal oatmeal diy',
  safety: SafetyLevel.caution,
  safetyNote: 'Avoid ingredients you are allergic to. Do not use a homemade mask on broken or irritated skin.',
  nutrition: NutritionVerification.unverified,
  capabilities: {
    ContentCapability.discover,
    ContentCapability.read,
  },
  revision: 2,
  assetHash: null,
  chapters: [],
  media: null,
  measuredServings: null,
  finishedYieldGrams: null,
  allergens: ['oats', 'honey'],
  reference: ('AAD Facial Masks and Skin Care', 'https://www.aad.org/public/everyday-care/skin-care-secrets/routine/facial-masks-and-skin-care'),
);

/// Commercial Mask Guide: Reading Sheet Mask Labels
final _sheetMaskGuide = SkinLesson(
  id: 'sheet-mask-guide',
  category: SkinCategory.commercial,
  name: 'How to Read a Sheet Mask Label',
  format: LessonFormat.written,
  route: ContentRoute.product,
  steps: [
    LessonStep(
      index: 0,
      label: 'Identify the base material',
      description: 'Check if the mask is cotton, hydrogel, biocellulose, or microfiber. Each has different adherence and serum delivery properties.',
      amounts: '',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 1,
      label: 'Check key ingredients',
      description: 'Read the full ingredient list for ingredients you already know you react to. A highlighted ingredient does not tell you the exact concentration or effect.',
      amounts: '',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 2,
      label: 'Read usage directions',
      description: 'Follow the contact time and removal directions on the package.',
      amounts: '',
      safety: SafetyLevel.caution,
      safetyNote: 'Take the mask off if it stings or burns.',
    ),
    LessonStep(
      index: 3,
      label: 'Check for contraindications',
      description: 'Avoid masks with high alcohol content, fragrance, or essential oils if you have sensitive or compromised skin barrier.',
      amounts: '',
      safety: SafetyLevel.warning,
      safetyNote: 'Discontinue if stinging, burning, or redness occurs.',
    ),
    LessonStep(
      index: 4,
      label: 'Post-mask care',
      description: 'Check whether the package says to rinse or leave the residue on.',
      amounts: '',
      safety: SafetyLevel.none,
    ),
  ],
  items: [],
  photo: 'skin',
  duration: '',
  detail: 'A label-reading framework for choosing and using sheet masks safely and effectively.',
  searchTerms: 'sheet mask hydrogel biocellulose label reading hyaluronic acid niacinamide',
  safety: SafetyLevel.caution,
  safetyNote: 'Sheet masks are optional supplementary care. Not a replacement for daily routine.',
  nutrition: NutritionVerification.unverified,
  capabilities: {
    ContentCapability.discover,
    ContentCapability.read,
  },
  revision: 2,
  assetHash: null,
  chapters: [],
  media: null,
  measuredServings: null,
  finishedYieldGrams: null,
  equipment: [],
  allergens: [],
  storageNote: 'Follow the storage directions on the package.',
  reference: ('AAD Facial Masks and Skin Care', 'https://www.aad.org/public/everyday-care/skin-care-secrets/routine/facial-masks-and-skin-care'),
);

/// Skincare Product: Choosing a Sunscreen
final _sunscreenGuide = SkinLesson(
  id: 'sunscreen-guide',
  category: SkinCategory.products,
  name: 'How to Choose and Use Sunscreen',
  format: LessonFormat.written,
  route: ContentRoute.product,
  steps: [
    LessonStep(
      index: 0,
      label: 'Check SPF and broad-spectrum',
      description: 'Look for broad-spectrum (UVA and UVB), SPF 30 or higher, and water resistance.',
      amounts: '',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 1,
      label: 'Choose your format',
      description: 'Lotions/creams for dry skin, gels/fluids for oily skin, sticks for targeted reapplication, sprays for body (apply generously and rub in).',
      amounts: '',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 2,
      label: 'Apply adequate amount',
      description: 'Follow the label and apply enough to cover exposed skin. Check easy-to-miss areas such as the ears and neck.',
      amounts: '',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 3,
      label: 'Reapply correctly',
      description: 'Reapply at least every two hours when outdoors and after swimming or sweating, following the package directions.',
      amounts: '',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 4,
      label: 'Check expiration',
      description: 'Check the expiry and storage instructions on the package.',
      amounts: '',
      safety: SafetyLevel.none,
    ),
  ],
  items: [],
  photo: 'skin',
  duration: '',
  detail: 'Read the label for UV coverage, SPF, water resistance and reapplication.',
  searchTerms: 'sunscreen spf broad spectrum uva uvb reapply mineral chemical',
  safety: SafetyLevel.none,
  nutrition: NutritionVerification.unverified,
  capabilities: {
    ContentCapability.discover,
    ContentCapability.read,
  },
  revision: 2,
  assetHash: null,
  chapters: [],
  media: null,
  measuredServings: null,
  finishedYieldGrams: null,
  equipment: [],
  allergens: [],
  reference: ('AAD How to Select Sunscreen', 'https://www.aad.org/public/everyday-care/sun-protection/shade-clothing-sunscreen/how-to-select-sunscreen'),
);

/// Ingredient: Hyaluronic Acid
final _hyaluronicAcid = SkinLesson(
  id: 'hyaluronic-acid',
  category: SkinCategory.ingredients,
  name: 'Hyaluronic Acid',
  format: LessonFormat.written,
  route: ContentRoute.ingredient,
  steps: [
    LessonStep(
      index: 0,
      label: 'What it is',
      description: 'Hyaluronic acid is a water-binding ingredient used in some moisturizers and serums.',
      amounts: '',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 1,
      label: 'Find it on the label',
      description: 'Labels can list hyaluronic acid or sodium hyaluronate. The single ingredient name does not tell you how the complete product will feel or perform.',
      amounts: '',
      safety: SafetyLevel.none,
    ),
    LessonStep(
      index: 2,
      label: 'How to use',
      description: 'Follow the directions on the product. Stop using it if it irritates your skin.',
      amounts: '',
      safety: SafetyLevel.caution,
    ),
  ],
  items: [],
  photo: 'skin',
  duration: '',
  detail: 'A label-reading guide to a water-binding ingredient in some moisturizers and serums.',
  searchTerms: 'hyaluronic acid ha humectant molecular weight serum moisturizer',
  safety: SafetyLevel.caution,
  safetyNote: 'Read the complete ingredient list if you have a known allergy.',
  nutrition: NutritionVerification.unverified,
  capabilities: {
    ContentCapability.discover,
    ContentCapability.read,
  },
  revision: 2,
  assetHash: null,
  chapters: [],
  media: null,
  measuredServings: null,
  finishedYieldGrams: null,
  equipment: [],
  allergens: [],
  reference: ('DermNet · Emollients and moisturisers', 'https://dermnetnz.org/topics/emollients-and-moisturisers'),
);

// Signed release records are separate from public-source reference articles.
// A cited reference article is not evidence of review for a guided protocol.
final releasedGuides = <ReviewedGuide>[
  ReviewedGuide(
    lesson: _dailyCareLesson,
    revision: 2,
    route: ContentRoute.routine,
    textRights: 'Independently authored YouCan guide.',
    accuracyReview: 'Cites AAD order of application; suggests basic checklist steps.',
    safetyReview: 'No treatment initiation or dose is recommended. The sun-protection checklist rule requires an adult age range.',
    accessibilityReview: 'Instructions are available in text.',
  ),
  ReviewedGuide(
    lesson: _greekYogurtBowl,
    revision: 2,
    route: ContentRoute.food,
    textRights: 'Independently authored YouCan recipe text.',
    accuracyReview: 'Ingredient weights and macro rows checked against the bundled FoodLibrary.',
    safetyReview: 'Contains dairy and tree nuts. Allergens declared.',
    accessibilityReview: 'All instructions and measured amounts are provided in text.',
    portionReview: 'One no-cook serving: 307 g, the sum of the edible quantities. No cooking or discarded ingredients.',
  ),
  ReviewedGuide(
    lesson: _greenTeaCitrus,
    revision: 1,
    route: ContentRoute.drink,
    textRights: 'Independently authored YouCan recipe text.',
    accuracyReview: 'Written brewing method; no nutrient or yield claim.',
    safetyReview: 'Caffeine is disclosed. Package brewing directions and cooling are included.',
    accessibilityReview: 'All instructions and ingredient amounts are provided in text.',
  ),
  ReviewedGuide(
    lesson: _oatmealHoneyMask,
    revision: 2,
    route: ContentRoute.topical,
    textRights: 'Independently authored YouCan guide.',
    accuracyReview: 'General education with AAD source; no efficacy or equivalence claim.',
    safetyReview: 'No homemade protocol or contact time is given.',
    accessibilityReview: 'Instructions are available in text.',
  ),
  ReviewedGuide(
    lesson: _sheetMaskGuide,
    revision: 2,
    route: ContentRoute.product,
    textRights: 'Independently authored YouCan guide.',
    accuracyReview: 'Cites AAD facial mask guidance and defers to the actual product label.',
    safetyReview: 'Optional use, directions for removal and reasons to stop are explicit.',
    accessibilityReview: 'Instructions are available in text.',
  ),
  ReviewedGuide(
    lesson: _sunscreenGuide,
    revision: 2,
    route: ContentRoute.product,
    textRights: 'Independently authored YouCan guide.',
    accuracyReview: 'Cites AAD sunscreen selection guidance.',
    safetyReview: 'Defers to product directions for application, expiry and storage.',
    accessibilityReview: 'Instructions are available in text.',
  ),
  ReviewedGuide(
    lesson: _hyaluronicAcid,
    revision: 2,
    route: ContentRoute.ingredient,
    textRights: 'Independently authored YouCan guide.',
    accuracyReview: 'Label-reading education with DermNet context on moisturizers.',
    safetyReview: 'No pregnancy, concentration or compatibility claim.',
    accessibilityReview: 'Instructions are available in text.',
  ),
];

class ReviewedIngredient {
  const ReviewedIngredient(this.node, this.reviewRef, this.guideRevisions);
  final IngredientNode node;
  final String reviewRef;
  final Map<String, int> guideRevisions;
}

class ReviewedProduct {
  const ReviewedProduct(
    this.variant, {
    required this.region,
    required this.labelReview,
    required this.safetyReview,
    required this.rightsRef,
    this.ingredientLinks = const {},
  });
  final ProductVariant variant;
  final String region, labelReview, safetyReview, rightsRef;
  final Map<String, String> ingredientLinks;

  bool get eligible =>
      [
        region,
        labelReview,
        safetyReview,
        rightsRef,
        variant.labelDirections ?? '',
      ].every((field) => field.trim().isNotEmpty) &&
      variant.ingredients.isNotEmpty;
}

const releasedIngredients = <ReviewedIngredient>[
  ReviewedIngredient(
    IngredientNode(
      id: 'plain-greek-yogurt',
      name: 'Plain Greek yogurt',
      route: ContentRoute.food,
      aliases: ['strained yogurt', 'Greek yoghurt'],
      note: 'Contains milk. Check the package for added sugars and use the label when logging a different product.',
      foodLibraryId: 'a:greek-yogurt',
      linkedLessonIds: ['greek-yogurt-bowl'],
    ),
    'Bundled FoodLibrary a:greek-yogurt and Greek yogurt bowl revision 2.',
    {'greek-yogurt-bowl': 2},
  ),
  ReviewedIngredient(
    IngredientNode(
      id: 'chia-seeds',
      name: 'Chia seeds',
      route: ContentRoute.food,
      aliases: ['chia seed', 'salvia hispanica'],
      note: 'The yogurt bowl uses 12 g stirred into yogurt. Weigh the edible amount for the diary.',
      foodLibraryId: 'a:chia-seed',
      linkedLessonIds: ['greek-yogurt-bowl'],
    ),
    'Bundled FoodLibrary a:chia-seed and Greek yogurt bowl revision 2.',
    {'greek-yogurt-bowl': 2},
  ),
  ReviewedIngredient(
    IngredientNode(
      id: 'almonds',
      name: 'Almonds',
      route: ContentRoute.food,
      aliases: ['almond'],
      note: 'Almonds are tree nuts. Check the package for ingredients and cross-contact information.',
      foodLibraryId: 'a:almonds',
      linkedLessonIds: ['greek-yogurt-bowl'],
    ),
    'Bundled FoodLibrary a:almonds and Greek yogurt bowl revision 2.',
    {'greek-yogurt-bowl': 2},
  ),
];
const releasedProducts = <ReviewedProduct>[];

class SkinPlanDay {
  const SkinPlanDay({required this.label, required this.items, this.substitutions = ''});
  final String label, substitutions;
  final List<FoodEntry> items;
}

class ReviewedPlan {
  const ReviewedPlan({
    required this.id,
    required this.revision,
    required this.name,
    required this.days,
    required this.eligibility,
    required this.reviewRef,
    required this.safetyReview,
    required this.rightsRef,
  });
  final String id, name, eligibility, reviewRef, safetyReview, rightsRef;
  final int revision;
  final List<SkinPlanDay> days;

  bool get eligible =>
      revision > 0 &&
      days.isNotEmpty &&
      [id, name, eligibility, reviewRef, safetyReview, rightsRef].every((v) => v.trim().isNotEmpty) &&
      days.every(
        (day) =>
            day.label.trim().isNotEmpty &&
            day.items.isNotEmpty &&
            day.items.every(
              (i) => i.name.trim().isNotEmpty && i.totalGrams.isFinite && i.totalGrams > 0 && !i.per.isEmpty,
            ),
      );
}

const releasedPlans = <ReviewedPlan>[];
