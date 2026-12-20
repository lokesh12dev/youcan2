// Skin & Nutrition — Explore Screen
// Category-first browsing with search, honest empty states

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_nutrition.dart';
import '../../../services/skin_catalog.dart' show SearchResultSet, SkinCatalog;
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ui_kit.dart';
import 'skin_category.dart';
import 'skin_heading.dart';
import 'skin_lesson.dart';
import 'skin_library.dart';
import 'skin_plan.dart';
import 'skin_routine.dart';
import 'skin_setup.dart';
import 'skin_video_library.dart';

class SkinExploreScreen extends StatefulWidget {
  const SkinExploreScreen({super.key, this.onOpenRoutine});

  /// Switches the hub to the My Routine tab when the routine entry is tapped.
  final VoidCallback? onOpenRoutine;

  @override
  State<SkinExploreScreen> createState() => _SkinExploreScreenState();
}

class _SkinExploreScreenState extends State<SkinExploreScreen> {
  static const _editorialImageAssets = [
    'assets/skin/editorial/daily-routines.jpg',
    'assets/skin/editorial/food-recipes.jpg',
    'assets/skin/editorial/glow-drinks.jpg',
    'assets/skin/editorial/diet-plans.jpg',
    'assets/skin/editorial/homemade-masks.jpg',
    'assets/skin/editorial/ingredients.jpg',
  ];

  final SkinCatalog _catalog = SkinCatalog.instance;
  final SkinState _skinState = SkinState.instance;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  SearchResultSet? _searchResults;
  bool _filtersOpen = false;
  bool _editorialImagesPrefetched = false;
  final _exclusions = <String>{};
  ContentRoute? _route;

  @override
  void initState() {
    super.initState();
    _skinState.addListener(_onSkinChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_editorialImagesPrefetched) return;
    _editorialImagesPrefetched = true;
    for (final asset in _editorialImageAssets) {
      precacheImage(AssetImage(asset), context, onError: (_, _) {});
    }
  }

  @override
  void dispose() {
    _skinState.removeListener(_onSkinChanged);
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSkinChanged() {
    if (mounted) setState(() {});
  }

  void _onSearchChanged(String query) {
    if (query.trim().isEmpty && _exclusions.isEmpty && _route == null) {
      setState(() {
        _searchResults = null;
      });
      return;
    }
    final results = _catalog.search(query, exclusions: _exclusions, route: _route, language: appLanguage);
    setState(() {
      _searchResults = results;
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _searchFocus.unfocus();
    _onSearchChanged('');
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        // Search bar
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _SearchBar(
                        controller: _searchController,
                        focusNode: _searchFocus,
                        onChanged: _onSearchChanged,
                        onClear: _clearSearch,
                      ),
                    ),
                    IconButton(
                      tooltip: t.filters,
                      isSelected: _filtersOpen || _exclusions.isNotEmpty || _route != null,
                      onPressed: () => setState(() => _filtersOpen = !_filtersOpen),
                      icon: const Icon(Icons.tune),
                    ),
                  ],
                ),
                if (_filtersOpen || _exclusions.isNotEmpty || _route != null) ...[
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (route, label) in [
                        (ContentRoute.food, t.skinFoodRecipes),
                        (ContentRoute.drink, t.skinGlowDrinks),
                        (ContentRoute.routine, t.skinDailyRoutines),
                        (ContentRoute.topical, t.skinTopicalUse),
                        (ContentRoute.product, t.skinSkincareProducts),
                      ])
                        FilterChip(
                          label: Text(label),
                          selected: _route == route,
                          onSelected: (selected) {
                            _route = selected ? route : null;
                            _onSearchChanged(_searchController.text);
                          },
                        ),
                    ],
                  ),
                  Text(t.skinCheckedExclusions),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (id, label) in [
                        ('wheat', t.skinExcludeWheat),
                        ('dairy', t.skinExcludeDairy),
                        ('treeNut', t.skinExcludeTreeNuts),
                      ])
                        FilterChip(
                          label: Text(label),
                          selected: _exclusions.contains(id),
                          onSelected: (checked) {
                            if (checked) {
                              _exclusions.add(id);
                            } else {
                              _exclusions.remove(id);
                            }
                            _onSearchChanged(_searchController.text);
                          },
                        ),
                    ],
                  ),
                  if (_exclusions.isNotEmpty || _route != null)
                    TextButton(onPressed: _resetFilters, child: Text(t.skinResetFilters)),
                ],
              ],
            ),
          ),
        ),
        if (_searchResults != null)
          SliverToBoxAdapter(child: _SearchResultsSection(results: _searchResults!))
        else ...[
          SliverToBoxAdapter(child: _BuildRoutineEntry(onOpenRoutine: widget.onOpenRoutine)),
          SliverToBoxAdapter(
            child: _VideoLibraryEntry(
              onTap: () {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SkinVideoLibraryScreen()));
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Text(t.skinBrowseTopics, style: Theme.of(context).textTheme.titleLarge),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1080),
                      child: LayoutBuilder(
                        builder: (context, grid) {
                          final columns = (grid.maxWidth / (166 * scale)).floor().clamp(1, 4);
                          final width = (grid.maxWidth - (columns - 1) * 12) / columns;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final tile in _catalog.getExploreTiles())
                                SizedBox(
                                  width: width,
                                  child: _CategoryTile(tile: tile),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.skinStartLearning, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  for (final id in ['reference:daily-care', 'reference:product-label'])
                    if (_catalog.lessonById(id) case final SkinLesson lesson)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _SearchResultLessonTile(result: SearchResult(lesson: lesson, score: 0)),
                      ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(child: _SavedResumeSection()),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ],
    );
  }

  void _resetFilters() {
    _exclusions.clear();
    _route = null;
    _filtersOpen = false;
    _onSearchChanged(_searchController.text);
  }
}

