// V20 video-first Skin & Nutrition landing.
//
// The landing is deliberately editorial: one configured hero, real category
// photography, compact sub-collections and a direct route into a lesson. It is
// not a catalogue: source IDs, review dispositions, publication states and
// media-server instructions never appear here.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_video_candidate.dart';
import '../../../services/file_share.dart';
import '../../../services/skin_video_media.dart';
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/dialogs.dart';
import 'skin_heading.dart';
import 'skin_routine.dart';
import 'skin_video_editorial.dart';
import 'skin_video_library.dart';

class SkinVideoHomeScreen extends StatefulWidget {
  const SkinVideoHomeScreen({super.key});

  @override
  State<SkinVideoHomeScreen> createState() => _SkinVideoHomeScreenState();
}

class _SkinVideoHomeScreenState extends State<SkinVideoHomeScreen> {
  List<SkinVideoCandidate> _all = const [];
  Map<String, SkinVideoCandidate> _byId = const {};
  Set<String> _saved = {};
  List<String> _recent = const [];
  Map<String, int> _resume = const {};
  bool _localServer = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([SkinVideoCandidate.loadAll(), SharedPreferences.getInstance()]);
      final candidates = results[0] as List<SkinVideoCandidate>;
      final preferences = results[1] as SharedPreferences;
      var serverReady = false;
      if (skinIsLoopbackWeb && !skinHostedConfigured) {
        try {
          final response = await http
              .get(Uri.parse('$skinLocalMediaBase/health'))
              .timeout(const Duration(seconds: 2));
          final body = jsonDecode(response.body);
          serverReady =
              response.statusCode == 200 &&
              body is Map<String, dynamic> &&
              body['records'] == candidates.length;
        } catch (_) {
          serverReady = false;
        }
      }
      if (!mounted) return;
      setState(() {
        _all = candidates;
        _byId = {for (final item in candidates) item.id: item};
        _saved = preferences.getStringList(skinSavedKey)?.toSet() ?? {};
        _recent = preferences.getStringList(skinRecentKey) ?? const [];
        _resume = _readResume(preferences);
        _localServer = serverReady;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'The video collection could not be loaded.';
        _loading = false;
      });
    }
  }

  Map<String, int> _readResume(SharedPreferences preferences) {
    try {
      final decoded = jsonDecode(preferences.getString(skinResumeKey) ?? '{}');
      if (decoded is! Map) return const {};
      return {
        for (final entry in decoded.entries)
          if (entry.value is num) '${entry.key}': (entry.value as num).toInt(),
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> _refreshPersonalState() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _saved = preferences.getStringList(skinSavedKey)?.toSet() ?? {};
      _recent = preferences.getStringList(skinRecentKey) ?? const [];
      _resume = _readResume(preferences);
    });
  }

  // A missing editorial pick is not an invitation to promote the first
  // unreviewed source record (in particular V001).
  SkinVideoCandidate? get _hero => _byId[skinVideoHero.videoId];

  Future<void> _openLesson(SkinVideoCandidate item) async {
    final preferences = await SharedPreferences.getInstance();
    final recent = [item.id, ..._recent.where((id) => id != item.id)].take(12).toList();
    await preferences.setStringList(skinRecentKey, recent);
    if (!mounted) return;
    setState(() => _recent = recent);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SkinVideoLessonScreen(
          candidate: item,
          playbackEnabled: skinPlaybackEnabled(item, localServer: _localServer),
          mediaUrl: skinVideoMediaUrl(item, localServer: _localServer),
          isSaved: _saved.contains(item.id),
          onToggleSaved: () => _toggleSaved(item.id),
          localServer: _localServer,
        ),
      ),
    );
    if (mounted) await _refreshPersonalState();
  }

  Future<void> _toggleSaved(String id) async {
    final updated = {..._saved};
    if (!updated.add(id)) updated.remove(id);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(skinSavedKey, updated.toList()..sort());
    if (mounted) setState(() => _saved = updated);
  }

  Future<void> _openCategory(SkinVideoCategoryEditorial editorial, {String? subCollection}) async {
    final items = _all.where((item) => item.category == editorial.category).toList(growable: false);
    if (items.isEmpty) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SkinVideoCategoryScreen(
          editorial: editorial,
          items: items,
          localServer: _localServer,
          initialSubCollection: subCollection,
        ),
      ),
    );
    if (mounted) await _refreshPersonalState();
  }

  void _openSaved() {
    final items = [
      for (final id in _saved)
        if (_byId[id] case final SkinVideoCandidate item) item,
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
          localServer: _localServer,
          onOpen: (item) {
            Navigator.pop(sheetContext);
            _openLesson(item);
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
    } else {
      await shareFile(
        'skin-nutrition.json',
        utf8Bytes(jsonEncode(state.exportData())),
        mime: 'application/json',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error case final error?) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error),
            const SizedBox(height: 8),
            TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: Text(t.retry)),
          ],
        ),
      );
    }
    final hero = _hero;
    final continueItems = [
      for (final id in _recent)
        if (_byId[id] case final SkinVideoCandidate item)
          if ((_resume[id] ?? 0) > 0) item,
    ].take(6).toList(growable: false);
    final collections = [
      for (final editorial in skinVideoCategories)
        if (_all.any((item) => item.category == editorial.category)) editorial,
    ];

    return RefreshIndicator(
      onRefresh: _load,
      color: gc.accent,
      backgroundColor: gc.bgRaised,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _header(gc)),
          SliverToBoxAdapter(
            child: _MaxWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: hero == null
                    ? const SizedBox.shrink()
                    : _Hero(hero: hero, onStart: () => _openLesson(hero)),
              ),
            ),
          ),
          if (continueItems.isNotEmpty)
            SliverToBoxAdapter(child: _MaxWidth(child: _continueWatching(gc, continueItems))),
          SliverToBoxAdapter(
            child: _MaxWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 34, 20, 2),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final heading = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'THE COLLECTIONS',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 2.1,
                            color: gc.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('Find your ritual', style: AppTheme.heading(30, color: gc.text)),
                      ],
                    );
                    final total = Text(
                      '${_all.length} demonstrations',
                      style: TextStyle(fontSize: 11.5, color: gc.textTertiary),
                    );
                    if (constraints.maxWidth < 520) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [heading, const SizedBox(height: 6), total],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [heading, const Spacer(), total],
                    );
                  },
                ),
              ),
            ),
          ),
          for (var index = 0; index < collections.length; index++)
            SliverToBoxAdapter(child: _MaxWidth(child: _categorySection(gc, collections[index], index))),
          SliverToBoxAdapter(child: _footer(gc)),
        ],
      ),
    );
  }

  Widget _header(GymColors gc) => _MaxWidth(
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
                    fontSize: 10,
                    letterSpacing: 3.2,
                    fontWeight: FontWeight.w800,
                    color: gc.accent,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Skin & Nutrition',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: gc.textSecondary),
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
            tooltip: 'Saved demonstrations',
            onPressed: _openSaved,
            icon: Badge(
              isLabelVisible: _saved.isNotEmpty,
              label: Text('${_saved.length}'),
              backgroundColor: gc.accent,
              textColor: gc.onEmber,
              child: Icon(_saved.isEmpty ? Icons.bookmark_border : Icons.bookmark, color: gc.textSecondary),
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

  Widget _continueWatching(GymColors gc, List<SkinVideoCandidate> items) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 26, 0, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Continue watching', style: AppTheme.heading(22, color: gc.text)),
        const SizedBox(height: 10),
        SizedBox(
          height: 168,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 20),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = items[index];
              final progress = (_resume[item.id] ?? 0) / item.durationMs;
              return _ContinueCard(
                item: item,
                localServer: _localServer,
                progress: progress.clamp(0.0, 1.0),
                onTap: () => _openLesson(item),
              );
            },
          ),
        ),
      ],
    ),
  );

  Widget _categorySection(GymColors gc, SkinVideoCategoryEditorial editorial, int index) {
    final items = _all.where((item) => item.category == editorial.category).toList(growable: false);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final eyebrow = Text(
                editorial.eyebrow,
                style: TextStyle(
                  fontSize: 9.5,
                  letterSpacing: 2,
                  color: gc.accent,
                  fontWeight: FontWeight.w700,
                ),
              );
              final count = Text(
                '${items.length} demonstrations',
                style: TextStyle(fontSize: 11, color: gc.textTertiary),
              );
              final viewAll = TextButton(
                onPressed: () => _openCategory(editorial),
                style: TextButton.styleFrom(
                  foregroundColor: gc.text,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('View all'),
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    eyebrow,
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [count, viewAll],
                    ),
                  ],
                );
              }
              return Row(children: [eyebrow, const Spacer(), count, const SizedBox(width: 2), viewAll]);
            },
          ),
          const SizedBox(height: 2),
          _CategoryBanner(editorial: editorial, count: items.length, onTap: () => _openCategory(editorial)),
          if (editorial.subCollections.isNotEmpty) ...[
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 780 ? 3 : 2;
                final gap = 10.0;
                final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
                final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.8);
                return SizedBox(
                  height: 104 * textScale + 20,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: editorial.subCollections.length,
                    separatorBuilder: (_, _) => SizedBox(width: gap),
                    itemBuilder: (context, subIndex) {
                      final sub = editorial.subCollections[subIndex];
                      final title = _subCollectionTitle(sub);
                      final lead = sub.ids.isEmpty ? null : _byId[sub.ids.first];
                      return _SubCollectionCard(
                        width: width,
                        title: title,
                        count: sub.ids.length,
                        lead: lead,
                        localServer: _localServer,
                        onTap: () => _openCategory(editorial, subCollection: title),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  String _subCollectionTitle(SkinVideoSubCollection sub) => sub.title;

  Widget _footer(GymColors gc) => _MaxWidth(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 42, 20, 46),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(color: gc.border),
          const SizedBox(height: 14),
          Text(
            'Source demonstrations are shared with YOUCAN permission. '
            'Wellness content is general education, not medical advice.',
            style: TextStyle(fontSize: 11.5, height: 1.5, color: gc.textTertiary),
          ),
        ],
      ),
    ),
  );
}

