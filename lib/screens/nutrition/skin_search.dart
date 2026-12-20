// Skin & Nutrition — Search Screen
// Unified search across lessons and ingredients

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_nutrition.dart';
import '../../../services/skin_catalog.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/svg_icon.dart';
import '../../../widgets/ui_kit.dart';
import 'skin_lesson.dart';
import 'skin_library.dart';

class SkinSearchScreen extends StatefulWidget {
  const SkinSearchScreen({super.key, this.initialQuery = '', this.catalog});

  final String initialQuery;

  /// Test/embedding override; the app uses the loaded singleton.
  final SkinCatalog? catalog;

  @override
  State<SkinSearchScreen> createState() => _SkinSearchScreenState();
}

class _SkinSearchScreenState extends State<SkinSearchScreen> {
  SkinCatalog get _catalog => widget.catalog ?? SkinCatalog.instance;
  final TextEditingController _controller = TextEditingController();
  String _query = '';
  SearchResultSet? _results;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery;
    _controller.text = _query;
    if (_query.isNotEmpty) _search(_query);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search(String query) {
    final results = _catalog.search(query);
    setState(() => _results = results);
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Search bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                children: [
                  RoundBtn(icon: Ic.chevronLeft, onTap: () => Navigator.of(context).pop()),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      height: 44,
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
                              controller: _controller,
                              autofocus: true,
                              decoration: InputDecoration(
                                hintText: t.skinSearchHint,
                                hintStyle: AppTheme.f(15, weight: FontWeight.w500, color: gc.textTertiary),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              style: AppTheme.f(15, weight: FontWeight.w500, color: gc.text),
                              onChanged: (v) {
                                _query = v;
                                _search(v);
                              },
                              textInputAction: TextInputAction.search,
                            ),
                          ),
                          if (_controller.text.isNotEmpty)
                            Pressable(
                              onTap: () {
                                _controller.clear();
                                setState(() => _results = null);
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(right: 14),
                                child: Icon(PhosphorIconsRegular.x, size: 20, color: gc.textSecondary),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Results
            Expanded(
              child: _results == null
                  ? Center(
                      child: Text(
                        t.skinSearchStart,
                        style: AppTheme.f(15, weight: FontWeight.w500, color: gc.textTertiary),
                      ),
                    )
                  : _results!.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(PhosphorIconsRegular.magnifyingGlass, size: 48, color: gc.textTertiary),
                            const SizedBox(height: 16),
                            Text(
                              t.skinNoResults,
                              textAlign: TextAlign.center,
                              style: AppTheme.f(17, weight: FontWeight.w700, color: gc.text, height: 1.2),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              t.skinNoResultsHint,
                              textAlign: TextAlign.center,
                              style: AppTheme.f(
                                14,
                                weight: FontWeight.w500,
                                color: gc.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        if (_results!.lessons.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              '${_results!.lessons.length} ${_results!.lessons.length == 1 ? t.result : t.results}',
                              style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.textSecondary),
                            ),
                          ),
                          for (final r in _results!.lessons) _SearchResultLessonTile(result: r),
                        ],
                        if (_results!.ingredients.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              t.skinIngredients,
                              style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.textSecondary),
                            ),
                          ),
                          for (final ing in _results!.ingredients)
                            _SearchResultIngredientTile(ingredient: ing, catalog: widget.catalog),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            lesson.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
                          ),
                        ),
                        _CapabilityBadges(lesson: lesson),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      lesson.detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(PhosphorIconsRegular.caretRight, size: 20, color: gc.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchResultIngredientTile extends StatelessWidget {
  const _SearchResultIngredientTile({required this.ingredient, this.catalog});

  final IngredientNode ingredient;
  final SkinCatalog? catalog;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => SkinIngredientScreen(ingredientId: ingredient.id, catalog: catalog)),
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
