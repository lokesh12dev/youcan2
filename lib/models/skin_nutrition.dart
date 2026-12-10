import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../models/nutrition.dart';

/// Skin & Nutrition — Content categories (8 total)
enum SkinCategory {
  routines('routines', 'Daily Routines', 'sunHorizon'),
  food('food', 'Food Recipes', 'bowlFood'),
  drinks('drinks', 'Glow Drinks', 'drop'),
  plans('plans', 'Diet Plans', 'calendarDots'),
  homemade('homemade', 'Homemade Face Masks', 'flowerLotus'),
  commercial('commercial', 'Commercial Face Masks', 'package'),
  products('products', 'Skincare Products', 'flask'),
  ingredients('ingredients', 'Ingredient Library', 'leaf');

  const SkinCategory(this.id, this.label, this.iconName);
  final String id;
  final String label;
  final String iconName;

  static SkinCategory? byId(String id) {
    for (final c in values) {
      if (c.id == id) return c;
    }
    return null;
  }
}

/// Route/use classification for content
enum ContentRoute {
  food('Food', 'Food'),
  drink('Drink', 'Drink'),
  routine('Daily routine', 'Daily routine'),
  topical('Topical use', 'Topical use'),
  product('Skincare product', 'Skincare product'),
  ingredient('Ingredient', 'Ingredient');

  const ContentRoute(this.label, this.filterLabel);
  final String label;
  final String filterLabel;
}

/// Media/lesson format
enum LessonFormat {
  video('Video lesson'),
  written('Written guide'),
  recipe('Recipe demonstration'),
  infusion('Infusion overview'),
  portion('Portion workflow');

  const LessonFormat(this.label);
  final String label;
}

/// Capability/eligibility gates — honest states for what the app can actually do
enum ContentCapability {
  discover, // Can be found in search/browse
  read, // Has approved written content (steps, ingredients, warnings)
  play, // Has approved video with chapters
  seek, // Video chapters can be selected
  scale, // Recipe scaling verified (yield + cooking fat known)
  log, // Can log to nutrition diary (verified nutrition)
  recommend, // Can appear in routine builder suggestions
  schedule, // Can have reminders scheduled
}

/// Safety / certainty card for lessons
enum SafetyLevel {
  none,
  caution, // Yellow — e.g., contains allergen, unverified yield
  warning, // Amber — e.g., eye area, steam, medical claim
  blocked, // Red — excluded from coaching/routine (V001, V041)
}

/// Verification state for recipe nutrition
enum NutritionVerification {
  unverified, // Source claims only, not in FoodLibrary
  partial, // Some ingredients in FoodLibrary, yield/cooking fat unknown
  verified, // Full recipe in FoodLibrary with measured yield
}

/// Lesson step — the atomic unit of a guide
@immutable
class LessonStep {
  const LessonStep({
    required this.index,
    required this.label,
    required this.description,
    required this.amounts,
    this.cueIds = const [],
    this.safety = SafetyLevel.none,
    this.safetyNote,
    this.startMs,
    this.endMs,
    this.routineRule,
  });

  final int index;
  final String label;
  final String description;
  final String amounts; // e.g., "1 small beetroot · 1-inch ginger · 2 green chillies"
  final List<String> cueIds;
  final SafetyLevel safety;
  final String? safetyNote;
  final int? startMs;
  final int? endMs;
  final RoutineRule? routineRule;

  LessonStep copyWith({
    int? index,
    String? label,
    String? description,
    String? amounts,
    List<String>? cueIds,
    SafetyLevel? safety,
    String? safetyNote,
    int? startMs,
    int? endMs,
  }) => LessonStep(
    index: index ?? this.index,
    label: label ?? this.label,
    description: description ?? this.description,
    amounts: amounts ?? this.amounts,
    cueIds: cueIds ?? this.cueIds,
    safety: safety ?? this.safety,
    safetyNote: safetyNote ?? this.safetyNote,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    routineRule: routineRule,
  );
}