class _MaxWidth extends StatelessWidget {
  const _MaxWidth({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1180),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.hero, required this.onStart});

  final SkinVideoCandidate hero;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = width < 420
            ? 430.0
            : width < 760
            ? 500.0
            : 540.0;
        final titleSize = width < 420
            ? 38.0
            : width < 760
            ? 48.0
            : 62.0;
        return ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: SizedBox(
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  skinVideoHero.asset,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0.15, 0),
                  semanticLabel:
                      'A layered beetroot, carrot and orange drink with fresh produce on a dark table.',
                  errorBuilder: (_, _, _) => ColoredBox(color: gc.bgRaised2),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0x14000000), Color(0x99000000), Color(0xF2000000)],
                      stops: [0, 0.55, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: 24,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        skinVideoHero.eyebrow,
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 2.2,
                          fontWeight: FontWeight.w700,
                          color: gc.accent,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        skinVideoHero.title,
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
                          skinVideoHero.description,
                          style: const TextStyle(fontSize: 13.5, height: 1.5, color: Color(0xD9FFFFFF)),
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
                                skinVideoHero.cta,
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
                        skinVideoHero.attribution,
                        style: const TextStyle(fontSize: 10.5, color: Color(0x99FFFFFF)),
                      ),
                    ],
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

class _CategoryBanner extends StatelessWidget {
  const _CategoryBanner({required this.editorial, required this.count, required this.onTap});