class _VideoLibraryEntry extends StatelessWidget {
  const _VideoLibraryEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Material(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: gc.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: gc.accentSoft, borderRadius: BorderRadius.circular(14)),
                  child: Icon(Icons.video_library_outlined, color: gc.accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.skinExploreOriginalVideoLibrary,
                        style: AppTheme.f(16, weight: FontWeight.w700, color: gc.text),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        t.skinExplorePublishedLessons,
                        style: AppTheme.f(12.5, color: gc.textSecondary),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded, size: 16, color: gc.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: gc.border),
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Icon(PhosphorIconsRegular.magnifyingGlass, size: 20, color: gc.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              decoration: InputDecoration(
                hintText: t.skinSearchHint,
                hintStyle: AppTheme.f(15, weight: FontWeight.w500, color: gc.textTertiary),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              style: AppTheme.f(15, weight: FontWeight.w500, color: gc.text),
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
            ),
          ),
          if (controller.text.isNotEmpty)
            IconButton(tooltip: t.clearSearch, onPressed: onClear, icon: const Icon(Icons.close)),
        ],
      ),
    );
  }
}

class _SearchResultsSection extends StatelessWidget {
  const _SearchResultsSection({required this.results});

  final SearchResultSet results;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final total = results.length;

    if (results.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: _EmptyState(title: t.skinNoResults, subtitle: t.skinNoResultsHint),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Text(
            '$total ${total == 1 ? t.result : t.results}',
            style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.textSecondary),
          ),
        ),
        for (final product in results.products)
          ListTile(
            leading: const Icon(PhosphorIconsRegular.flask),
            title: Text(product.name),
            subtitle: Text('${product.brand} · ${product.category}'),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => SkinProductScreen(productId: product.id))),
          ),
        for (final plan in results.plans)
          ListTile(
            leading: const Icon(PhosphorIconsRegular.calendar),
            title: Text(plan.name),
            subtitle: Text(t.skinDietPlans),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => SkinPlanScreen(planId: plan.id))),
          ),
        if (results.lessons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: results.lessons.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _SearchResultLessonTile(result: results.lessons[i]),
            ),
          ),
        if (results.ingredients.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    t.skinIngredients,
                    style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.textSecondary),
                  ),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: results.ingredients.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _SearchResultIngredientTile(ingredient: results.ingredients[i]),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SearchResultLessonTile extends StatelessWidget {
  const _SearchResultLessonTile({required this.result});

  final SearchResult result;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final lesson = result.lesson;
    final cat = lesson.category;

    return Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SkinLessonScreen(lessonId: lesson.id))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gc.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: gc.accentSoft, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Icon(cat.iconName.phosphorIcon, size: 20, color: gc.accent)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          lesson.name,
                          style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    lesson.detail,
                    style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary),
                  ),
                  if (lesson.isReferenceArticle)
                    Text(t.skinReferenceArticle, style: AppTheme.f(13, color: gc.accent))
                  else
                    _CapabilityBadges(lesson: lesson),
                ],
              ),
            ),
            Icon(PhosphorIconsRegular.caretRight, size: 20, color: gc.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _SearchResultIngredientTile extends StatelessWidget {
  const _SearchResultIngredientTile({required this.ingredient});

  final IngredientNode ingredient;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SkinIngredientScreen(ingredientId: ingredient.id))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gc.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: gc.sageSoft, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Icon(PhosphorIconsRegular.leaf, size: 20, color: gc.sage)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ingredient.name,
                    style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ingredient.route.filterLabel,
                    style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(PhosphorIconsRegular.caretRight, size: 20, color: gc.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.tile});

  final CategoryTile tile;

  @override
  Widget build(BuildContext context) {
    final cat = tile.category;
    final catalog = SkinCatalog.instance;
    final image = _imageFor(cat);
    final contentCount = switch (cat) {
      SkinCategory.ingredients => catalog.ingredients.length,
      SkinCategory.products => catalog.products.length,
      SkinCategory.plans => catalog.plans.length,
      _ => catalog.lessonsIn(cat).length,
    };
    final countLabel = switch (cat) {
      SkinCategory.ingredients when contentCount > 0 => '$contentCount ${t.skinIngredients.toLowerCase()}',
      SkinCategory.products when contentCount > 0 => '$contentCount ${t.skinSkincareProducts.toLowerCase()}',
      SkinCategory.plans when contentCount > 0 => '$contentCount ${t.skinDietPlans.toLowerCase()}',
      SkinCategory.products || SkinCategory.plans => t.lessonPlural(catalog.lessonsIn(cat).length),
      _ => t.lessonPlural(contentCount),
    };
    return Pressable(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => switch (cat) {
            SkinCategory.ingredients => const SkinIngredientIndexScreen(),
            SkinCategory.products => const SkinProductShelfScreen(),
            SkinCategory.plans => const SkinPlanScreen(),
            _ => SkinCategoryScreen(category: cat),
          },
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: AspectRatio(
          aspectRatio: 1.18,
          child: _CategoryArtwork(cat: cat, image: image, countLabel: countLabel),
        ),
      ),
    );
  }

  String? _imageFor(SkinCategory category) => switch (category) {
    SkinCategory.routines => 'assets/skin/editorial/daily-routines.jpg',
    SkinCategory.food => 'assets/skin/editorial/food-recipes.jpg',
    SkinCategory.drinks => 'assets/skin/editorial/glow-drinks.jpg',
    SkinCategory.plans => 'assets/skin/editorial/diet-plans.jpg',
    SkinCategory.homemade => 'assets/skin/editorial/homemade-masks.jpg',
    SkinCategory.ingredients => 'assets/skin/editorial/ingredients.jpg',
    _ => null,
  };
}