class RoutineRule {
  const RoutineRule({
    required this.period,
    required this.minutes,
    required this.reason,
    this.skinTypes = const {},
    this.sensitivities = const {},
    this.adultsOnly = false,
  });

  final String period, reason;
  final int minutes;
  final Set<String> skinTypes, sensitivities;
  final bool adultsOnly;
}

/// A lesson/guide in the catalog
@immutable
class SkinLesson {
  const SkinLesson({
    required this.id,
    required this.category,
    required this.name,
    required this.format,
    required this.route,
    required this.steps,
    this.items = const [],
    this.photo = '',
    this.duration = '',
    this.detail = '',
    this.searchTerms = '',
    this.safety = SafetyLevel.none,
    this.safetyNote,
    this.nutrition = NutritionVerification.unverified,
    this.nutritionNote,
    this.capabilities = const <ContentCapability>{},
    this.revision = 1,
    this.assetHash,
    this.chapters = const [],
    this.media,
    this.measuredServings,
    this.finishedYieldGrams,
    this.reviewedFreeFrom = const {},
    this.equipment = const [],
    this.allergens = const [],
    this.storageNote,
    this.substitutionNote,
    this.evidence = const [],
    this.reference,
    this.isReferenceArticle = false,
  });

  final String id;
  final SkinCategory category;
  final String name;
  final LessonFormat format;
  final ContentRoute route;
  final List<LessonStep> steps;
  final List<LessonItem> items;
  final String photo; // asset key: 'skin', 'food', 'drinks'
  final String duration; // e.g., "0:40" or empty for written
  final String detail; // one-line summary for cards
  final String searchTerms; // space-separated search keywords
  final SafetyLevel safety;
  final String? safetyNote;
  final NutritionVerification nutrition;
  final String? nutritionNote;
  final Set<ContentCapability> capabilities;
  final int revision;
  final String? assetHash;
  final List<ChapterInfo> chapters;

  /// The verified chapter containing [positionMs].
  ChapterInfo? chapterAt(int positionMs) => chapterAtPosition(chapters, positionMs);
  final LessonMediaAsset? media;
  final double? measuredServings;
  final double? finishedYieldGrams;
  final List<String> equipment, allergens;
  final String? storageNote, substitutionNote;
  final List<LessonEvidence> evidence;
  final (String, String)? reference;
  final bool isReferenceArticle;

  /// Explicitly checked exclusions for this exact edible revision.
  /// An absent entry means unknown, including where no allergen is mentioned.
  final Set<String> reviewedFreeFrom;

  bool get hasVideo => hasApprovedMedia;
  bool get hasApprovedMedia => capabilities.contains(ContentCapability.play) && media?.validFor(this) == true;
  bool get hasApprovedText => capabilities.contains(ContentCapability.read);
  bool get canScale => capabilities.contains(ContentCapability.scale);
  bool get canLog => capabilities.contains(ContentCapability.log);
  bool get canRecommend => capabilities.contains(ContentCapability.recommend);
  bool get canSchedule => capabilities.contains(ContentCapability.schedule);
  bool get isBlockedFromCoaching => safety == SafetyLevel.blocked;

  /// Edible items, in display order. Product rows never enter food logging.
  List<LessonItem> get consumableItems => [
    for (final item in items)
      if (!item.isProduct) item,
  ];

  /// True only when every edible item carries a FoodLibrary link and a
  /// measured edible weight. Capability alone is never enough to log.
  bool get hasVerifiedPortion {
    if (measuredServings?.isFinite != true ||
        measuredServings! <= 0 ||
        finishedYieldGrams?.isFinite != true ||
        finishedYieldGrams! <= 0 ||
        nutrition != NutritionVerification.verified) {
      return false;
    }
    if (route != ContentRoute.food && route != ContentRoute.drink) return false;
    final edible = consumableItems;
    if (edible.isEmpty) return false;
    return edible.length == items.length &&
        edible.every(
          (item) =>
              item.quantityKind == QuantityKind.measured &&
              (item.foodLibraryId ?? '').isNotEmpty &&
              item.grams?.isFinite == true &&
              item.grams! > 0,
        );
  }

