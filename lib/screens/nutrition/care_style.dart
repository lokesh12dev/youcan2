import 'package:flutter/material.dart';

/// Icon and one-line blurb for each of the 25 care categories. Category ids
/// come from the bundled catalogue; names come from the catalogue itself so
/// the two can never drift.
IconData careCategoryIcon(String categoryId) => switch (categoryId) {
  // Skin
  'cleanse' => Icons.water_drop_outlined,
  'exfoliation' => Icons.auto_fix_high_outlined,
  'serums' => Icons.science_outlined,
  'sunscreen' => Icons.wb_sunny_outlined,
  'masks' => Icons.face_retouching_natural_outlined,
  'acne' => Icons.healing_outlined,
  'eye-aging' => Icons.visibility_outlined,
  'body' => Icons.accessibility_new_outlined,
  'guasha' => Icons.self_improvement_outlined,
  'glow' => Icons.flare_outlined,
  'routines' => Icons.wb_twilight_outlined,
  'makeup' => Icons.brush_outlined,
  'nutrition' => Icons.restaurant_outlined,
  // Hair
  'wash' => Icons.shower_outlined,
  'hair-masks' => Icons.spa_outlined,
  'hair-oil' => Icons.opacity_outlined,
  'scalp' => Icons.health_and_safety_outlined,
  'curly' => Icons.waves_outlined,
  'keratin' => Icons.straighten_outlined,
  'blowout' => Icons.air_outlined,
  'styling' => Icons.style_outlined,
  'braid' => Icons.gesture_outlined,
  'color' => Icons.palette_outlined,
  'growth' => Icons.trending_up_outlined,
  'cuts' => Icons.content_cut_outlined,
  _ => Icons.play_circle_outline,
};

String careCategoryBlurb(String categoryId) => switch (categoryId) {
  // Skin
  'cleanse' => 'Makeup removal, cleansing balms, gels and foams.',
  'exfoliation' => 'Scrubs, peels and polishing for smoother texture.',
  'serums' => 'Serums, essences, boosters, retinol and moisturizers.',
  'sunscreen' => 'Daily SPF, reapplication and sun protection habits.',
  'masks' => 'Clay, sheet, peel-off and spa-style facials.',
  'acne' => 'Routines and spot care for breakouts and hormonal acne.',
  'eye-aging' => 'Eye creams, fine lines and firming care.',
  'body' => 'Body glow-ups, shaving, hands and feet.',
  'guasha' => 'Gua sha, lymphatic drainage and face massage.',
  'glow' => 'Glass skin, radiance and dewy routines.',
  'routines' => 'Morning and evening routines for every skin type.',
  'makeup' => 'Makeup looks, application and finishing touches.',
  'nutrition' => 'Food and drinks that support skin from within.',
  // Hair
  'wash' => 'Shampoo, conditioner, co-wash and wash-day steps.',
  'hair-masks' => 'Deep conditioning, hair spa and repair treatments.',
  'hair-oil' => 'Oils, serums and scalp nourishment before wash day.',
  'scalp' => 'Scalp health, dandruff and buildup care.',
  'curly' => 'Curl routines, definition, moisture and frizz control.',
  'keratin' => 'Straightening, smoothening and keratin treatments.',
  'blowout' => 'Blowouts, heat styling, curls and waves.',
  'styling' => 'Everyday looks, claw clips and quick fixes.',
  'braid' => 'Braids, plaits and protective styles.',
  'color' => 'Coloring, highlights and root touch-ups.',
  'growth' => 'Hair growth, fall control and length retention.',
  'cuts' => 'Haircuts, barbering and shaping.',
  _ => 'Demonstrations from the YouCan care library.',
};

/// Short editorial label for a domain tab.
String careDomainLabel(String domain) => domain == 'hair' ? 'Hair' : 'Skin';

IconData careDomainIcon(String domain) =>
    domain == 'hair' ? Icons.content_cut_outlined : Icons.face_retouching_natural_outlined;

/// Shared copy for the two domain landings.
class CareHero {
  const CareHero({
    required this.videoId,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.cta,
  });

  final String videoId;
  final String eyebrow;
  final String title;
  final String description;
  final String cta;
}

const careHeroes = {
  'skin': CareHero(
    videoId: 'skin-21814379439786852',
    eyebrow: 'THE SKIN EDIT',
    title: 'Glass skin,\nstep by step',
    description:
        'Cleansing, exfoliation, serums, sunscreen, masks and gua sha — 210 demonstrations arranged into 13 clear rituals.',
    cta: 'Start with glass skin',
  ),
  'hair': CareHero(
    videoId: 'hair-816488607477998005',
    eyebrow: 'THE HAIR EDIT',
    title: 'Healthy hair,\nwash day to finish',
    description:
        'Wash routines, masks, oils, curls, blowouts, braids and growth — 210 demonstrations across 12 categories.',
    cta: 'Start with wash day',
  ),
};

/// Custom palette accents used only by the care library surfaces so the
/// domain can read its mood at a glance without overriding app themes.
Color careDomainAccent(String domain) => domain == 'hair' ? const Color(0xFFD9A184) : const Color(0xFFE8B7A0);
