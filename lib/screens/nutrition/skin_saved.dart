// Skin & Nutrition — Saved Guides Screen
// Bookmark list with resume positions

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_nutrition.dart';
import '../../../services/skin_catalog.dart';
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ui_kit.dart';
import 'skin_lesson.dart';

class SkinSavedScreen extends StatefulWidget {
  const SkinSavedScreen({super.key, required this.onExplore});
  final VoidCallback onExplore;

  @override
  State<SkinSavedScreen> createState() => _SkinSavedScreenState();
}

class _SkinSavedScreenState extends State<SkinSavedScreen> {
  final SkinCatalog _catalog = SkinCatalog.instance;
  final SkinState _skinState = SkinState.instance;
  List<SavedLessonEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    _loadEntries();
    _skinState.addListener(_refresh);
  }

  void _refresh() => setState(_loadEntries);

  @override
  void dispose() {
    _skinState.removeListener(_refresh);
    super.dispose();
  }

  void _loadEntries() {
    final saved = _skinState.saved;
    final lessons = _catalog.allLessons;

    final Map<String, int> lessonOrder = {};
    final Map<String, SkinLesson> lessonById = {};
    for (var i = 0; i < lessons.length; i++) {
      lessonOrder[lessons[i].id] = i;
      lessonById[lessons[i].id] = lessons[i];
    }

    _entries = [
      for (final entry in saved.values)
        SavedLessonEntry(
          lesson: lessonById[entry.lessonId],
          entry: entry,
          position: lessonOrder[entry.lessonId] ?? lessons.length,
        ),
    ]..sort((a, b) => a.position.compareTo(b.position));
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;

    final history = _skinState.completionDates;
    if (_entries.isEmpty && history.isEmpty) {
      return _EmptyState(onExplore: widget.onExplore);
    }

    return CustomScrollView(
      slivers: [
        // Header
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Text(
              t.saved,
              style: AppTheme.d(22, weight: FontWeight.w700, color: gc.text, height: 1.1),
            ),
          ),
        ),
        // List
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final e = _entries[index];
              if (e.lesson == null) {
                return ListTile(
                  title: Text(t.skinLessonNotFound),
                  trailing: IconButton(
                    tooltip: t.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _skinState.toggleSaved(e.entry.lessonId),
                  ),
                );
              }
              return _SavedEntryTile(entry: e);
            }, childCount: _entries.length),
          ),
        ),
        if (history.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(t.skinCompletion, style: AppTheme.f(20, color: gc.text)),
            ),
          ),
        SliverList.builder(
          itemCount: history.length,
          itemBuilder: (_, index) {
            final day = history[index];
            final periods = _skinState.getDayCompletions(day);
            return ListTile(
              title: Text(MaterialLocalizations.of(context).formatMediumDate(day)),
              subtitle: Text(
                [
                  for (final period in periods.entries)
                    '${period.key}: ${period.value.values.where((s) => s == StepStatus.done).length} ${t.done}, '
                        '${period.value.values.where((s) => s == StepStatus.skipped).length} ${t.skinSkipped}',
                ].join('\n'),
              ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }
}

class SavedLessonEntry {
  const SavedLessonEntry({this.lesson, required this.entry, required this.position});
  final SkinLesson? lesson;
  final SavedLesson entry;
  final int position;
}

class _SavedEntryTile extends StatelessWidget {
  const _SavedEntryTile({required this.entry});

  final SavedLessonEntry entry;

  @override
  Widget build(BuildContext context) {
    final lesson = entry.lesson;
    if (lesson == null) return const SizedBox.shrink();

    final gc = context.gc;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: gc.bgRaised,
        margin: EdgeInsets.zero,
        child: ListTile(
          minTileHeight: 64,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SkinLessonScreen(
                lessonId: lesson.id,
                startChapter: entry.entry.revision == lesson.revision ? entry.entry.chapterIndex : 0,
              ),
            ),
          ),
          leading: Icon(lesson.category.iconName.phosphorIcon, color: gc.accent),
          title: Text(lesson.name),
          subtitle: Text(lesson.isReferenceArticle ? t.skinReferenceArticle : lesson.format.label),
          trailing: SkinState.instance.isSaved(lesson.id)
              ? IconButton(
                  tooltip: t.delete,
                  onPressed: () => SkinState.instance.toggleSaved(lesson.id),
                  icon: Icon(PhosphorIconsRegular.bookmarkSimple, color: gc.accent),
                )
              : const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onExplore});
  final VoidCallback onExplore;
  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(PhosphorIconsRegular.bookmarkSimple, size: 64, color: gc.textTertiary),
              const SizedBox(height: 20),
              Text(
                t.noSavedGuidesYet,
                textAlign: TextAlign.center,
                style: AppTheme.f(20, weight: FontWeight.w700, color: gc.text, height: 1.3),
              ),
              const SizedBox(height: 10),
              Text(
                t.saveGuidesToFindThemHere,
                textAlign: TextAlign.center,
                style: AppTheme.f(14, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 20),
              PrimaryButton(label: t.exploreGuides, onTap: onExplore),
            ],
          ),
        ),
      ),
    );
  }
}