class _CategoryArtwork extends StatelessWidget {
  const _CategoryArtwork({required this.cat, required this.image, required this.countLabel});

  final SkinCategory cat;
  final String? image;
  final String countLabel;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final toneColor = cat == SkinCategory.ingredients ? gc.sage : gc.accent;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (image case final String asset)
          Image.asset(asset, fit: BoxFit.cover, errorBuilder: (_, _, _) => _artFallback(gc, toneColor))
        else
          _artFallback(gc, toneColor),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.08),
                Colors.black.withValues(alpha: 0.18),
                Colors.black.withValues(alpha: 0.82),
              ],
              stops: const [0, 0.42, 1],
            ),
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.54),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: Text(
              countLabel,
              style: AppTheme.s(11, weight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ),
        Positioned(
          left: 14,
          right: 12,
          bottom: 14,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  cat.localizedTitle,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.f(16, weight: FontWeight.w700, color: Colors.white, height: 1.12),
                ),
              ),
              const SizedBox(width: 8),
              Icon(PhosphorIconsRegular.arrowUpRight, size: 19, color: Colors.white),
            ],
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _artFallback(GymColors gc, Color toneColor) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [toneColor.withValues(alpha: 0.62), gc.bgRaised, gc.bg],
      ),
    ),
    child: Center(child: Icon(cat.iconName.phosphorIcon, size: 58, color: toneColor.withValues(alpha: 0.7))),
  );
}

class _BuildRoutineEntry extends StatelessWidget {
  const _BuildRoutineEntry({this.onOpenRoutine});

  final VoidCallback? onOpenRoutine;

  Future<void> _open(BuildContext context) async {
    final hasRoutine = SkinState.instance.routine != null;
    if (hasRoutine) {
      if (onOpenRoutine != null) {
        onOpenRoutine!();
        return;
      }
      // Standalone fallback (Explore outside the hub).
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const SkinRoutineScreen(embedded: false)));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SkinSetupScreen()));
    if (!context.mounted) return;
    if (SkinState.instance.routine != null) onOpenRoutine?.call();
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final state = SkinState.instance;
    final now = DateTime.now();
    final period = now.hour < 12 ? 'AM' : 'PM';
    final routine = state.routine;
    final steps =
        routine
            ?.stepsFor(period)
            .where((step) => step.isPersonal || SkinCatalog.instance.allowsStep(step))
            .toList() ??
        [];
    final stats = state.getPeriodStats(now, period, steps);
    final next = steps
        .where(
          (step) => !state.isPaused(step.id) && state.getStatus(now, period, step.id) == StepStatus.ready,
        )
        .firstOrNull;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: gc.accentSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: gc.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            routine == null ? t.skinBuildRoutine : t.skinTodayRoutine,
            style: AppTheme.f(22, weight: FontWeight.w800, color: gc.text),
          ),
          const SizedBox(height: 4),
          Text(
            routine == null
                ? t.skinBuildRoutineHint
                : '${period == 'AM' ? t.am : t.pm} · ${t.completion} ${stats.done}/${stats.total}'
                      '${next == null ? '' : ' · ${next.name}'}',
            style: AppTheme.f(15, color: gc.textSecondary),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: routine == null ? t.skinStartAssessment : t.skinMyRoutine,
            onTap: () => _open(context),
          ),
        ],
      ),
    );
  }
}

