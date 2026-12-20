// Skin & Nutrition care home — the 420-demonstration library from the
// YouCan 2.7.0 release. Organised into Skin (13 categories) and Hair
// (12 categories) domains, with a single editorial hero per domain, search,
// continue-watching, saved videos and a direct route into each category.

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../models/care_video.dart';
import '../../../services/care_video_store.dart';
import '../../../services/file_share.dart';
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/dialogs.dart';
import 'care_category.dart';
import 'care_lesson.dart';
import 'care_style.dart';
import 'care_widgets.dart';
import 'skin_heading.dart';
import 'skin_routine.dart';

class CareHomeScreen extends StatefulWidget {
  const CareHomeScreen({super.key, required this.catalogue, this.initialDomain = 'skin'});

  final CareCatalogue catalogue;
  final String initialDomain;

  static const scrollKey = Key('care-home-scroll');

  @override
  State<CareHomeScreen> createState() => _CareHomeScreenState();
}

class _CareHomeScreenState extends State<CareHomeScreen> {
  final _store = CareStore.instance;
  final _search = TextEditingController();
  late final Map<String, Map<String, List<CareVideo>>> _grouped;
  late String _domain;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _domain = widget.initialDomain;
    _grouped = {
      for (final domain in widget.catalogue.categories.keys)
        domain: {
          for (final category in widget.catalogue.categoriesFor(domain))
            category.id: widget.catalogue.videosIn(domain, category.id),
        },
    };
    _store.addListener(_onStore);
    _store.load();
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

  void _setDomain(String domain) {
    if (domain == _domain) return;
    setState(() {
      _domain = domain;
      _query = '';
      _search.clear();
    });
  }

  void _onSearchChanged(String value) {
    setState(() => _query = value);
  }

  void _clearSearch() {
    _search.clear();
    setState(() => _query = '');
  }

  List<CareVideo> _searchDomain(String domain, String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    final results = <CareVideo>[];
    for (final category in widget.catalogue.categoriesFor(domain)) {
      for (final video in _grouped[domain]?[category.id] ?? const <CareVideo>[]) {
        final haystack = '${video.title} ${video.category} ${careCategoryBlurb(video.categoryId)}'.toLowerCase();
        if (haystack.contains(needle)) results.add(video);
      }
    }
    return results;
  }

