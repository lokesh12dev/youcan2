// Skin & Nutrition Catalog Service
// Honest approved written catalog across 8 categories
// No unverified media, no invented content, no unapproved videos

import 'package:flutter/foundation.dart';

import '../models/skin_nutrition.dart';
import '../services/food_library.dart';
import '../catalog/skin_release.dart';
import '../catalog/skin_references.dart';

class SkinCatalog {
  SkinCatalog._();
  static final SkinCatalog instance = SkinCatalog._();

  final Map<String, SkinLesson> _lessons = {};
  final List<IngredientNode> _ingredients = [];
  final List<ProductVariant> _products = [];
  bool _loaded = false;

  bool get isLoaded => _loaded;
  List<ReviewedPlan> _planRecords = releasedPlans;
  List<ReviewedPlan> get plans => _planRecords.where((plan) => plan.eligible).toList(growable: false);

  /// Load the catalog — call once at app start
  Future<void> load() async {
    if (_loaded) return;
    if ((releasedIngredients.any((r) => r.node.foodLibraryId != null) ||
            releasedGuides.any((r) => r.eligible && r.lesson.items.any((i) => i.foodLibraryId != null))) &&
        !FoodLibrary.ready) {
      await FoodLibrary.load();
    }
    for (final record in releasedGuides) {
      if (record.eligible && !_lessons.containsKey(record.lesson.id)) {
        _lessons[record.lesson.id] = record.lesson;
      }
    }
    for (final article in skinReferences) {
      _lessons.putIfAbsent(article.id, () => article);
    }
    for (final record in releasedIngredients) {
      final node = record.node;
      if (record.reviewRef.trim().isEmpty || ingredientById(node.id) != null) continue;
      _ingredients.add(
        IngredientNode(
          id: node.id,
          name: node.name,
          route: node.route,
          aliases: node.aliases,
          note: node.note,
          foodLibraryId: node.foodLibraryId,
          linkedLessonIds: [
            for (final id in node.linkedLessonIds)
              if (_lessons[id] case final SkinLesson guide)
                if (guide.route == node.route && guide.revision == record.guideRevisions[id]) id,
          ],
        ),
      );
    }
    for (final record in releasedProducts) {
      if (record.eligible && productById(record.variant.id) == null) _products.add(record.variant);
    }
    _loaded = true;
  }

  @visibleForTesting
  SkinCatalog.testOnly(
    List<SkinLesson> lessons,
    List<IngredientNode> ingredients,
    List<ProductVariant> products, {
    List<ReviewedPlan> plans = const [],
  }) {
    _lessons.addEntries(lessons.map((l) => MapEntry(l.id, l)));
    _ingredients.addAll(ingredients);
    _products.addAll(products);
    _planRecords = List.unmodifiable(plans);
    _loaded = true;
  }

  /// Get lesson by ID
  SkinLesson? lessonById(String id) => _lessons[id];

  /// All lessons
  List<SkinLesson> get allLessons => _lessons.values.toList();

  /// Lessons filtered by category
  List<SkinLesson> lessonsIn(SkinCategory cat) => _lessons.values.where((l) => l.category == cat).toList();

  /// Lessons that have approved text content (read capability)
  List<SkinLesson> get readableLessons => _lessons.values.where((l) => l.hasApprovedText).toList();

  /// Lessons eligible for routine builder (recommend capability)
  List<SkinLesson> get recommendableLessons => _lessons.values
      .where(
        (l) =>
            l.canRecommend &&
            !l.isBlockedFromCoaching &&
            l.route == ContentRoute.routine &&
            l.steps.any((s) => s.routineRule != null),
      )
      .toList();

