// V20 video-first editorial configuration.
//
// This file is deliberately data-only: the home, category and lesson surfaces
// read their photography, collection copy and featured lesson from here so a
// record is never promoted merely because it happens to be first in the source
// JSON. Every banner asset is a real local file documented in
// assets/skin/categories/manifest.json.

class SkinVideoSubCollection {
  const SkinVideoSubCollection({required this.title, required this.description, required this.ids});

  final String title;
  final String description;
  final List<String> ids;
}

class SkinVideoCategoryEditorial {
  const SkinVideoCategoryEditorial({
    required this.category,
    required this.label,
    required this.eyebrow,
    required this.description,
    required this.asset,
    required this.altText,
    required this.featuredId,
    required this.subCollections,
  });

  /// Exact category value used by assets/skin/video_candidates.json.
  final String category;

  /// Member-facing title. `Food recipes` becomes `Food Recipes`.
  final String label;
  final String eyebrow;
  final String description;
  final String asset;
  final String altText;

  /// Deliberately chosen lesson for the collection banner. Never `first`.
  final String featuredId;
  final List<SkinVideoSubCollection> subCollections;
}

/// The single editorial feature used by the home hero. V006 is the beetroot,
/// carrot and apple drink that matches the hero photograph; V001 (hot-bowl
/// facial steaming) is intentionally not promoted.
const skinVideoHero = (
  videoId: 'V006',
  asset: 'assets/skin/categories/glow-drinks.jpg',
  eyebrow: 'THE EVERYDAY WELLNESS EDIT',
  title: 'Small rituals.\nBetter habits.',
  description:
      'Watch real demonstrations from the YOUCAN kitchen and beauty shelf. '
      'Follow one ritual at a time, then keep only what feels like you.',
  cta: 'Start watching',
  attribution: 'Source demonstration · shared with YOUCAN permission',
);

const skinVideoFeaturedCategory = 'Glow Drinks';