  Future<void> _openLesson(CareVideo video) async {
    await _store.markOpened(video.id);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => CareLessonScreen(catalogue: widget.catalogue, video: video)),
    );
  }

  void _openCategory(String categoryId) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CareCategoryScreen(catalogue: widget.catalogue, domain: _domain, categoryId: categoryId),
      ),
    );
  }

  void _openSaved() {
    final items = [
      for (final id in _store.saved.toList()..sort())
        if (widget.catalogue.byId(id) case final CareVideo video) video,
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.gc.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 0.72,
        child: _SavedSheet(
          items: items,
          onOpen: (video) {
            Navigator.pop(sheetContext);
            _openLesson(video);
          },
        ),
      ),
    );
  }

  Future<void> _openRoutine() async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const SkinRoutineScreen()));
  }

  Future<void> _openPrivacyMenu(bool clear) async {
    final confirmed = await askConfirm(
      context,
      title: clear ? t.skinClearPrivate : t.skinExportPrivate,
      body: clear ? t.skinClearPrivateBody : t.skinExportBody,
      confirmLabel: clear ? t.delete : t.skinExportPrivate,
    );
    if (!confirmed) return;
    final state = SkinState.instance;
    await state.load();
    if (clear) {
      await state.wipeAll();
      await _store.clearPrivate();
    } else {
      final data = state.exportData();
      data['careLibrary'] = _store.exportData();
      await shareFile(
        'skin-nutrition.json',
        utf8Bytes(jsonEncode(data)),
        mime: 'application/json',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final domainCategories = widget.catalogue.categoriesFor(_domain);
    final heroSpec = careHeroes[_domain] ?? careHeroes['skin']!;
    final hero = widget.catalogue.byId(heroSpec.videoId);
    final query = _query.trim();
    final matches = query.isEmpty ? const <CareVideo>[] : _searchDomain(_domain, query);
    final continueItems = [
      for (final id in _store.recent)
        if (widget.catalogue.byId(id) case final CareVideo video)
          if (_store.resumeMs(id) > 1000) video,
    ].take(8).toList(growable: false);
    final side = careSidePadding(context);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);

    return RefreshIndicator(
      onRefresh: _store.load,
      color: gc.accent,
      backgroundColor: gc.bgRaised,
      child: CustomScrollView(
        key: CareHomeScreen.scrollKey,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _header(gc)),
          SliverToBoxAdapter(
            child: CareMaxWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _DomainSwitch(
                      domain: _domain,
                      counts: {
                        for (final domain in const ['skin', 'hair'])
                          domain: widget.catalogue.videosInDomain(domain).length,
                      },
                      onChanged: _setDomain,
                    ),
                    const SizedBox(height: 14),
                    CareSearchField(
                      controller: _search,
                      hint: query.isEmpty
                          ? 'Search ${widget.catalogue.videosInDomain(_domain).length} ${careDomainLabel(_domain).toLowerCase()} videos'
                          : 'Search ${careDomainLabel(_domain).toLowerCase()} videos',
                      onChanged: _onSearchChanged,
                      onClear: _clearSearch,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (query.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: CareMaxWidth(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 2),
                  child: Text(
                    matches.isEmpty
                        ? 'No ${careDomainLabel(_domain).toLowerCase()} videos match “$query”'
                        : '${matches.length} ${matches.length == 1 ? 'result' : 'results'} for “$query”',
                    style: AppTheme.heading(20, color: gc.text),
                  ),
                ),
              ),
            ),
            if (matches.isEmpty)
              SliverToBoxAdapter(child: _emptySearch(gc))
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, 12, side, 0),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 9 / 14,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final video = matches[index];
                      return CareVideoTile(
                        video: video,
                        saved: _store.isSaved(video.id),
                        showCategory: true,
                        onTap: () => _openLesson(video),
                      );
                    },
                    childCount: matches.length,
                  ),
                ),
              ),
          ] else ...[
            if (hero != null)
              SliverToBoxAdapter(
                child: CareMaxWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: _Hero(spec: heroSpec, video: hero, onStart: () => _openLesson(hero)),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: CareMaxWidth(
                child: _categoryChips(gc, domainCategories, scale),
              ),
            ),
            if (continueItems.isNotEmpty)
              SliverToBoxAdapter(child: CareMaxWidth(child: _continueWatching(gc, continueItems))),
            for (final category in domainCategories)
              if ((_grouped[_domain]?[category.id] ?? const <CareVideo>[]).isNotEmpty)
                SliverToBoxAdapter(
                  child: CareMaxWidth(
                    child: _categorySection(gc, category, _grouped[_domain]![category.id]!),
                  ),
                ),
          ],
          SliverToBoxAdapter(child: _footer(gc)),
        ],
      ),
    );
  }

  Widget _header(GymColors gc) => CareMaxWidth(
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
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'My Routine',
            onPressed: _openRoutine,
            icon: Icon(Icons.checklist_rounded, color: gc.textSecondary),
          ),
          IconButton(
            tooltip: 'Saved videos',
            onPressed: _openSaved,
            icon: Badge(
              isLabelVisible: _store.saved.isNotEmpty,
              label: Text('${_store.saved.length}'),
              backgroundColor: gc.accent,
              textColor: gc.onEmber,
              child: Icon(
                _store.saved.isEmpty ? Icons.bookmark_border : Icons.bookmark,
                color: gc.textSecondary,
              ),
            ),
          ),
          PopupMenuButton<bool>(
            tooltip: t.moreOptions,
            color: gc.bgRaised,
            onSelected: _openPrivacyMenu,
            itemBuilder: (_) => [
              PopupMenuItem(value: false, child: Text(t.skinExportPrivate)),
              PopupMenuItem(value: true, child: Text(t.skinClearPrivate)),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _categoryChips(GymColors gc, List<CareCategory> categories, double scale) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: SizedBox(
      height: 46 + 14 * scale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = categories[index];
          final count = _grouped[_domain]?[category.id]?.length ?? 0;
          final maxChipWidth = math.max(160.0, MediaQuery.sizeOf(context).width - 40);
          return Semantics(
            key: ValueKey('care-chip-${category.id}'),
            button: true,
            label: 'Open ${category.name}, $count demonstrations',
            child: GestureDetector(
              onTap: () => _openCategory(category.id),
              child: Container(
                constraints: BoxConstraints(maxWidth: maxChipWidth),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: gc.bgRaised,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: gc.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(careCategoryIcon(category.id), size: 16, color: gc.accent),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: gc.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _continueWatching(GymColors gc, List<CareVideo> items) => Padding(
    padding: const EdgeInsets.only(top: 26),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text('Continue watching', style: AppTheme.heading(22, color: gc.text)),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 234,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final video = items[index];
              return SizedBox(
                width: 150,
                child: CareVideoTile(
                  video: video,
                  saved: _store.isSaved(video.id),
                  resumeLabel: 'Resume ${careTimeLabel(_store.resumeMs(video.id))}',
                  onTap: () => _openLesson(video),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );

  Widget _categorySection(GymColors gc, CareCategory category, List<CareVideo> items) {
    final preview = items.take(12).toList(growable: false);
    return Padding(
      key: ValueKey('care-section-${category.domain}-${category.id}'),
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: gc.accentSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(careCategoryIcon(category.id), size: 22, color: gc.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.name,
                        style: AppTheme.heading(21, color: gc.text),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        careCategoryBlurb(category.id),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, height: 1.35, color: gc.textSecondary),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        runSpacing: 0,
                        children: [
                          Text(
                            '${items.length} demonstrations',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: gc.textTertiary,
                            ),
                          ),
                          TextButton(
                            onPressed: () => _openCategory(category.id),
                            style: TextButton.styleFrom(
                              foregroundColor: gc.text,
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('View all'),
                                const SizedBox(width: 2),
                                Icon(Icons.arrow_forward_rounded, size: 14, color: gc.accent),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 234,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: preview.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final video = preview[index];
                return SizedBox(
                  width: 150,
                  child: CareVideoTile(
                    video: video,
                    saved: _store.isSaved(video.id),
                    onTap: () => _openLesson(video),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptySearch(GymColors gc) => CareMaxWidth(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 36, 20, 24),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, size: 42, color: gc.textTertiary),
            const SizedBox(height: 10),
            Text(
              'Try a product, concern or ritual',
              style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600, color: gc.text),
            ),
            const SizedBox(height: 4),
            Text(
              'Search by title or category inside the ${careDomainLabel(_domain).toLowerCase()} library.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: gc.textSecondary),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _clearSearch,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('Clear search'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _footer(GymColors gc) => CareMaxWidth(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 42, 20, 46),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(color: gc.border),
          const SizedBox(height: 14),
          Text(
            '420 demonstrations from the YouCan care library, arranged into '
            '${widget.catalogue.categoriesFor('skin').length} skin and '
            '${widget.catalogue.categoriesFor('hair').length} hair categories. '
            'Wellness content is general education, not medical advice.',
            style: TextStyle(fontSize: 11.5, height: 1.5, color: gc.textTertiary),
          ),
        ],
      ),
    ),
  );
}

class _DomainSwitch extends StatelessWidget {
  const _DomainSwitch({required this.domain, required this.counts, required this.onChanged});

  final String domain;
  final Map<String, int> counts;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: gc.border),
      ),
      child: Row(
        children: [
          for (final item in const ['skin', 'hair'])
            Expanded(
              child: Semantics(
                button: true,
                selected: item == domain,
                label: '${careDomainLabel(item)} library',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(item),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                    decoration: BoxDecoration(
                      color: item == domain ? gc.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            careDomainIcon(item),
                            size: 16,
                            color: item == domain ? gc.onEmber : gc.textSecondary,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            '${careDomainLabel(item)} · ${counts[item] ?? 0}',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: item == domain ? gc.onEmber : gc.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.spec, required this.video, required this.onStart});

  final CareHero spec;
  final CareVideo video;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
        final baseHeight = width < 420
            ? 430.0
            : width < 760
            ? 500.0
            : 540.0;
        final height = baseHeight + (scale - 1) * 170;
        final titleSize = width < 420
            ? 38.0
            : width < 760
            ? 48.0
            : 62.0;
        return ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: SizedBox(
            width: double.infinity,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    video.thumb,
                    fit: BoxFit.cover,
                    cacheWidth: 1080,
                    alignment: const Alignment(0, -0.15),
                    errorBuilder: (_, _, _) => ColoredBox(color: gc.bgRaised2),
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0x14000000), Color(0x99000000), Color(0xF2000000)],
                        stops: [0, 0.55, 1],
                      ),
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: height),
                  child: SizedBox(
                    width: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            spec.eyebrow,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10,
                              letterSpacing: 2.2,
                              fontWeight: FontWeight.w700,
                              color: gc.accent,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            spec.title,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: titleSize,
                              fontWeight: FontWeight.w700,
                              height: 1.02,
                              letterSpacing: -titleSize * 0.03,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 470),
                            child: Text(
                              spec.description,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                height: 1.45,
                                color: Color(0xD9FFFFFF),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: onStart,
                            style: FilledButton.styleFrom(
                              backgroundColor: gc.accent,
                              foregroundColor: gc.onEmber,
                              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.play_arrow_rounded, size: 20),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    spec.cta,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 11),
                          Text(
                            'From the YouCan care library',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10.5,
                              color: Color(0x99FFFFFF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SavedSheet extends StatelessWidget {
  const _SavedSheet({required this.items, required this.onOpen});

  final List<CareVideo> items;
  final ValueChanged<CareVideo> onOpen;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Column(
      children: [
        const SizedBox(height: 10),
        Container(
          width: 42,
          height: 4,
          decoration: BoxDecoration(color: gc.border, borderRadius: BorderRadius.circular(4)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
          child: Row(
            children: [
              Expanded(child: Text('Saved videos', style: AppTheme.heading(22, color: gc.text))),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bookmark_border, size: 42, color: gc.textTertiary),
                        const SizedBox(height: 10),
                        Text(
                          'Nothing saved yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600, color: gc.text),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap the bookmark on a video to keep it here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5, color: gc.textSecondary),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final video = items[index];
                    return GestureDetector(
                      onTap: () => onOpen(video),
                      child: Container(
                        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(14)),
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 64,
                              height: 96,
                              child: Image.asset(
                                video.thumb,
                                fit: BoxFit.cover,
                                cacheWidth: 240,
                                errorBuilder: (_, _, _) => ColoredBox(color: gc.bgRaised2),
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      video.category.toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 9.5,
                                        letterSpacing: 1,
                                        color: gc.accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      video.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        height: 1.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Icon(Icons.play_arrow_rounded, color: gc.textTertiary),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