  List<RoutineStep> routineSteps(RoutineSetup setup) {
    final remaining = {'AM': setup.amTimeMinutes, 'PM': setup.pmTimeMinutes};
    final steps = <RoutineStep>[];
    for (final guide in recommendableLessons) {
      for (final (index, action) in guide.steps.indexed) {
        final rule = action.routineRule;
        if (rule == null ||
            !remaining.containsKey(rule.period) ||
            rule.minutes <= 0 ||
            rule.reason.trim().isEmpty) {
          continue;
        }
        if ((rule.skinTypes.isNotEmpty && !rule.skinTypes.contains(setup.skinType)) ||
            (rule.sensitivities.isNotEmpty && !rule.sensitivities.contains(setup.sensitivity)) ||
            (rule.adultsOnly &&
                !const {'18-25', '26-35', '36-45', '46-55', '55+'}.contains(setup.ageRange))) {
          continue;
        }
        final time = remaining[rule.period];
        if (time != null && time < rule.minutes) continue;
        final step = RoutineStep(
          id: '${guide.id}:${guide.revision}:$index',
          name: action.label,
          description: rule.reason,
          iconName: guide.category.iconName,
          period: rule.period,
          lessonId: guide.id,
          lessonRevision: guide.revision,
          lessonStepIndex: index,
          sortOrder: steps.length,
        );
        if (!allowsStep(step)) continue;
        steps.add(step);
        if (time != null) remaining[rule.period] = time - rule.minutes;
      }
    }
    return steps;
  }

  bool allowsStep(RoutineStep step, {bool schedule = false}) {
    final lesson = _lessons[step.lessonId];
    final index = step.lessonStepIndex;
    return lesson != null &&
        lesson.canRecommend &&
        !lesson.isBlockedFromCoaching &&
        lesson.route == ContentRoute.routine &&
        index != null &&
        index >= 0 &&
        index < lesson.steps.length &&
        lesson.revision == step.lessonRevision &&
        lesson.steps[index].safety != SafetyLevel.blocked &&
        lesson.steps[index].routineRule?.period == step.period &&
        (!schedule || lesson.canSchedule);
  }

  /// Search all member records. Unverified allergy data never passes exclusions.
  SearchResultSet search(
    String query, {
    SkinCategory? category,
    ContentRoute? route,
    Set<String> exclusions = const {},
    String language = 'en',
  }) {
    final q = foldText(query.trim());
    if (q.isEmpty && category == null && route == null && exclusions.isEmpty) return SearchResultSet.empty();
    final words = q.isEmpty ? const <String>[] : q.split(RegExp(r'\s+'));

    final lessons = <SearchResult>[];
    final ingredients = <IngredientNode>[];
    bool matches(Iterable<String> fields) => words.every(foldText(fields.join(' ')).contains);

    for (final lesson in _lessons.values) {
      if (category != null && lesson.category != category) continue;
      if (route != null && lesson.route != route) continue;
      if (exclusions.isNotEmpty &&
          (!(lesson.route == ContentRoute.food || lesson.route == ContentRoute.drink) ||
              !lesson.reviewedFreeFrom.containsAll(exclusions))) {
        continue;
      }

      final linked = _ingredients.where(
        (node) => node.route == lesson.route && node.linkedLessonIds.contains(lesson.id),
      );
      final searchText = foldText(
        [
          lesson.name,
          lesson.searchTerms,
          lesson.detail,
          lesson.format.label,
          lesson.route.label,
          lesson.category.label,
          ...lesson.items.map((i) => i.name),
          for (final item in lesson.items)
            if (item.foodLibraryId case final String id) FoodLibrary.byId(id)?.nameFor(language) ?? '',
          for (final node in linked) ...[node.name, ...node.aliases],
        ].join(' '),
      );
      if (words.every(searchText.contains)) {
        final title = foldText(lesson.name);
        final score = words.where(title.startsWith).length;
        lessons.add(SearchResult(lesson: lesson, score: score));
      }
    }

    for (final ing in _ingredients) {
      if (exclusions.isNotEmpty ||
          (category != null && category != SkinCategory.ingredients) ||
          (route != null && route != ing.route)) {
        continue;
      }
      final localizedName = ing.foodLibraryId == null
          ? ''
          : FoodLibrary.byId(ing.foodLibraryId!)?.nameFor(language) ?? '';
      final searchText = foldText('${ing.name} ${ing.aliases.join(' ')} ${ing.route.label} $localizedName');
      if (words.every(searchText.contains)) {
        ingredients.add(ing);
      }
    }

    lessons.sort((a, b) {
      final score = b.score.compareTo(a.score);
      return score != 0 ? score : foldText(a.lesson.name).compareTo(foldText(b.lesson.name));
    });
    return SearchResultSet(
      lessons: lessons,
      ingredients: ingredients,
      products: [
        if (exclusions.isEmpty &&
            (category == null || category == SkinCategory.products) &&
            (route == null || route == ContentRoute.product))
          for (final product in _products)
            if (matches([product.name, product.brand, product.category, ...product.ingredients])) product,
      ],
      plans: [
        if (exclusions.isEmpty &&
            (category == null || category == SkinCategory.plans) &&
            (route == null || route == ContentRoute.food))
          for (final plan in plans)
            if (matches([
              plan.name,
              'diet plan',
              plan.eligibility,
              for (final day in plan.days) ...[day.label, ...day.items.map((item) => item.name)],
            ]))
              plan,
      ],
    );
  }

