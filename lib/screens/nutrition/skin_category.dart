// Skin & Nutrition — Category Collection Screen
// List of lessons in a category with filters

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_nutrition.dart';
import '../../../services/skin_catalog.dart';
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ui_kit.dart';
import 'skin_heading.dart';
import 'skin_lesson.dart';

class SkinCategoryScreen extends StatefulWidget {
  const SkinCategoryScreen({super.key, required this.category});

  final SkinCategory category;

  @override
  State<SkinCategoryScreen> createState() => _SkinCategoryScreenState();
}

class SkinCategoryLessonLinks extends StatelessWidget {
  const SkinCategoryLessonLinks({super.key, required this.category});
  final SkinCategory category;

  @override
  Widget build(BuildContext context) {
    final lessons = SkinCatalog.instance.lessonsIn(category);
    return Column(
      children: [
        for (final lesson in [...lessons.where((l) => l.hasVideo), ...lessons.where((l) => !l.hasVideo)])
          ListTile(
            minTileHeight: 56,
            leading: Icon(
              lesson.hasVideo ? PhosphorIconsRegular.playCircle : PhosphorIconsRegular.bookOpen,
              color: context.gc.accent,
            ),
            title: Text(lesson.name),
            subtitle: Text(lesson.hasVideo ? t.video : lesson.detail),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => SkinLessonScreen(lessonId: lesson.id))),
          ),
      ],
    );
  }
}

class _SkinCategoryScreenState extends State<SkinCategoryScreen> {
  final SkinCatalog _catalog = SkinCatalog.instance;
  String _filter = 'all'; // 'all', 'video', 'written', 'readable'
  List<SkinLesson> _lessons = [];
  bool _byName = false;

  @override
  void initState() {
    super.initState();
    _loadLessons();
  }