  SkinLesson copyWith({
    String? id,
    SkinCategory? category,
    String? name,
    LessonFormat? format,
    ContentRoute? route,
    List<LessonStep>? steps,
    List<LessonItem>? items,
    String? photo,
    String? duration,
    String? detail,
    String? searchTerms,
    SafetyLevel? safety,
    String? safetyNote,
    NutritionVerification? nutrition,
    String? nutritionNote,
    Set<ContentCapability>? capabilities,
    int? revision,
    String? assetHash,
    List<ChapterInfo>? chapters,
  }) => SkinLesson(
    id: id ?? this.id,
    category: category ?? this.category,
    name: name ?? this.name,
    format: format ?? this.format,
    route: route ?? this.route,
    steps: steps ?? this.steps,
    items: items ?? this.items,
    photo: photo ?? this.photo,
    duration: duration ?? this.duration,
    detail: detail ?? this.detail,
    searchTerms: searchTerms ?? this.searchTerms,
    safety: safety ?? this.safety,
    safetyNote: safetyNote ?? this.safetyNote,
    nutrition: nutrition ?? this.nutrition,
    nutritionNote: nutritionNote ?? this.nutritionNote,
    capabilities: capabilities ?? this.capabilities,
    revision: revision ?? this.revision,
    assetHash: assetHash ?? this.assetHash,
    chapters: chapters ?? this.chapters,
    media: media,
    measuredServings: measuredServings,
    finishedYieldGrams: finishedYieldGrams,
    reviewedFreeFrom: reviewedFreeFrom,
    equipment: equipment,
    allergens: allergens,
    storageNote: storageNote,
    substitutionNote: substitutionNote,
    evidence: evidence,
    reference: reference,
    isReferenceArticle: isReferenceArticle,
  );
}

class LessonEvidence {
  const LessonEvidence({required this.title, required this.source, required this.reviewedOn});

  final String title, source, reviewedOn;
}

/// Ingredient/product item shown in lesson
@immutable
class LessonItem {
  const LessonItem({
    required this.name,
    required this.quantity,
    this.foodLibraryId,
    this.grams,
    this.quantityKind = QuantityKind.unknown,
    this.isProduct = false,
    this.labelDirections,
  });

  final String name;
  final String quantity; // e.g., "1 small", "Follow label", "Unverified amount"
  final String? foodLibraryId; // FoodLibrary id if linked for nutrition
  final double? grams; // measured edible grams for the listed quantity
  final bool isProduct; // true for skincare products
  final QuantityKind quantityKind;
  final String? labelDirections; // e.g., "Apply to face, avoid eyes"

  LessonItem copyWith({
    String? name,
    String? quantity,
    String? foodLibraryId,
    double? grams,
    bool? isProduct,
    String? labelDirections,
  }) => LessonItem(
    name: name ?? this.name,
    quantity: quantity ?? this.quantity,
    foodLibraryId: foodLibraryId ?? this.foodLibraryId,
    grams: grams ?? this.grams,
    quantityKind: quantityKind,
    isProduct: isProduct ?? this.isProduct,
    labelDirections: labelDirections ?? this.labelDirections,
  );
}

enum QuantityKind { measured, optional, toTaste, range, unknown }

/// One verified edible line, scaled from a lesson's measured base portion.
@immutable
class PortionLine {
  const PortionLine({required this.foodId, required this.name, required this.grams, required this.per100});

  final String foodId;
  final String name;
  final double grams;
  final Macros per100;

  Macros get total => per100 * (grams / 100);
}