  /// Get ingredients
  List<IngredientNode> get ingredients => List.unmodifiable(_ingredients);
  IngredientNode? ingredientById(String id) {
    for (final i in _ingredients) {
      if (i.id == id) return i;
    }
    return null;
  }

  /// Ingredient graph node for a FoodLibrary record, when one is linked.
  IngredientNode? ingredientByFoodLibraryId(String foodId, {ContentRoute? route}) {
    for (final i in _ingredients) {
      if (i.foodLibraryId == foodId && (route == null || i.route == route)) return i;
    }
    return null;
  }

  /// Get products
  List<ProductVariant> get products => List.unmodifiable(_products);
  ProductVariant? productById(String id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Regional label review and approved graph relationships.
  ReviewedProduct? productReview(String id) {
    if (productById(id) == null) return null;
    for (final record in releasedProducts) {
      if (record.variant.id == id && record.eligible) return record;
    }
    return null;
  }

  /// Verified finished weight of one serving, in grams.
  double? basePortionGrams(SkinLesson lesson) {
    if (!lesson.hasVerifiedPortion) return null;
    return lesson.finishedYieldGrams! / lesson.measuredServings!;
  }

  /// Scale a lesson's measured base portion. Returns null when any edible
  /// line lacks a FoodLibrary match or usable per-100 g values.
  List<PortionLine>? portionLines(SkinLesson lesson, {String language = 'en', double factor = 1}) {
    if (!lesson.hasVerifiedPortion || !factor.isFinite || factor <= 0 || (factor != 1 && !lesson.canScale)) {
      return null;
    }
    final out = <PortionLine>[];
    for (final item in lesson.consumableItems) {
      final id = item.foodLibraryId;
      final food = id == null ? null : FoodLibrary.byId(id);
      final grams = item.grams! * factor / lesson.measuredServings!;
      if (food == null || !food.completeMacros || !grams.isFinite || grams <= 0) return null;
      out.add(PortionLine(foodId: food.id, name: food.nameFor(language), grams: grams, per100: food.per100));
    }
    return out.isEmpty ? null : out;
  }

  /// Category tiles for Explore screen
  List<CategoryTile> getExploreTiles() => [
    CategoryTile(category: SkinCategory.routines, featured: true),
    CategoryTile(category: SkinCategory.food, featured: true),
    CategoryTile(category: SkinCategory.drinks, featured: true),
    CategoryTile(category: SkinCategory.plans),
    CategoryTile(category: SkinCategory.homemade),
    CategoryTile(category: SkinCategory.commercial),
    CategoryTile(category: SkinCategory.products),
    CategoryTile(category: SkinCategory.ingredients),
  ];
}

/// Search result container
@immutable
class SearchResultSet {
  const SearchResultSet({
    this.lessons = const [],
    this.ingredients = const [],
    this.products = const [],
    this.plans = const [],
  });

  final List<SearchResult> lessons;
  final List<IngredientNode> ingredients;
  final List<ProductVariant> products;
  final List<ReviewedPlan> plans;

  int get length => lessons.length + ingredients.length + products.length + plans.length;
  bool get isEmpty => length == 0;

  factory SearchResultSet.empty() => const SearchResultSet();
}