  void _loadLessons() {
    var lessons = _catalog.lessonsIn(widget.category);
    if (_filter == 'video') {
      lessons = lessons.where((l) => l.hasVideo).toList();
    } else if (_filter == 'written') {
      lessons = lessons.where((l) => !l.hasVideo).toList();
    } else if (_filter == 'readable') {
      lessons = lessons.where((l) => l.hasApprovedText).toList();
    }
    if (_byName) {
      lessons.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (_filter == 'all') {
      lessons = [...lessons.where((l) => l.hasVideo), ...lessons.where((l) => !l.hasVideo)];
    }
    setState(() => _lessons = lessons);
  }

  void _openLesson(String lessonId) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SkinLessonScreen(lessonId: lessonId)));
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final cat = widget.category;

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: _CategoryHeader(category: cat, onBack: () => Navigator.of(context).pop()),
            ),
            // Filter chips
            if (_catalog.lessonsIn(cat).isNotEmpty)
              SliverToBoxAdapter(
                child: _FilterChips(
                  currentFilter: _filter,
                  onChanged: (f) => setState(() {
                    _filter = f;
                    _loadLessons();
                  }),
                  hasVideo: _catalog.lessonsIn(cat).any((l) => l.hasVideo),
                ),
              ),
            // Lesson list
            if (_lessons.length > 1)
              SliverToBoxAdapter(
                child: CheckboxListTile(
                  title: Text(t.skinSortName),
                  value: _byName,
                  onChanged: (v) {
                    _byName = v ?? false;
                    _loadLessons();
                  },
                ),
              ),
            if (_lessons.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: _EmptyCategory(category: cat))
            else
              SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  if (index < _lessons.length) {
                    return _LessonTile(lesson: _lessons[index], onTap: _openLesson);
                  }
                  return null;
                }, childCount: _lessons.length),
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({required this.category, required this.onBack});

  final SkinCategory category;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkinBackButton(onPressed: onBack),
          SkinHeading(category.localizedTitle, size: 36),
          const SizedBox(height: 2),
          Text(
            t.lessonPlural(_lessonCount(category)),
            style: AppTheme.f(13.5, weight: FontWeight.w500, color: gc.textSecondary),
          ),
        ],
      ),
    );
  }

  int _lessonCount(SkinCategory cat) => SkinCatalog.instance.lessonsIn(cat).length;
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.currentFilter, required this.onChanged, required this.hasVideo});

  final String currentFilter;
  final ValueChanged<String> onChanged;
  final bool hasVideo;

  @override
  Widget build(BuildContext context) {
    final filters = <_FilterOption>[
      _FilterOption('all', t.all, PhosphorIconsRegular.listBullets),
      if (hasVideo) _FilterOption('video', t.video, PhosphorIconsRegular.filmStrip),
      _FilterOption('written', t.guide, PhosphorIconsRegular.listBullets),
      _FilterOption('readable', t.readable, PhosphorIconsRegular.eye),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < filters.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              _FilterChip(
                option: filters[i],
                selected: currentFilter == filters[i].id,
                onTap: () => onChanged(filters[i].id),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterOption {
  const _FilterOption(this.id, this.label, this.icon);
  final String id;
  final String label;
  final IconData icon;
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.option, required this.selected, required this.onTap});

  final _FilterOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Pressable(
      onTap: onTap,
      scale: 0.95,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? gc.accentSoft : gc.bgRaised,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? gc.accent : gc.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(option.icon, size: 15, color: selected ? gc.accent : gc.textSecondary),
            const SizedBox(width: 6),
            Text(
              option.label,
              style: AppTheme.f(
                12.5,
                weight: FontWeight.w700,
                color: selected ? gc.accent : gc.text,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({required this.lesson, required this.onTap});

  final SkinLesson lesson;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final saved = SkinState.instance.isSaved(lesson.id);
    final hasVideo = lesson.hasVideo;
    final formatLabel = lesson.isReferenceArticle ? t.skinReferenceArticle : lesson.format.label;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Pressable(
        onTap: () => onTap(lesson.id),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: gc.bgRaised,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: gc.border),
            ),
            child: Row(
              children: [
                // Thumbnail / format indicator
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: gc.bgRaised2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: gc.border),
                  ),
                  child: hasVideo
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            Center(
                              child: Icon(PhosphorIconsRegular.filmStrip, size: 24, color: gc.textSecondary),
                            ),
                            Positioned(
                              bottom: 6,
                              right: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: gc.text.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  lesson.duration,
                                  style: AppTheme.f(10, weight: FontWeight.w700, color: gc.bg),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Center(
                          child: Icon(lesson.category.iconName.phosphorIcon, size: 24, color: gc.accent),
                        ),
                ),
                const SizedBox(width: 12),
                // Content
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
                          if (saved) Icon(PhosphorIconsRegular.bookmarkSimple, size: 18, color: gc.accent),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: gc.accentSoft,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              formatLabel,
                              style: AppTheme.f(9.5, weight: FontWeight.w700, color: gc.accent),
                            ),
                          ),
                          if (lesson.route != ContentRoute.routine) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: gc.sageSoft,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                lesson.route.filterLabel,
                                style: AppTheme.f(9.5, weight: FontWeight.w700, color: gc.sage),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        lesson.detail,
                        style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary),
                      ),
                      if (lesson.safety != SafetyLevel.none) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              lesson.safety == SafetyLevel.warning
                                  ? PhosphorIconsRegular.warning
                                  : PhosphorIconsRegular.info,
                              size: 12,
                              color: lesson.safety == SafetyLevel.warning ? gc.warn : gc.info,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                lesson.safetyNote ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.f(
                                  11.5,
                                  weight: FontWeight.w500,
                                  color: lesson.safety == SafetyLevel.warning ? gc.warn : gc.info,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                // Save button
                Pressable(
                  onTap: () => SkinState.instance.toggleSaved(lesson.id),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: saved ? gc.accentSoft : gc.bgRaised2,
                      shape: BoxShape.circle,
                      border: Border.all(color: saved ? gc.accent : gc.border),
                    ),
                    child: Center(
                      child: Icon(
                        PhosphorIconsRegular.bookmarkSimple,
                        size: 18,
                        color: saved ? gc.accent : gc.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyCategory extends StatelessWidget {
  const _EmptyCategory({required this.category});

  final SkinCategory category;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final lessons = SkinCatalog.instance.lessonsIn(category);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(color: gc.bgRaised2, shape: BoxShape.circle),
              child: Center(child: Icon(category.iconName.phosphorIcon, size: 36, color: gc.textTertiary)),
            ),
            const SizedBox(height: 20),
            Text(
              lessons.isEmpty ? t.skinNoReviewedContent : t.skinNoResults,
              textAlign: TextAlign.center,
              style: AppTheme.f(15, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