class _SavedResumeSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final saved = SkinState.instance.saved;
    final resume = SkinState.instance.resumePositions;

    if (saved.isEmpty && resume.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.skinSavedAndResume,
            style: AppTheme.f(13.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.2),
          ),
          const SizedBox(height: 12),
          if (resume.isNotEmpty) ...[
            Text(
              t.skinContinueWhereLeftOff,
              style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.textSecondary),
            ),
            const SizedBox(height: 8),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: resume.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final entry = resume.values.elementAt(i);
                final lesson = SkinCatalog.instance.lessonById(entry.lessonId);
                if (lesson == null) return const SizedBox.shrink();
                return _ResumeTile(lesson: lesson, entry: entry);
              },
            ),
            const SizedBox(height: 16),
          ],
          if (saved.isNotEmpty) ...[
            Text(
              t.skinSavedGuides,
              style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.textSecondary),
            ),
            const SizedBox(height: 8),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: saved.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final entry = saved.values.elementAt(i);
                final lesson = SkinCatalog.instance.lessonById(entry.lessonId);
                if (lesson == null) return const SizedBox.shrink();
                return _SavedTile(lesson: lesson, entry: entry);
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _ResumeTile extends StatelessWidget {
  const _ResumeTile({required this.lesson, required this.entry});

  final SkinLesson lesson;
  final SavedLesson entry;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final chapterText = entry.chapterIndex != null ? '${t.chapter} ${entry.chapterIndex! + 1}' : '';

    return Pressable(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SkinLessonScreen(
            lessonId: lesson.id,
            startChapter: entry.revision == lesson.revision ? entry.chapterIndex : 0,
          ),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gc.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: gc.accentSoft, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Icon(lesson.category.iconName.phosphorIcon, size: 20, color: gc.accent)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$chapterText ${t.resume}',
                    style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.accent),
                  ),
                ],
              ),
            ),
            Icon(PhosphorIconsRegular.arrowRight, size: 20, color: gc.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _SavedTile extends StatelessWidget {
  const _SavedTile({required this.lesson, required this.entry});

  final SkinLesson lesson;
  final SavedLesson entry;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;

    return Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SkinLessonScreen(lessonId: lesson.id))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gc.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: gc.accentSoft, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Icon(lesson.category.iconName.phosphorIcon, size: 20, color: gc.accent)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    t.saved,
                    style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary),
                  ),
                ],
              ),
            ),
            Pressable(
              onTap: () => SkinState.instance.toggleSaved(lesson.id),
              child: Icon(PhosphorIconsRegular.bookmarkSimple, size: 22, color: gc.accent),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: gc.border),
      ),
      child: Column(
        children: [
          Icon(PhosphorIconsRegular.magnifyingGlass, size: 48, color: gc.textTertiary),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTheme.f(17, weight: FontWeight.w700, color: gc.text, height: 1.2),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTheme.f(14, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _CapabilityBadges extends StatelessWidget {
  const _CapabilityBadges({required this.lesson});

  final SkinLesson lesson;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final badges = <Widget>[];

    if (lesson.hasApprovedMedia) {
      badges.add(_Badge(icon: PhosphorIconsRegular.filmStrip, label: t.video));
    }
    if (lesson.hasApprovedText) {
      badges.add(_Badge(icon: PhosphorIconsRegular.listBullets, label: t.guide));
    }
    if (lesson.canScale) {
      badges.add(_Badge(icon: PhosphorIconsRegular.ruler, label: t.scale, color: gc.sage));
    }
    if (lesson.canLog) {
      badges.add(_Badge(icon: PhosphorIconsRegular.plus, label: t.log, color: gc.accent));
    }
    if (lesson.safety == SafetyLevel.caution || lesson.safety == SafetyLevel.warning) {
      badges.add(_Badge(icon: PhosphorIconsRegular.warning, label: t.caution, color: gc.warn));
    }
    if (lesson.isBlockedFromCoaching) {
      badges.add(_Badge(icon: PhosphorIconsRegular.prohibit, label: t.coachingExcluded, color: gc.danger));
    }

    if (badges.isEmpty) return const SizedBox.shrink();

    return Wrap(spacing: 6, runSpacing: 4, children: badges);
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final c = color ?? gc.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: c),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTheme.f(9.5, weight: FontWeight.w700, color: c),
          ),
        ],
      ),
    );
  }
}