  final SkinVideoCategoryEditorial editorial;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxWidth < 480
            ? 188.0
            : constraints.maxWidth < 900
            ? 236.0
            : 310.0;
        return Semantics(
          button: true,
          label: 'Open ${editorial.label} collection, $count demonstrations',
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), color: gc.bgRaised),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    editorial.asset,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, 0.1),
                    semanticLabel: editorial.altText,
                    errorBuilder: (_, _, _) => ColoredBox(color: gc.bgRaised2),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x0D000000), Color(0x66000000), Color(0xE6000000)],
                        stops: [0, 0.52, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 16,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                editorial.label,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: constraints.maxWidth < 480 ? 25 : 32,
                                  fontWeight: FontWeight.w700,
                                  height: 1.05,
                                  letterSpacing: -0.8,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                editorial.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, height: 1.4, color: Color(0xCCFFFFFF)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                          ),
                          child: const Icon(Icons.arrow_forward_rounded, size: 19, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SubCollectionCard extends StatelessWidget {
  const _SubCollectionCard({
    required this.width,
    required this.title,
    required this.count,
    required this.lead,
    required this.localServer,
    required this.onTap,
  });

  final double width;
  final String title;
  final int count;
  final SkinVideoCandidate? lead;
  final bool localServer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: gc.bgRaised,
            border: Border.all(color: gc.border.withValues(alpha: 0.7)),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (lead != null)
                _Poster(item: lead!, localServer: localServer, fit: BoxFit.cover)
              else
                ColoredBox(color: gc.bgRaised2),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x33000000), Color(0xC9000000)],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.18,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$count demonstrations',
                      style: TextStyle(fontSize: 10, color: gc.accent, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.item,
    required this.localServer,
    required this.progress,
    required this.onTap,
  });

  final SkinVideoCandidate item;
  final bool localServer;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return SizedBox(
      width: 228,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: gc.bgRaised),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _Poster(item: item, localServer: localServer, fit: BoxFit.cover),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0x66000000)],
                        ),
                      ),
                    ),
                    const Center(
                      child: CircleAvatar(
                        radius: 19,
                        backgroundColor: Color(0xCCFFFFFF),
                        child: Icon(Icons.play_arrow_rounded, color: Colors.black, size: 24),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: FractionallySizedBox(
                        widthFactor: progress.clamp(0.02, 1.0),
                        child: Container(height: 3, color: gc.accent),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.22),
            ),
            const SizedBox(height: 2),
            Text(
              '${categoryLabel(item.category)} · ${item.durationLabel}',
              style: TextStyle(fontSize: 10.5, color: gc.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.item, required this.localServer, required this.fit});

  final SkinVideoCandidate item;
  final bool localServer;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [gc.bgRaised2, gc.bgRaised],
        ),
      ),
      child: Center(child: Icon(collectionIcon(item.category), size: 26, color: gc.accentSoft)),
    );
    final url = skinPosterUrl(item, localServer: localServer);
    if (url == null) return fallback;
    return Image.network(url, fit: fit, gaplessPlayback: true, errorBuilder: (_, _, _) => fallback);
  }
}