/// Resolves the chapter containing [positionMs]. Chapters are ordered by
/// start time; a position before the first boundary belongs to the first
/// chapter, and a position after the last belongs to the last.
ChapterInfo? chapterAtPosition(List<ChapterInfo> chapters, int positionMs) {
  if (chapters.isEmpty) return null;
  var current = chapters.first;
  for (final chapter in chapters) {
    if (chapter.startMs > positionMs) break;
    current = chapter;
  }
  return current;
}

/// Video chapter info
@immutable
class ChapterInfo {
  const ChapterInfo({
    required this.index,
    required this.label,
    required this.startMs,
    required this.endMs,
    this.assetHash,
    this.sourcePts,
  });

  final int index;
  final String label;
  final int startMs;
  final int endMs;
  final String? assetHash;
  final int? sourcePts;
}

/// A local, reviewed encoding. Chapters reference action indexes, not seek guesses.
class LessonMediaAsset {
  const LessonMediaAsset({
    required this.path,
    required this.sha256,
    required this.revision,
    required this.durationMs,
    required this.rightsRef,
    required this.avReviewRef,
    required this.transcript,
    this.captions,
    this.hasAudio = false,
  });
  final String path, sha256, rightsRef, avReviewRef, transcript;
  final String? captions;
  final bool hasAudio;
  final int revision, durationMs;

  bool validFor(SkinLesson lesson) {
    if (!RegExp(r'^assets/skin/[a-zA-Z0-9_-]+\.mp4$').hasMatch(path) ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256) ||
        lesson.assetHash != sha256 ||
        lesson.revision != revision ||
        rightsRef.isEmpty ||
        avReviewRef.isEmpty ||
        transcript.trim().isEmpty ||
        (hasAudio && captions == null) ||
        (captions != null && !RegExp(r'^assets/skin/[a-zA-Z0-9_-]+\.vtt$').hasMatch(captions!))) {
      return false;
    }
    var end = 0;
    for (final cue in lesson.chapters) {
      if (cue.assetHash != sha256 ||
          cue.startMs != end ||
          cue.endMs <= end ||
          cue.index < 0 ||
          cue.index >= lesson.steps.length) {
        return false;
      }
      end = cue.endMs;
    }
    return durationMs > 0 && end == durationMs;
  }
}

/// Recipe version with verified nutrition
@immutable
class RecipeVersion {
  const RecipeVersion({
    required this.id,
    required this.lessonId,
    required this.name,
    required this.items, // FoodEntry list with FoodLibrary IDs
    required this.yieldGrams,
    required this.cookingFatGrams,
    this.photo = '',
    this.revision = 1,
  });

  final String id;
  final String lessonId;
  final String name;
  final List<FoodEntry> items;
  final double yieldGrams;
  final double cookingFatGrams;
  final String photo;
  final int revision;

  Macros get total => items.fold(Macros.zero, (s, e) => s + e.total);
  Macros get per100g => Macros(
    kcal: yieldGrams > 0 ? total.kcal * 100 / yieldGrams : 0,
    protein: yieldGrams > 0 ? total.protein * 100 / yieldGrams : 0,
    carbs: yieldGrams > 0 ? total.carbs * 100 / yieldGrams : 0,
    fat: yieldGrams > 0 ? total.fat * 100 / yieldGrams : 0,
    fiber: yieldGrams > 0 ? total.fiber * 100 / yieldGrams : 0,
    sugar: yieldGrams > 0 ? total.sugar * 100 / yieldGrams : 0,
    sodium: yieldGrams > 0 ? total.sodium * 100 / yieldGrams : 0,
    chol: yieldGrams > 0 ? total.chol * 100 / yieldGrams : 0,
    animal: yieldGrams > 0 ? total.animal * 100 / yieldGrams : 0,
    sat: yieldGrams > 0 ? total.sat * 100 / yieldGrams : 0,
    trans: yieldGrams > 0 ? total.trans * 100 / yieldGrams : 0,
    mono: yieldGrams > 0 ? total.mono * 100 / yieldGrams : 0,
    poly: yieldGrams > 0 ? total.poly * 100 / yieldGrams : 0,
    iron: yieldGrams > 0 ? total.iron * 100 / yieldGrams : 0,
    potassium: yieldGrams > 0 ? total.potassium * 100 / yieldGrams : 0,
    aminoProtein: yieldGrams > 0 ? total.aminoProtein * 100 / yieldGrams : 0,
    amino: yieldGrams > 0 ? [for (final a in total.amino) a * 100 / yieldGrams] : [],
  );
}