const skinVideoCategories = <SkinVideoCategoryEditorial>[
  SkinVideoCategoryEditorial(
    category: 'Glow Drinks',
    label: 'Glow Drinks',
    eyebrow: 'SIP · GLOW',
    description: 'Blended drinks, warm infusions and everyday tonics, demonstrated from first pour to final glass.',
    asset: 'assets/skin/categories/glow-drinks.jpg',
    altText: 'A layered beetroot, carrot and orange drink in a tall glass with fresh beetroot and parsley on a dark slate table.',
    featuredId: 'V006',
    subCollections: [
      SkinVideoSubCollection(
        title: 'Beetroot & bright',
        description: 'Deep red blends built around beetroot, carrot and fruit.',
        ids: ['V006', 'V046', 'V048', 'V062', 'V080'],
      ),
      SkinVideoSubCollection(
        title: 'Fresh green blends',
        description: 'Leafy, herby and strained green drinks.',
        ids: ['V019', 'V029', 'V043', 'V045'],
      ),
      SkinVideoSubCollection(
        title: 'Warm infusions',
        description: 'Gentle hot drinks, spice waters and seed infusions.',
        ids: ['V003', 'V018', 'V030', 'V054'],
      ),
      SkinVideoSubCollection(
        title: 'Fruit, seeds & shakes',
        description: 'Fruit-forward blends, chia drinks and creamy shakes.',
        ids: ['V033', 'V044', 'V050', 'V059', 'V064', 'V073', 'V075', 'V081'],
      ),
    ],
  ),
  SkinVideoCategoryEditorial(
    category: 'Food recipes',
    label: 'Food Recipes',
    eyebrow: 'COOK · NOURISH',
    description: 'Everyday Indian cooking, breakfast bowls, salads and one-pot plates shown step by step.',
    asset: 'assets/skin/categories/food-recipes.jpg',
    altText: 'A stack of beetroot chilla pancakes with a bowl of green herb dip on a warm wooden board.',
    featuredId: 'V052',
    subCollections: [
      SkinVideoSubCollection(
        title: 'Bowls & salads',
        description: 'Fresh, layered and protein-friendly plates.',
        ids: ['V055', 'V057', 'V058', 'V060', 'V063', 'V068', 'V069', 'V074', 'V076', 'V083'],
      ),
      SkinVideoSubCollection(
        title: 'Warm plates',
        description: 'Cooked sabzis, rice, rolls and one-pot meals.',
        ids: ['V051', 'V052', 'V053', 'V056', 'V066', 'V067', 'V070', 'V071', 'V077', 'V078', 'V079', 'V082', 'V084'],
      ),
      SkinVideoSubCollection(
        title: 'Breakfast & sweets',
        description: 'Slow mornings, fruit bowls and small desserts.',
        ids: ['V037', 'V038', 'V061', 'V065', 'V072'],
      ),
    ],
  ),
  SkinVideoCategoryEditorial(
    category: 'Homemade face masks',
    label: 'Homemade Face Masks',
    eyebrow: 'MIX · GLOW',
    description: 'Kitchen-ingredient masks, scrubs and under-eye preparations with the source technique kept visible.',
    asset: 'assets/skin/categories/homemade-face-masks.jpg',
    altText: 'Hands mixing a pale yellow face-mask paste in a marble bowl beside oats and honey.',
    featuredId: 'V009',
    subCollections: [
      SkinVideoSubCollection(
        title: 'Kitchen masks',
        description: 'Flour, curd, rice and fruit pastes mixed at home.',
        ids: ['V002', 'V009', 'V012', 'V016', 'V026', 'V027', 'V028', 'V034', 'V040', 'V042', 'V049'],
      ),
      SkinVideoSubCollection(
        title: 'Glow & brighten',
        description: 'Masks presented for tone and visible brightness.',
        ids: ['V007', 'V008', 'V031', 'V047'],
      ),
      SkinVideoSubCollection(
        title: 'Eye care',
        description: 'Under-eye slices and delicate pastes.',
        ids: ['V011', 'V032', 'V041'],
      ),
    ],
  ),
  SkinVideoCategoryEditorial(
    category: 'Skincare products',
    label: 'Skincare Products',
    eyebrow: 'CLEANSE · TREAT',
    description: 'Texture, packaging and application demonstrations for cleansers, toners, moisturisers and sunscreens.',
    asset: 'assets/skin/categories/skincare-products.jpg',
    altText: 'A close-up of a white skincare mist nozzle releasing a fine spray against a warm grey background.',
    featuredId: 'V088',
    subCollections: [
      SkinVideoSubCollection(
        title: 'Cleanse',
        description: 'Face washes, micellar water and cleansing textures.',
        ids: ['V015', 'V025', 'V087', 'V089'],
      ),
      SkinVideoSubCollection(
        title: 'Treat & hydrate',
        description: 'Toners, essences, gels and moisturisers.',
        ids: ['V039', 'V086', 'V088', 'V093', 'V094'],
      ),
      SkinVideoSubCollection(
        title: 'Protect & finish',
        description: 'Sunscreen and lip-colour demonstrations.',
        ids: ['V091', 'V092'],
      ),
    ],
  ),
  SkinVideoCategoryEditorial(
    category: 'Daily routines',
    label: 'Daily Routines',
    eyebrow: 'MORNING · EVENING',
    description: 'Complete care sequences for morning and night, including a gentle at-home facial.',
    asset: 'assets/skin/categories/daily-routines.jpg',
    altText: 'A woman applying cream to her cheek in warm window light, a towel wrapped around her hair.',
    featuredId: 'V090',
    subCollections: [
      SkinVideoSubCollection(
        title: 'Morning & evening',
        description: 'Ordered routines for different skin needs.',
        ids: ['V085', 'V090'],
      ),
      SkinVideoSubCollection(
        title: 'At-home facial',
        description: 'Longer, multi-step facial sequences.',
        ids: ['V001', 'V005'],
      ),
    ],
  ),
  SkinVideoCategoryEditorial(
    category: 'DIY topical',
    label: 'DIY Topical',
    eyebrow: 'PREPARE · APPLY',
    description: 'Simple topical preparations, tools and application techniques, with the safety context kept close.',
    asset: 'assets/skin/categories/diy-topical.jpg',
    altText: 'A slate surface arranged with beetroot, cucumber, avocado, herbs, curd and seeds.',
    featuredId: 'V013',
    subCollections: [
      SkinVideoSubCollection(
        title: 'Mixes & creams',
        description: 'Creams, gels and jarred preparations.',
        ids: ['V004', 'V013', 'V023'],
      ),
      SkinVideoSubCollection(
        title: 'Tools & application',
        description: 'Rollers, sprays and application techniques.',
        ids: ['V017', 'V021', 'V022'],
      ),
    ],
  ),
  SkinVideoCategoryEditorial(
    category: 'Body care',
    label: 'Body Care',
    eyebrow: 'POLISH · SOFTEN',
    description: 'Sugar scrubs, body packs and a homemade cleansing bar for skin beyond the face.',
    asset: 'assets/skin/categories/body-care.jpg',
    altText: 'Dark honey poured over a pink rose-petal sugar scrub in a clear jar on a wooden table.',
    featuredId: 'V035',
    subCollections: [
      SkinVideoSubCollection(
        title: 'Scrubs & polishes',
        description: 'Sugar, salt and petal-based body exfoliants.',
        ids: ['V010', 'V014', 'V024'],
      ),
      SkinVideoSubCollection(
        title: 'Cleansing bar',
        description: 'A solid homemade soap demonstration.',
        ids: ['V035'],
      ),
    ],
  ),
  SkinVideoCategoryEditorial(
    category: 'Hair care',
    label: 'Hair Care',
    eyebrow: 'RINSE · REPEAT',
    description: 'Two botanical hair preparations, strained and bottled at home.',
    asset: 'assets/skin/categories/hair-care.jpg',
    altText: 'A botanical hair rinse being strained into a small floral spray bottle, with green plants behind.',
    featuredId: 'V036',
    subCollections: [
      SkinVideoSubCollection(
        title: 'Botanical rinses',
        description: 'Herb and rice-water sprays for hair and scalp.',
        ids: ['V020', 'V036'],
      ),
    ],
  ),
];

SkinVideoCategoryEditorial? skinVideoCategoryFor(String category) {
  for (final edit in skinVideoCategories) {
    if (edit.category == category) return edit;
  }
  return null;
}