class _SavedSheet extends StatelessWidget {
  const _SavedSheet({required this.items, required this.localServer, required this.onOpen});

  final List<SkinVideoCandidate> items;
  final bool localServer;
  final ValueChanged<SkinVideoCandidate> onOpen;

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
              Text('Saved demonstrations', style: AppTheme.heading(22, color: gc.text)),
              const Spacer(),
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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bookmark_border, size: 42, color: gc.textTertiary),
                      const SizedBox(height: 10),
                      Text(
                        'Nothing saved yet',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: gc.text),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap the bookmark on a demonstration to keep it here.',
                        style: TextStyle(fontSize: 12.5, color: gc.textSecondary),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return GestureDetector(
                      onTap: () => onOpen(item),
                      child: Container(
                        decoration: BoxDecoration(
                          color: gc.bgRaised,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 128,
                              height: 82,
                              child: _Poster(item: item, localServer: localServer, fit: BoxFit.cover),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      categoryLabel(item.category),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        letterSpacing: 1,
                                        color: gc.accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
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

/// Category collection: banner, featured demonstration, optional
/// sub-collection filter and a photographic grid. This is the only surface
/// between the landing page and a lesson.
class SkinVideoCategoryScreen extends StatefulWidget {
  const SkinVideoCategoryScreen({
    super.key,
    required this.editorial,
    required this.items,
    required this.localServer,
    this.initialSubCollection,
  });

  final SkinVideoCategoryEditorial editorial;
  final List<SkinVideoCandidate> items;
  final bool localServer;
  final String? initialSubCollection;

  @override
  State<SkinVideoCategoryScreen> createState() => _SkinVideoCategoryScreenState();
}

class _SkinVideoCategoryScreenState extends State<SkinVideoCategoryScreen> {
  final _search = TextEditingController();
  Set<String> _saved = {};
  Map<String, int> _resume = const {};
  String? _subCollection;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _subCollection = widget.initialSubCollection;
    _loadPersonalState();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadPersonalState() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _saved = preferences.getStringList(skinSavedKey)?.toSet() ?? {};
      try {
        final decoded = jsonDecode(preferences.getString(skinResumeKey) ?? '{}');
        _resume = decoded is Map
            ? {
                for (final entry in decoded.entries)
                  if (entry.value is num) '${entry.key}': (entry.value as num).toInt(),
              }
            : const {};
      } catch (_) {
        _resume = const {};
      }
      _ready = true;
    });
  }

  SkinVideoCandidate? get _featured {
    for (final item in widget.items) {
      if (item.id == widget.editorial.featuredId) return item;
    }
    return null;
  }

  List<SkinVideoCandidate> get _visible {
    final query = _search.text.trim().toLowerCase();
    return widget.items
        .where((item) {
          if (_subCollection != null) {
            final sub = widget.editorial.subCollections.where((entry) => entry.title == _subCollection);
            if (sub.isNotEmpty && !sub.first.ids.contains(item.id)) return false;
          }
          if (query.isEmpty) return true;
          return [
            item.title,
            item.description,
            item.materialsObserved,
            item.category,
          ].join(' ').toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  Future<void> _openLesson(SkinVideoCandidate item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SkinVideoLessonScreen(
          candidate: item,
          playbackEnabled: skinPlaybackEnabled(item, localServer: widget.localServer),
          mediaUrl: skinVideoMediaUrl(item, localServer: widget.localServer),
          isSaved: _saved.contains(item.id),
          onToggleSaved: () => _toggleSaved(item.id),
          localServer: widget.localServer,
        ),
      ),
    );
    if (mounted) await _loadPersonalState();
  }

  Future<void> _toggleSaved(String id) async {
    final updated = {..._saved};
    if (!updated.add(id)) updated.remove(id);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(skinSavedKey, updated.toList()..sort());
    if (mounted) setState(() => _saved = updated);
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final visible = _visible;
    return Scaffold(
      backgroundColor: gc.bg,
      body: SafeArea(
        bottom: false,
        child: !_ready
            ? const Center(child: CircularProgressIndicator())
            : CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _banner(gc)),
                  if (_search.text.trim().isEmpty && _subCollection == null)
                    SliverToBoxAdapter(child: _featuredCard(gc)),
                  SliverToBoxAdapter(child: _toolbar(gc)),
                  SliverToBoxAdapter(child: _subCollectionChips(gc)),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                    sliver: SliverToBoxAdapter(
                      child: visible.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 48),
                              child: Center(
                                child: Text(
                                  'No demonstrations match this search.',
                                  style: TextStyle(color: gc.textSecondary),
                                ),
                              ),
                            )
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final columns = constraints.maxWidth >= 1080
                                    ? 4
                                    : constraints.maxWidth >= 760
                                    ? 3
                                    : 2;
                                const gap = 12.0;
                                final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
                                return Wrap(
                                  spacing: gap,
                                  runSpacing: 22,
                                  children: [
                                    for (final item in visible)
                                      SizedBox(
                                        width: width,
                                        child: _CategoryTile(
                                          item: item,
                                          localServer: widget.localServer,
                                          saved: _saved.contains(item.id),
                                          progress: _resume[item.id] == null || item.durationMs <= 0
                                              ? null
                                              : (_resume[item.id]! / item.durationMs).clamp(0.0, 1.0),
                                          onTap: () => _openLesson(item),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _banner(GymColors gc) {
    final editorial = widget.editorial;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxWidth < 480 ? 310.0 : 360.0;
        return SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                editorial.asset,
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.2),
                semanticLabel: editorial.altText,
                errorBuilder: (_, _, _) => ColoredBox(color: gc.bgRaised2),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x66000000), Color(0xCC000000)],
                    stops: [0, 1],
                  ),
                ),
              ),
              Positioned(
                left: 8,
                top: 4,
                child: SafeArea(child: SkinBackButton(onPressed: () => Navigator.maybePop(context))),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      editorial.eyebrow,
                      style: TextStyle(
                        fontSize: 9.5,
                        letterSpacing: 2,
                        color: gc.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      editorial.label,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: constraints.maxWidth < 480 ? 34 : 46,
                        fontWeight: FontWeight.w700,
                        height: 1.02,
                        letterSpacing: -1.2,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: Text(
                        editorial.description,
                        style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xD9FFFFFF)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _featuredCard(GymColors gc) {
    final item = _featured;
    if (item == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
      child: GestureDetector(
        onTap: () => _openLesson(item),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: gc.bgRaised),
          child: Row(
            children: [
              SizedBox(
                width: 150,
                height: 118,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _Poster(item: item, localServer: widget.localServer, fit: BoxFit.cover),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0x66000000)],
                        ),
                      ),
                    ),
                    const Center(
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: Color(0xCCFFFFFF),
                        child: Icon(Icons.play_arrow_rounded, color: Colors.black, size: 26),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FEATURED DEMONSTRATION',
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 1.5,
                          color: gc.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.2),
                      ),
                      const SizedBox(height: 4),
                      Text(item.durationLabel, style: TextStyle(fontSize: 11, color: gc.textTertiary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolbar(GymColors gc) {
    final title = Text('In this collection', style: AppTheme.heading(22, color: gc.text));
    final search = TextField(
      controller: _search,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Search',
        prefixIcon: const Icon(Icons.search, size: 18),
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                tooltip: t.clearSearch,
                onPressed: () {
                  _search.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close, size: 18),
              ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(100)),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 520) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, const SizedBox(height: 10), search],
            );
          }
          return Row(
            children: [
              Expanded(child: title),
              SizedBox(width: 220, child: search),
            ],
          );
        },
      ),
    );
  }

  Widget _subCollectionChips(GymColors gc) {
    if (widget.editorial.subCollections.isEmpty) return const SizedBox(height: 8);
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('All'),
              selected: _subCollection == null,
              onSelected: (_) => setState(() => _subCollection = null),
            ),
          ),
          for (final sub in widget.editorial.subCollections)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(sub.title),
                selected: _subCollection == sub.title,
                onSelected: (_) => setState(() => _subCollection = sub.title),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.item,
    required this.localServer,
    required this.saved,
    required this.progress,
    required this.onTap,
  });

  final SkinVideoCandidate item;
  final bool localServer;
  final bool saved;
  final double? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(13), color: gc.bgRaised),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Poster(item: item, localServer: localServer, fit: BoxFit.cover),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0x59000000)],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xB3000000),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.durationLabel,
                        style: const TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                  ),
                  if (saved)
                    const Positioned(
                      left: 6,
                      top: 6,
                      child: Icon(Icons.bookmark, size: 16, color: Colors.white),
                    ),
                  if (progress != null)
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: FractionallySizedBox(
                        widthFactor: progress!.clamp(0.02, 1.0),
                        child: Container(height: 3, color: gc.accent),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.2),
          ),
          const SizedBox(height: 2),
          Text(item.durationLabel, style: TextStyle(fontSize: 10.5, color: gc.textTertiary)),
        ],
      ),
    );
  }
}