/// Ingredient graph node
@immutable
class IngredientNode {
  const IngredientNode({
    required this.id,
    required this.name,
    required this.route,
    this.aliases = const [],
    this.note = '',
    this.linkedLessonIds = const [],
    this.foodLibraryId,
  });

  final String id;
  final String name;
  final ContentRoute route;
  final List<String> aliases;
  final String note;
  final List<String> linkedLessonIds;
  final String? foodLibraryId;
}

/// Product variant (commercial face mask, cleanser, etc.)
@immutable
class ProductVariant {
  const ProductVariant({
    required this.id,
    required this.name,
    required this.brand,
    required this.category, // e.g., 'cleanser', 'mask', 'moisturizer'
    this.ingredients = const [],
    this.labelDirections,
    this.allergens = const [],
    this.isFragranceFree = false,
    this.isEssentialOilFree = false,
    this.photo = '',
  });

  final String id;
  final String name;
  final String brand;
  final String category;
  final List<String> ingredients;
  final String? labelDirections;
  final List<String> allergens;
  final bool isFragranceFree;
  final bool isEssentialOilFree;
  final String photo;
}

/// Routine step (daily AM/PM)
@immutable
class RoutineStep {
  const RoutineStep({
    required this.id,
    required this.name,
    required this.description,
    required this.iconName,
    required this.period, // 'AM' or 'PM'
    this.lessonId,
    this.lessonStepIndex,
    this.lessonRevision,
    this.productClass,
    this.labelDirections,
    this.safetyNote,
    this.reminderMinutesFromPeriodStart,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String description;
  final String iconName;
  final String period;
  final String? lessonId;
  final int? lessonStepIndex;
  final int? lessonRevision;
  final String? productClass;
  final String? labelDirections;
  final String? safetyNote;
  final int? reminderMinutesFromPeriodStart;
  final int sortOrder;
  bool get isPersonal => lessonId == null && id.startsWith('personal:') && (period == 'AM' || period == 'PM');

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'iconName': iconName,
    'period': period,
    'lessonId': lessonId,
    'lessonStepIndex': lessonStepIndex,
    'lessonRevision': lessonRevision,
    'productClass': productClass,
    'labelDirections': labelDirections,
    'safetyNote': safetyNote,
    'reminderMinutesFromPeriodStart': reminderMinutesFromPeriodStart,
    'sortOrder': sortOrder,
  };

  factory RoutineStep.fromJson(Map<String, dynamic> j) => RoutineStep(
    id: j['id'] as String,
    name: j['name'] as String,
    description: j['description'] as String,
    iconName: j['iconName'] as String,
    period: j['period'] as String,
    lessonId: j['lessonId'] as String?,
    lessonStepIndex: j['lessonStepIndex'] as int?,
    lessonRevision: j['lessonRevision'] as int?,
    productClass: j['productClass'] as String?,
    labelDirections: j['labelDirections'] as String?,
    safetyNote: j['safetyNote'] as String?,
    reminderMinutesFromPeriodStart: j['reminderMinutesFromPeriodStart'] as int?,
    sortOrder: j['sortOrder'] as int? ?? 0,
  );
}

/// User's saved routine
@immutable
class UserRoutine {
  const UserRoutine({
    required this.id,
    required this.name,
    required this.steps,
    this.skinType,
    this.ageRange,
    this.timeBudgetMinutes,
    this.createdAt,
    this.revision = 1,
  });

  final String id;
  final String name;
  final List<RoutineStep> steps;
  final String? skinType;
  final String? ageRange;
  final int? timeBudgetMinutes;
  final DateTime? createdAt;
  final int revision;

