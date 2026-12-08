// Unpublished historical drafts used only as test data. No publication approval.
import 'package:youcan/models/skin_nutrition.dart';
import 'package:youcan/services/skin_catalog.dart';

SkinCatalog sampleCatalog() {
  final lessons = <SkinLesson>[];
  final ingredients = <IngredientNode>[];
  final products = <ProductVariant>[];
  // ========== DAILY ROUTINES ==========
  lessons.add(
    SkinLesson(
      id: 'morning_simple',
      category: SkinCategory.routines,
      name: 'A Simple Morning Routine',
      format: LessonFormat.written,
      route: ContentRoute.routine,
      detail: 'Three optional steps — cleanse, moisturize, protect',
      searchTerms: 'daily routines morning am gentle cleansing cleanse moisturize moisturizer sunscreen skin',
      safety: SafetyLevel.none,
      capabilities: {
        ContentCapability.discover,
        ContentCapability.read,
        ContentCapability.recommend,
        ContentCapability.schedule,
      },
      steps: [
        LessonStep(
          index: 0,
          label: 'Gentle cleanse',
          description:
              'If cleansing is part of your morning routine, use a mild product you tolerate and follow its directions.',
          amounts: 'Cleanser · Follow label',
          safety: SafetyLevel.none,
        ),
        LessonStep(
          index: 1,
          label: 'Moisturize',
          description: 'Choose a moisturizer you already tolerate and follow its directions.',
          amounts: 'Moisturizer · Follow label',
          safety: SafetyLevel.none,
        ),
        LessonStep(
          index: 2,
          label: 'Sun protection',
          description:
              'Follow your chosen sunscreen\'s directions and use other forms of sun protection as appropriate.',
          amounts: 'Sunscreen · Check label',
          safety: SafetyLevel.caution,
          safetyNote: 'Reapply as directed. Not a substitute for shade or clothing.',
        ),
      ],
      items: [
        LessonItem(
          name: 'Cleanser',
          quantity: 'Follow the label',
          isProduct: true,
          labelDirections: 'Apply to wet face, rinse',
        ),
        LessonItem(
          name: 'Moisturizer',
          quantity: 'Follow the label',
          isProduct: true,
          labelDirections: 'Apply to face and neck',
        ),
        LessonItem(
          name: 'Sun protection',
          quantity: 'Follow the label',
          isProduct: true,
          labelDirections: 'Apply 15 min before exposure',
        ),
      ],
    ),
  );

  lessons.add(
    SkinLesson(
      id: 'evening_simple',
      category: SkinCategory.routines,
      name: 'A Simple Evening Routine',
      format: LessonFormat.written,
      route: ContentRoute.routine,
      detail: 'Two optional steps — cleanse, moisturize',
      searchTerms: 'daily routines evening pm cleanse moisturize night',
      safety: SafetyLevel.none,
      capabilities: {
        ContentCapability.discover,
        ContentCapability.read,
        ContentCapability.recommend,
        ContentCapability.schedule,
      },
      steps: [
        LessonStep(
          index: 0,
          label: 'Gentle cleanse',
          description: 'Follow the directions on your cleanser.',
          amounts: 'Cleanser · Follow label',
          safety: SafetyLevel.none,
        ),
        LessonStep(
          index: 1,
          label: 'Moisturize',
          description: 'Use a moisturizer you already tolerate.',
          amounts: 'Moisturizer · Follow label',
          safety: SafetyLevel.none,
        ),
      ],
      items: [
        LessonItem(
          name: 'Cleanser',
          quantity: 'Follow the label',
          isProduct: true,
          labelDirections: 'Apply to wet face, rinse',
        ),
        LessonItem(
          name: 'Moisturizer',
          quantity: 'Follow the label',
          isProduct: true,
          labelDirections: 'Apply to face and neck',
        ),
      ],
    ),
  );

  // ========== FOOD RECIPES ==========
  // Beetroot oats chilla — from audit (V044, V052, V079, V081)
  lessons.add(
    SkinLesson(
      id: 'beetroot_oats_chilla',
      category: SkinCategory.food,
      name: 'Beetroot Oats Chilla',
      format: LessonFormat.recipe,
      route: ContentRoute.food,
      detail: 'Contains wheat (suji) · Yield unverified',
      searchTerms:
          'beetroot oats chilla suji semolina gluten wheat ginger green chillies cumin griddle breakfast',
      safety: SafetyLevel.caution,
      safetyNote:
          'Contains wheat (suji). Yield and cooking fat unverified — scaling and logging unavailable.',
      nutrition: NutritionVerification.partial,
      nutritionNote:
          'Some ingredients in FoodLibrary. Yield and cooking fat unverified — per-serving nutrition unknown.',
      capabilities: {
        ContentCapability.discover,
        ContentCapability.read,
      }, // no scale, no log, no recommend until verified
      steps: [
        LessonStep(
          index: 0,
          label: 'See the finished chilla',
          description:
              'The source opens with the folded chilla. Confirm yield before using a serving calculator.',
          amounts: 'Study the finish · No portions inferred',
          cueIds: ['chilla_finished'],
        ),
        LessonStep(
          index: 1,
          label: 'Prepare the beetroot',
          description:
              'Beetroot is shown with ginger, green chillies and cumin. The source gives small kitchen measures before blending.',
          amounts: '1 small beetroot · 1-inch ginger · 2 green chillies · 1 tsp cumin seeds',
          cueIds: ['chilla_beetroot_prep'],
        ),
        LessonStep(
          index: 2,
          label: 'Prepare the oats',
          description:
              'The source shows ground oats and wheat semolina before mixing. Suji in this version is a wheat ingredient.',
          amounts: '1 cup instant oats · 1 cup suji (wheat semolina)',
          cueIds: ['chilla_oats_prep'],
        ),
        LessonStep(
          index: 3,
          label: 'Mix the batter',
          description:
              'Add the beetroot paste to the flour mixture. The source gives a water range. Thickness and yield need a measured kitchen test.',
          amounts: '1–2 cups water shown for the batter',
          cueIds: ['chilla_batter'],
        ),
        LessonStep(
          index: 4,
          label: 'Spread on the griddle',
          description:
              'The source spreads the red batter on the griddle. The amount of cooking fat is unspecified.',
          amounts: 'Cooking fat · Unverified',
          cueIds: ['chilla_cook'],
          safety: SafetyLevel.caution,
          safetyNote: 'Cooking fat amount unknown — nutrition per serving cannot be calculated.',
        ),
        LessonStep(
          index: 5,
          label: 'Check the cooked surface',
          description:
              'The final shots show the cooked chilla surface. Portion count and nutrition remain unverified.',
          amounts: 'Yield and nutrition · Unverified',
          cueIds: ['chilla_done'],
          safety: SafetyLevel.caution,
          safetyNote: 'Portion count unknown. Do not log to nutrition diary until yield is measured.',
        ),
      ],
      items: [
        LessonItem(name: 'Beetroot', quantity: '1 small', foodLibraryId: 'a:beetroot'),
        LessonItem(name: 'Instant oats', quantity: '1 cup', foodLibraryId: 'a:oats'),
        LessonItem(name: 'Suji (wheat semolina)', quantity: '1 cup', foodLibraryId: 'a:suji'),
        LessonItem(name: 'Ginger', quantity: '1-inch piece'),
        LessonItem(name: 'Green chillies', quantity: '2'),
        LessonItem(name: 'Cumin seeds', quantity: '1 tsp'),
        LessonItem(name: 'Water', quantity: '1–2 tbsp for blending; 1–2 cups for batter'),
        LessonItem(name: 'Salt', quantity: 'To taste'),
        LessonItem(name: 'Cooking fat', quantity: 'Unverified'),
      ],
    ),
  );

  // Apple slices — portion workflow example
  lessons.add(
    SkinLesson(
      id: 'apple_slices',
      measuredServings: 1,
      finishedYieldGrams: 100,
      category: SkinCategory.food,
      name: 'Apple Slices',
      format: LessonFormat.portion,
      route: ContentRoute.food,
      detail: 'Test fixture · measured portion example',
      searchTerms: 'apple snack portions weights test fixture',
      safety: SafetyLevel.none,
      nutrition: NutritionVerification.verified,
      nutritionNote:
          'Nutrition comes from the FoodLibrary per 100 g values for the weighed edible portion. Test fixture, not a reviewed source recipe.',
      capabilities: {
        ContentCapability.discover,
        ContentCapability.read,
        ContentCapability.scale,
        ContentCapability.log,
      },
      steps: [
        LessonStep(
          index: 0,
          label: 'Set the portion',
          description:
              'Choose a portion size in the confirmation sheet. This example demonstrates the Nutrition handoff with a weighed apple.',
          amounts: 'Apple, edible portion · 100 g per example portion',
          cueIds: ['apple_portion'],
        ),
      ],
      items: [
        LessonItem(
          name: 'Apple, edible portion',
          quantity: '100 g per example portion',
          foodLibraryId: 'a:apple',
          grams: 100,
          quantityKind: QuantityKind.measured,
        ),
      ],
    ),
  );

  // ========== GLOW DRINKS ==========
  lessons.add(
    SkinLesson(
      id: 'cucumber_mint_water',
      category: SkinCategory.drinks,
      name: 'Cucumber and Mint Water',
      format: LessonFormat.infusion,
      route: ContentRoute.drink,
      detail: 'Flavour combination · Amounts unverified',
      searchTerms: 'cucumber mint water infusion drink hydration',
      safety: SafetyLevel.none,
      nutrition: NutritionVerification.unverified,
      nutritionNote: 'Source shows variant among several infusions. Exact ratio and final yield unresolved.',
      capabilities: {ContentCapability.discover, ContentCapability.read},
      steps: [
        LessonStep(
          index: 0,
          label: 'Review the ingredients',
          description:
              'The source shows a cucumber and mint variant among several water infusions. The exact ratio and final yield are unresolved.',
          amounts: 'Cucumber · Mint · Water',
          cueIds: ['drink_ingredients'],
        ),
      ],
      items: [
        LessonItem(name: 'Cucumber', quantity: 'Unverified amount'),
        LessonItem(name: 'Mint leaves', quantity: 'Unverified amount'),
        LessonItem(name: 'Water', quantity: 'Unverified volume'),
      ],
    ),
  );

  // ========== DIET PLANS ==========
  // No reviewed plans — honest empty state
  // This category exists but has no lessons with recommend capability

  // ========== HOMEMADE FACE MASKS ==========
  lessons.add(
    SkinLesson(
      id: 'oat_honey_mask',
      category: SkinCategory.homemade,
      name: 'Oat and Honey Mask',
      format: LessonFormat.written,
      route: ContentRoute.routine,
      detail: 'Soothing kitchen mask · Patch test first',
      searchTerms: 'oat honey mask homemade face mask soothing diy',
      safety: SafetyLevel.caution,
      safetyNote: 'Patch test on inner arm 24h before face use. Honey is a potential allergen.',
      capabilities: {ContentCapability.discover, ContentCapability.read},
      steps: [
        LessonStep(
          index: 0,
          label: 'Prepare the oats',
          description: 'Grind rolled oats to a fine powder or use colloidal oatmeal.',
          amounts: '2 tbsp rolled oats (ground)',
          cueIds: ['mask_oats'],
        ),
        LessonStep(
          index: 1,
          label: 'Mix with honey',
          description: 'Combine ground oats with honey to form a spreadable paste.',
          amounts: '1 tbsp honey',
          cueIds: ['mask_mix'],
          safety: SafetyLevel.caution,
          safetyNote: 'Honey can cause allergic reactions. Patch test required.',
        ),
        LessonStep(
          index: 2,
          label: 'Apply and wait',
          description: 'Apply to clean face, avoiding eyes. Leave 10–15 minutes.',
          amounts: 'Face · Avoid eye area',
          cueIds: ['mask_apply'],
          safety: SafetyLevel.warning,
          safetyNote: 'Avoid eye area. Rinse immediately if irritation occurs.',
        ),
        LessonStep(
          index: 3,
          label: 'Rinse thoroughly',
          description: 'Remove with lukewarm water. Pat dry and follow with moisturizer.',
          amounts: 'Water · Moisturizer',
          cueIds: ['mask_rinse'],
        ),
      ],
      items: [
        LessonItem(name: 'Rolled oats', quantity: '2 tbsp (ground)', foodLibraryId: 'a:oats'),
        LessonItem(name: 'Honey', quantity: '1 tbsp', foodLibraryId: 'a:honey'),
      ],
    ),
  );

  lessons.add(
    SkinLesson(
      id: 'yogurt_turmeric_mask',
      category: SkinCategory.homemade,
      name: 'Yogurt and Turmeric Mask',
      format: LessonFormat.written,
      route: ContentRoute.routine,
      detail: 'Brightening kitchen mask · Stains fabric',
      searchTerms: 'yogurt turmeric mask homemade face mask brightening diy',
      safety: SafetyLevel.caution,
      safetyNote: 'Turmeric stains skin and fabric. Patch test. Not for sensitive/reactive skin.',
      capabilities: {ContentCapability.discover, ContentCapability.read},
      steps: [
        LessonStep(
          index: 0,
          label: 'Mix ingredients',
          description: 'Combine plain yogurt with turmeric powder.',
          amounts: '2 tbsp plain yogurt · 1/4 tsp turmeric powder',
          cueIds: ['mask_yt_mix'],
        ),
        LessonStep(
          index: 1,
          label: 'Apply carefully',
          description: 'Apply to clean face, avoiding eyes. Turmeric stains — wear old clothing.',
          amounts: 'Face · Avoid eye area',
          cueIds: ['mask_yt_apply'],
          safety: SafetyLevel.warning,
          safetyNote: 'Turmeric stains skin yellow temporarily. Avoid eyes and fabric.',
        ),
        LessonStep(
          index: 2,
          label: 'Wait and rinse',
          description: 'Leave 10 minutes. Rinse thoroughly with lukewarm water.',
          amounts: '10 minutes · Water',
          cueIds: ['mask_yt_rinse'],
        ),
      ],
      items: [
        LessonItem(name: 'Plain yogurt', quantity: '2 tbsp', foodLibraryId: 'a:plain-yogurt'),
        LessonItem(name: 'Turmeric powder', quantity: '1/4 tsp'),
      ],
    ),
  );

  // ========== COMMERCIAL FACE MASKS ==========
  lessons.add(
    SkinLesson(
      id: 'clay_mask_sheet',
      category: SkinCategory.commercial,
      name: 'Clay Mask — Label Directions',
      format: LessonFormat.written,
      route: ContentRoute.product,
      detail: 'Follow product label · Patch test',
      searchTerms: 'clay mask commercial face mask label directions kaolin bentonite',
      safety: SafetyLevel.caution,
      safetyNote: 'Follow label exactly. Patch test. Do not exceed recommended time.',
      capabilities: {ContentCapability.discover, ContentCapability.read},
      steps: [
        LessonStep(
          index: 0,
          label: 'Read the label',
          description: 'Check for allergens, recommended time, and frequency. Do not improvise.',
          amounts: 'Product · Label directions',
          cueIds: ['mask_label'],
          safety: SafetyLevel.caution,
          safetyNote: 'Label directions are the only verified guidance.',
        ),
        LessonStep(
          index: 1,
          label: 'Patch test',
          description: 'Apply small amount to inner forearm. Wait 24 hours.',
          amounts: 'Inner arm · Small amount',
          cueIds: ['mask_patch'],
        ),
        LessonStep(
          index: 2,
          label: 'Apply per label',
          description: 'Apply to clean face as directed. Avoid eyes and lips.',
          amounts: 'Face · Per label',
          cueIds: ['mask_apply'],
          safety: SafetyLevel.warning,
          safetyNote: 'Avoid eye and lip area. Do not leave on longer than label states.',
        ),
        LessonStep(
          index: 3,
          label: 'Remove and moisturize',
          description: 'Rinse thoroughly. Apply moisturizer.',
          amounts: 'Water · Moisturizer',
          cueIds: ['mask_remove'],
        ),
      ],
      items: [
        LessonItem(
          name: 'Clay mask (your product)',
          quantity: 'Per label',
          isProduct: true,
          labelDirections: 'Follow product label exactly',
        ),
      ],
    ),
  );

  // ========== SKINCARE PRODUCTS ==========
  lessons.add(
    SkinLesson(
      id: 'cleanser_basics',
      category: SkinCategory.products,
      name: 'Cleanser — How to Use',
      format: LessonFormat.written,
      route: ContentRoute.product,
      detail: 'Gentle cleansing · Follow label',
      searchTerms: 'cleanser face wash how to use gentle skin',
      safety: SafetyLevel.none,
      capabilities: {
        ContentCapability.discover,
        ContentCapability.read,
        ContentCapability.recommend,
        ContentCapability.schedule,
      },
      steps: [
        LessonStep(
          index: 0,
          label: 'Wet face',
          description: 'Use lukewarm water. Hot water can damage the skin barrier.',
          amounts: 'Lukewarm water',
          cueIds: ['cleanse_wet'],
        ),
        LessonStep(
          index: 1,
          label: 'Apply cleanser',
          description: 'Use the amount the label suggests. Massage gently 30–60 seconds.',
          amounts: 'Per label · 30–60 seconds',
          cueIds: ['cleanse_apply'],
        ),
        LessonStep(
          index: 2,
          label: 'Rinse thoroughly',
          description: 'Remove all residue. Pat dry with a clean towel.',
          amounts: 'Water · Clean towel',
          cueIds: ['cleanse_rinse'],
        ),
      ],
      items: [
        LessonItem(
          name: 'Cleanser (your product)',
          quantity: 'Per label',
          isProduct: true,
          labelDirections: 'Follow product label',
        ),
      ],
    ),
  );

  lessons.add(
    SkinLesson(
      id: 'moisturizer_basics',
      category: SkinCategory.products,
      name: 'Moisturizer — How to Use',
      format: LessonFormat.written,
      route: ContentRoute.product,
      detail: 'Hydration · Follow label',
      searchTerms: 'moisturizer cream lotion how to use hydrate skin',
      safety: SafetyLevel.none,
      capabilities: {
        ContentCapability.discover,
        ContentCapability.read,
        ContentCapability.recommend,
        ContentCapability.schedule,
      },
      steps: [
        LessonStep(
          index: 0,
          label: 'Apply to damp skin',
          description: 'Best applied within 3 minutes of rinsing. Use the label amount.',
          amounts: 'Per label · Damp skin',
          cueIds: ['moist_apply'],
        ),
        LessonStep(
          index: 1,
          label: 'Include neck',
          description: 'Extend application to neck and décolletage.',
          amounts: 'Face, neck, décolletage',
          cueIds: ['moist_neck'],
        ),
      ],
      items: [
        LessonItem(
          name: 'Moisturizer (your product)',
          quantity: 'Per label',
          isProduct: true,
          labelDirections: 'Follow product label',
        ),
      ],
    ),
  );

  lessons.add(
    SkinLesson(
      id: 'sunscreen_basics',
      category: SkinCategory.products,
      name: 'Sunscreen — How to Use',
      format: LessonFormat.written,
      route: ContentRoute.product,
      detail: 'UV protection · Follow label · Reapply',
      searchTerms: 'sunscreen spf how to use uv protection reapply',
      safety: SafetyLevel.caution,
      safetyNote: 'Sunscreen is not a substitute for shade, clothing, or avoiding peak UV.',
      capabilities: {
        ContentCapability.discover,
        ContentCapability.read,
        ContentCapability.recommend,
        ContentCapability.schedule,
      },
      steps: [
        LessonStep(
          index: 0,
          label: 'Apply generously',
          description: 'Use about 1/4 tsp for face, 1 oz for body. Apply 15 minutes before exposure.',
          amounts: '~1/4 tsp face · ~1 oz body',
          cueIds: ['spf_apply'],
        ),
        LessonStep(
          index: 1,
          label: 'Reapply',
          description: 'Every 2 hours, or after swimming/sweating/toweling.',
          amounts: 'Every 2 hours',
          cueIds: ['spf_reapply'],
        ),
        LessonStep(
          index: 2,
          label: 'Use other protection',
          description: 'Shade, hats, UPF clothing, and avoiding peak UV (10am–4pm) are essential.',
          amounts: 'Shade · Clothing · Timing',
          cueIds: ['spf_other'],
          safety: SafetyLevel.caution,
          safetyNote: 'No sunscreen blocks 100% of UV. Combine with other measures.',
        ),
      ],
      items: [
        LessonItem(
          name: 'Sunscreen (your product)',
          quantity: 'Per label',
          isProduct: true,
          labelDirections: 'Follow product label',
        ),
      ],
    ),
  );

  // ========== INGREDIENT LIBRARY ==========
  ingredients.add(
    IngredientNode(
      id: 'oats',
      name: 'Oats',
      route: ContentRoute.food,
      aliases: ['Rolled oats', 'Instant oats', 'Colloidal oatmeal'],
      note:
          'Instant oats shown in chilla source. Check exact package and handling before making gluten-related claims.',
      linkedLessonIds: ['beetroot_oats_chilla', 'oat_honey_mask'],
      foodLibraryId: 'a:oats',
    ),
  );

  ingredients.add(
    IngredientNode(
      id: 'suji',
      name: 'Suji',
      aliases: ['Semolina', 'Wheat semolina'],
      route: ContentRoute.food,
      note:
          'The chilla example uses wheat semolina. The measured recipe must retain that ingredient identity and allergen review.',
      linkedLessonIds: ['beetroot_oats_chilla'],
      foodLibraryId: 'a:suji',
    ),
  );

  ingredients.add(
    IngredientNode(
      id: 'mint',
      name: 'Mint',
      route: ContentRoute.drink,
      aliases: ['Fresh mint', 'Peppermint', 'Spearmint'],
      note: 'Shown in the drink variant. This record does not establish a topical use.',
      linkedLessonIds: ['cucumber_mint_water'],
      foodLibraryId: 'a:fresh-mint',
    ),
  );

  ingredients.add(
    IngredientNode(
      id: 'beetroot',
      name: 'Beetroot',
      route: ContentRoute.food,
      aliases: ['Beet'],
      note:
          'The chilla source shows one small beetroot. Size and edible weight need confirmation in a measured preparation.',
      linkedLessonIds: ['beetroot_oats_chilla'],
      foodLibraryId: 'a:beetroot',
    ),
  );

  ingredients.add(
    IngredientNode(
      id: 'honey',
      name: 'Honey',
      route: ContentRoute.food,
      note: 'Potential allergen. Not for infants under 1 year. Patch test for topical use.',
      linkedLessonIds: ['oat_honey_mask'],
      foodLibraryId: 'a:honey',
    ),
  );

  ingredients.add(
    IngredientNode(
      id: 'turmeric',
      name: 'Turmeric',
      route: ContentRoute.food,
      note: 'Stains skin and fabric. Curcumin content varies. Patch test. Not for sensitive/reactive skin.',
      linkedLessonIds: ['yogurt_turmeric_mask'],
    ),
  );

  ingredients.add(
    IngredientNode(
      id: 'yogurt',
      name: 'Yogurt (plain)',
      route: ContentRoute.food,
      aliases: ['Plain yogurt', 'Greek yogurt', 'Curd'],
      note: 'Contains dairy. Patch test for topical use. Greek yogurt is thicker.',
      linkedLessonIds: ['yogurt_turmeric_mask'],
      foodLibraryId: 'a:plain-yogurt',
    ),
  );

  ingredients.add(
    IngredientNode(
      id: 'cucumber',
      name: 'Cucumber',
      route: ContentRoute.food,
      note: 'Shown in drink infusion. High water content. No established topical efficacy from this source.',
      linkedLessonIds: ['cucumber_mint_water'],
      foodLibraryId: 'a:cucumber',
    ),
  );

  // ========== PRODUCTS (commercial examples) ==========
  products.add(
    ProductVariant(
      id: 'generic_clay_mask',
      name: 'Clay Mask',
      brand: 'Various',
      category: 'mask',
      ingredients: ['Kaolin', 'Bentonite', 'Water', 'Glycerin'],
      labelDirections: 'Apply thin layer. Leave 10 min. Rinse. Use 1–2×/week.',
      allergens: [],
      isFragranceFree: true,
      isEssentialOilFree: true,
    ),
  );

  products.add(
    ProductVariant(
      id: 'generic_gel_cleanser',
      name: 'Gentle Gel Cleanser',
      brand: 'Various',
      category: 'cleanser',
      ingredients: ['Water', 'Cocamidopropyl Betaine', 'Glycerin', 'Panthenol'],
      labelDirections: 'Massage onto wet skin. Rinse thoroughly.',
      allergens: [],
      isFragranceFree: true,
      isEssentialOilFree: true,
    ),
  );

  products.add(
    ProductVariant(
      id: 'generic_moisturizer',
      name: 'Daily Moisturizer',
      brand: 'Various',
      category: 'moisturizer',
      ingredients: ['Water', 'Glycerin', 'Ceramides', 'Hyaluronic Acid', 'Niacinamide'],
      labelDirections: 'Apply to face and neck morning and evening.',
      allergens: [],
      isFragranceFree: true,
      isEssentialOilFree: true,
    ),
  );

  products.add(
    ProductVariant(
      id: 'generic_spf50',
      name: 'SPF 50 Sunscreen',
      brand: 'Various',
      category: 'sunscreen',
      ingredients: ['Zinc Oxide', 'Titanium Dioxide', 'Water', 'Glycerin'],
      labelDirections: 'Apply liberally 15 min before sun. Reapply every 2 hours.',
      allergens: [],
      isFragranceFree: true,
      isEssentialOilFree: true,
    ),
  );
  return SkinCatalog.testOnly(lessons, ingredients, products);
}
