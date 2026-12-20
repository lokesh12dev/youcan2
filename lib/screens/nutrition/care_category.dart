// One care category: a portrait grid of every video in the selected Skin or
// Hair category, with in-category search and saved-state awareness.

import 'package:flutter/material.dart';

import '../../../models/care_video.dart';
import '../../../services/care_video_store.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import 'care_lesson.dart';
import 'care_style.dart';
import 'care_widgets.dart';
import 'skin_heading.dart';

class CareCategoryScreen extends StatefulWidget {
  const CareCategoryScreen({
    super.key,
    required this.catalogue,
    required this.domain,
    required this.categoryId,
  });

  final CareCatalogue catalogue;
  final String domain;
  final String categoryId;

  @override
  State<CareCategoryScreen> createState() => _CareCategoryScreenState();
}

class _CareCategoryScreenState extends State<CareCategoryScreen> {
  final _store = CareStore.instance;
  final _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStore);
    if (!_store.isLoaded) _store.load();
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
    _search.dispose();
    super.dispose();
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  Future<void> _openLesson(CareVideo video) async {
    await _store.markOpened(video.id);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => CareLessonScreen(catalogue: widget.catalogue, video: video)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final category = widget.catalogue.category(widget.domain, widget.categoryId);
    final all = widget.catalogue.videosIn(widget.domain, widget.categoryId);
    final needle = _query.trim().toLowerCase();
    final videos = needle.isEmpty
        ? all
        : all
              .where((video) => '${video.title} ${video.category}'.toLowerCase().contains(needle))
              .toList(growable: false);
    final side = careSidePadding(context);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: CareMaxWidth(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: Row(
                    children: [
                      const SkinBackButton(),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'YOUCAN',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10,
                                letterSpacing: 3.2,
                                fontWeight: FontWeight.w800,
                                color: gc.accent,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Skin & Nutrition',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: gc.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (category == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'This collection is not available.',
                      style: TextStyle(fontSize: 14, color: gc.textSecondary),
                    ),
                  ),
                ),
              )
            else ...[
              SliverToBoxAdapter(
                child: CareMaxWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: gc.accentSoft,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(careCategoryIcon(category.id), size: 26, color: gc.accent),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${careDomainLabel(widget.domain).toUpperCase()} CARE',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 10,
                                      letterSpacing: 2,
                                      fontWeight: FontWeight.w700,
                                      color: gc.accent,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(category.name, style: AppTheme.heading(30, color: gc.text)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          careCategoryBlurb(category.id),
                          style: TextStyle(fontSize: 13, height: 1.45, color: gc.textSecondary),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          needle.isEmpty
                              ? '${all.length} demonstrations'
                              : '${videos.length} of ${all.length} demonstrations',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: gc.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        CareSearchField(
                          controller: _search,
                          hint: 'Search in ${category.name}',
                          onChanged: (value) => setState(() => _query = value),
                          onClear: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (videos.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.search_off_rounded, size: 42, color: gc.textTertiary),
                          const SizedBox(height: 10),
                          Text(
                            'No videos match “$_query”',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: gc.text,
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                            label: const Text('Clear search'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, 20, side, 16),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 230,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 9 / 14,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final video = videos[index];
                        return CareVideoTile(
                          video: video,
                          saved: _store.isSaved(video.id),
                          onTap: () => _openLesson(video),
                        );
                      },
                      childCount: videos.length,
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + 12 * scale),
                  child: Text(
                    'Wellness content is general education, not medical advice.',
                    style: TextStyle(fontSize: 11.5, height: 1.5, color: gc.textTertiary),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