  List<RoutineStep> stepsFor(String period) =>
      steps.where((s) => s.period == period).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'steps': steps.map((s) => s.toJson()).toList(),
    'skinType': skinType,
    'ageRange': ageRange,
    'timeBudgetMinutes': timeBudgetMinutes,
    'createdAt': createdAt?.toIso8601String(),
    'revision': revision,
  };

  factory UserRoutine.fromJson(Map<String, dynamic> j) => UserRoutine(
    id: j['id'] as String,
    name: j['name'] as String,
    steps: (j['steps'] as List).map((e) => RoutineStep.fromJson(e as Map<String, dynamic>)).toList(),
    skinType: j['skinType'] as String?,
    ageRange: j['ageRange'] as String?,
    timeBudgetMinutes: j['timeBudgetMinutes'] as int?,
    createdAt: j['createdAt'] != null ? DateTime.tryParse(j['createdAt'] as String) : null,
    revision: j['revision'] as int? ?? 1,
  );
}

/// Completion status for a routine step
enum StepStatus { ready, done, skipped, paused }

/// User feedback on a routine step
enum FeedbackKind { tooLong, irritation, skipToday, comfortable }

/// Saved lesson bookmark
@immutable
class SavedLesson {
  const SavedLesson({
    required this.lessonId,
    required this.savedAt,
    this.chapterIndex,
    this.positionMs,
    this.revision,
  });

  final String lessonId;
  final DateTime savedAt;
  final int? chapterIndex;
  final int? positionMs;
  final int? revision;

  Map<String, dynamic> toJson() => {
    'lessonId': lessonId,
    'savedAt': savedAt.toIso8601String(),
    'chapterIndex': chapterIndex,
    'positionMs': positionMs,
    'revision': revision,
  };

  factory SavedLesson.fromJson(Map<String, dynamic> j) => SavedLesson(
    lessonId: j['lessonId'] as String,
    savedAt: DateTime.tryParse(j['savedAt'] as String? ?? '') ?? DateTime.now(),
    chapterIndex: j['chapterIndex'] as int?,
    positionMs: j['positionMs'] as int?,
    revision: j['revision'] as int?,
  );
}

/// Search result
@immutable
class SearchResult {
  const SearchResult({
    required this.lesson,
    required this.score,
    this.matchedCategory,
    this.matchedIngredient,
  });

  final SkinLesson lesson;
  final int score;
  final SkinCategory? matchedCategory;
  final String? matchedIngredient;
}

/// Setup answers for routine builder
@immutable
class RoutineSetup {
  const RoutineSetup({
    this.skinType,
    this.sensitivity,
    this.ageRange,
    this.amTimeMinutes,
    this.pmTimeMinutes,
    this.dietaryRestrictions = const [],
    this.allergies = const [],
    this.medicationNotes,
    this.completedAt,
  });

  final String? skinType; // 'dry', 'oily', 'combination', 'normal', 'sensitive'
  final String? sensitivity; // 'none', 'mild', 'reactive'
  final String? ageRange; // '18-25', '26-35', '36-45', '46-55', '55+'
  final int? amTimeMinutes;
  final int? pmTimeMinutes;
  final List<String> dietaryRestrictions;
  final List<String> allergies;
  final String? medicationNotes;
  final DateTime? completedAt;

  RoutineSetup copyWith({
    String? skinType,
    String? sensitivity,
    String? ageRange,
    int? amTimeMinutes,
    int? pmTimeMinutes,
    List<String>? dietaryRestrictions,
    List<String>? allergies,
    String? medicationNotes,
    DateTime? completedAt,
  }) => RoutineSetup(
    skinType: skinType ?? this.skinType,
    sensitivity: sensitivity ?? this.sensitivity,
    ageRange: ageRange ?? this.ageRange,
    amTimeMinutes: amTimeMinutes ?? this.amTimeMinutes,
    pmTimeMinutes: pmTimeMinutes ?? this.pmTimeMinutes,
    dietaryRestrictions: dietaryRestrictions ?? this.dietaryRestrictions,
    allergies: allergies ?? this.allergies,
    medicationNotes: medicationNotes ?? this.medicationNotes,
    completedAt: completedAt ?? this.completedAt,
  );

  Map<String, dynamic> toJson() => {
    'skinType': skinType,
    'sensitivity': sensitivity,
    'ageRange': ageRange,
    'amTimeMinutes': amTimeMinutes,
    'pmTimeMinutes': pmTimeMinutes,
    'dietaryRestrictions': dietaryRestrictions,
    'allergies': allergies,
    'medicationNotes': medicationNotes,
    'completedAt': completedAt?.toIso8601String(),
  };

  factory RoutineSetup.fromJson(Map<String, dynamic> j) => RoutineSetup(
    skinType: j['skinType'] as String?,
    sensitivity: j['sensitivity'] as String?,
    ageRange: j['ageRange'] as String?,
    amTimeMinutes: j['amTimeMinutes'] as int?,
    pmTimeMinutes: j['pmTimeMinutes'] as int?,
    dietaryRestrictions: (j['dietaryRestrictions'] as List?)?.cast<String>() ?? [],
    allergies: (j['allergies'] as List?)?.cast<String>() ?? [],
    medicationNotes: j['medicationNotes'] as String?,
    completedAt: j['completedAt'] != null ? DateTime.tryParse(j['completedAt'] as String) : null,
  );
}

/// Category tile data for Explore screen
@immutable
class CategoryTile {
  const CategoryTile({required this.category, this.featured = false});

  final SkinCategory category;
  final bool featured;
}

// Extension for PhosphorIcons lookup by string name
extension IconNameX on String {
  IconData get phosphorIcon {
    switch (this) {
      case 'sunHorizon':
        return PhosphorIconsRegular.sunHorizon;
      case 'bowlFood':
        return PhosphorIconsRegular.bowlFood;
      case 'drop':
        return PhosphorIconsRegular.drop;
      case 'calendarDots':
        return PhosphorIconsRegular.calendarDots;
      case 'flowerLotus':
        return PhosphorIconsRegular.flowerLotus;
      case 'package':
        return PhosphorIconsRegular.package;
      case 'flask':
        return PhosphorIconsRegular.flask;
      case 'leaf':
        return PhosphorIconsRegular.leaf;
      case 'sun':
        return PhosphorIconsRegular.sun;
      case 'moon':
        return PhosphorIconsRegular.moon;
      case 'bookOpenText':
        return PhosphorIconsRegular.bookOpenText;
      case 'filmStrip':
        return PhosphorIconsRegular.filmStrip;
      case 'listBullets':
        return PhosphorIconsRegular.listBullets;
      case 'check':
        return PhosphorIconsRegular.check;
      case 'dotsThree':
        return PhosphorIconsRegular.dotsThree;
      case 'slidersHorizontal':
        return PhosphorIconsRegular.slidersHorizontal;
      case 'x':
        return PhosphorIconsRegular.x;
      case 'plus':
        return PhosphorIconsRegular.plus;
      case 'arrowRight':
        return PhosphorIconsRegular.arrowRight;
      case 'arrowLeft':
        return PhosphorIconsRegular.arrowLeft;
      case 'caretRight':
        return PhosphorIconsRegular.caretRight;
      case 'arrowUpRight':
        return PhosphorIconsRegular.arrowUpRight;
      case 'warning':
        return PhosphorIconsRegular.warning;
      case 'magnifyingGlass':
        return PhosphorIconsRegular.magnifyingGlass;
      case 'checkCircle':
        return PhosphorIconsRegular.checkCircle;
      case 'bookmarkSimple':
        return PhosphorIconsRegular.bookmarkSimple;
      default:
        return PhosphorIconsRegular.info;
    }
  }
}
