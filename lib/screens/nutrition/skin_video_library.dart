import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_video_candidate.dart';
import '../../../services/skin_video_media.dart';
import '../../../theme/app_colors.dart';

/// Display order of the source collections. Only collections that actually
/// have clips are shown; no category counts are invented.
const _collectionOrder = [
  'Glow Drinks',
  'Food recipes',
  'Homemade face masks',
  'Skincare products',
  'Daily routines',
  'DIY topical',
  'Body care',
  'Hair care',
];

IconData collectionIcon(String category) => switch (category) {
  'Glow Drinks' => Icons.local_drink_outlined,
  'Food recipes' => Icons.restaurant_outlined,
  'Homemade face masks' => Icons.face_retouching_natural_outlined,
  'Skincare products' => Icons.spa_outlined,
  'Daily routines' => Icons.wb_sunny_outlined,
  'DIY topical' => Icons.science_outlined,
  'Body care' => Icons.self_improvement_outlined,
  'Hair care' => Icons.content_cut_outlined,
  _ => Icons.play_circle_outline,
};

String collectionBlurb(String category) => switch (category) {
  'Glow Drinks' => 'Blended drinks and tonics demonstrated in the source clips.',
  'Food recipes' => 'Home cooking demonstrations, from preparation to plating.',
  'Homemade face masks' => 'Mixing and applying masks made from kitchen ingredients.',
  'Skincare products' => 'What each product is for and how it is applied.',
  'Daily routines' => 'Morning and evening care sequences.',
  'DIY topical' => 'Simple preparations applied to the skin.',
  'Body care' => 'Care beyond the face: hands, feet and body.',
  'Hair care' => 'Hair and scalp demonstrations.',
  _ => 'Demonstrations from the source library.',
};

String categoryLabel(String category) => category == 'Food recipes' ? 'Food Recipes' : category;

class SkinVideoLibraryScreen extends StatefulWidget {
  const SkinVideoLibraryScreen({super.key});

  @override
  State<SkinVideoLibraryScreen> createState() => _SkinVideoLibraryScreenState();
}

class _SkinVideoLibraryScreenState extends State<SkinVideoLibraryScreen> {
  final _search = TextEditingController();
  List<SkinVideoCandidate> _all = const [];
  Set<String> _saved = {};
  Map<String, int> _resume = {};
  List<String> _recent = const [];
  String _category = 'All videos';
  bool _savedOnly = false;
  bool _loading = true;
  bool _localServer = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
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
      Map<String, int> resume = {};
      try {
        final decoded = jsonDecode(preferences.getString(skinResumeKey) ?? '{}');
        if (decoded is Map) {
          resume = {
            for (final entry in decoded.entries)
              if (entry.value is num) '${entry.key}': (entry.value as num).toInt(),
          };
        }
      } catch (_) {
        resume = {};
      }
      setState(() {
        _all = candidates;
        _saved = preferences.getStringList(skinSavedKey)?.toSet() ?? {};
        _recent = preferences.getStringList(skinRecentKey) ?? const [];
        _resume = resume;
        _localServer = serverReady;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'The video lesson records could not be loaded.';
        _loading = false;
      });
    }
  }

  List<String> get _collections {
    final present = _all.map((item) => item.category).toSet();
    final ordered = [
      for (final name in _collectionOrder)
        if (present.contains(name)) name,
      for (final name in present.toList()..sort())
        if (!_collectionOrder.contains(name)) name,
    ];
    return ordered;
  }

  List<SkinVideoCandidate> get _visible {
    final query = _search.text.trim().toLowerCase();
    return _all
        .where((item) {
          if (_category != 'All videos' && item.category != _category) return false;
          if (_savedOnly && !_saved.contains(item.id)) return false;
          if (query.isEmpty) return true;
          return [
            item.id,
            item.title,
            item.category,
            item.description,
            item.materialsObserved,
          ].join(' ').toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  bool get _playbackAvailable => skinIsLoopbackWeb && _localServer;

  String _mediaUrl(SkinVideoCandidate item) =>
      item.publicVideoUrl ??
      (skinIsLoopbackWeb ? '$skinLocalMediaBase/clip/${item.id}' : '$skinHostedMediaBase/clip/${item.id}');

  Future<void> _open(SkinVideoCandidate item) async {
    final recent = [item.id, ..._recent.where((id) => id != item.id)].take(12).toList();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(skinRecentKey, recent);
    if (mounted) setState(() => _recent = recent);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SkinVideoLessonScreen(
          candidate: item,
          playbackEnabled: _playbackAvailable || item.hasPublishedVideo,
          mediaUrl: _mediaUrl(item),
          isSaved: _saved.contains(item.id),
          onToggleSaved: () => _toggleSaved(item.id),
          localServer: _localServer,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _toggleSaved(String id) async {
    final updated = {..._saved};
    if (!updated.add(id)) updated.remove(id);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(skinSavedKey, updated.toList()..sort());
    if (mounted) setState(() => _saved = updated);
  }

  void _openReview() => Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (_) => SkinSourceReviewScreen(candidates: _all)));

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final visible = _visible;
    return Scaffold(
      backgroundColor: gc.bg,
      body: SafeArea(
        bottom: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(child: Text(_error!))
            : CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _header(gc)),
                  if (visible.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Text(_savedOnly ? 'No saved lessons yet.' : 'No matching lessons.'),
                      ),
                    )
                  else ...[
                    if (_category == 'All videos' && _search.text.trim().isEmpty && !_savedOnly)
                      SliverToBoxAdapter(child: _featured(gc, visible.first)),
                    if (_recent.isNotEmpty &&
                        _category == 'All videos' &&
                        _search.text.trim().isEmpty &&
                        !_savedOnly)
                      SliverToBoxAdapter(child: _continueWatching(gc)),
                    if (_category == 'All videos' && _search.text.trim().isEmpty && !_savedOnly)
                      for (final collection in _collections)
                        SliverToBoxAdapter(child: _collectionRow(gc, collection))
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                        sliver: SliverList.builder(
                          itemCount: visible.length,
                          itemBuilder: (context, index) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _LessonListTile(
                              candidate: visible[index],
                              posterAvailable: _playbackAvailable,
                              saved: _saved.contains(visible[index].id),
                              progress: _progress(visible[index]),
                              onTap: () => _open(visible[index]),
                            ),
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 32)),
                  ],
                ],
              ),
      ),
    );
  }

  double? _progress(SkinVideoCandidate item) {
    final ms = _resume[item.id];
    if (ms == null || item.durationMs <= 0 || ms <= 0) return null;
    return (ms / item.durationMs).clamp(0.0, 1.0);
  }

  Widget _header(GymColors gc) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 12, 2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Skin & Nutrition',
                style: TextStyle(fontSize: 13, letterSpacing: 2, color: gc.accent),
              ),
            ),
            IconButton(
              tooltip: _savedOnly ? 'Show all lessons' : 'Saved lessons',
              isSelected: _savedOnly,
              onPressed: () => setState(() => _savedOnly = !_savedOnly),
              icon: Icon(_savedOnly ? Icons.bookmark : Icons.bookmark_border, color: gc.text),
            ),
            if (skinIsLoopbackWeb)
              IconButton(
                tooltip: 'Source review (development)',
                onPressed: _openReview,
                icon: Icon(Icons.developer_mode, color: gc.textSecondary),
              ),
            if (skinIsLoopbackWeb)
              IconButton(
                tooltip: _localServer ? 'Local source playback is ready' : 'Local source server is offline',
                onPressed: _load,
                icon: Icon(
                  _localServer ? Icons.lan_rounded : Icons.lan_outlined,
                  color: _localServer ? gc.sage : gc.textSecondary,
                ),
              ),
          ],
        ),
        Text(
          'Video lessons',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 38,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
            color: gc.text,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _playbackAvailable
              ? '${_all.length} demonstrations from the local source library.'
              : skinIsLoopbackWeb
              ? 'The local source library is offline. Start the media server to watch.'
              : 'Guided wellness demonstrations.',
          style: TextStyle(fontSize: 14.5, height: 1.4, color: gc.textSecondary),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search demonstrations, ingredients, topics',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close),
                    ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 8),
            children: [
              for (final category in ['All videos', ..._collections])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      category == 'All videos'
                          ? 'All (${_all.length})'
                          : '${categoryLabel(category)} (${_all.where((item) => item.category == category).length})',
                    ),
                    selected: _category == category && !_savedOnly,
                    onSelected: (_) => setState(() {
                      _category = category;
                      _savedOnly = false;
                    }),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    ),
  );

  Widget _featured(GymColors gc, SkinVideoCandidate item) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
    child: _FeatureCard(candidate: item, posterAvailable: _playbackAvailable, onTap: () => _open(item)),
  );

  Widget _continueWatching(GymColors gc) {
    final items = [for (final id in _recent) ..._all.where((item) => item.id == id)].take(6).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 10),
          child: Text('Continue watching', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        ),
        SizedBox(
          height: 96,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final item = items[index];
              return _ContinueCard(
                candidate: item,
                posterAvailable: _playbackAvailable,
                progress: _progress(item) ?? 0,
                onTap: () => _open(item),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _collectionRow(GymColors gc, String collection) {
    final items = _all.where((item) => item.category == collection).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 2),
          child: Row(
            children: [
              Icon(collectionIcon(collection), size: 19, color: gc.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  categoryLabel(collection),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ),
              Text('${items.length}', style: TextStyle(fontSize: 13, color: gc.textTertiary)),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Open collection',
                onPressed: () => setState(() => _category = collection),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 20, bottom: 4),
          child: Text(collectionBlurb(collection), style: TextStyle(fontSize: 13, color: gc.textSecondary)),
        ),
        SizedBox(
          height: 196,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) => _PosterCard(
              candidate: items[index],
              posterAvailable: _playbackAvailable,
              saved: _saved.contains(items[index].id),
              onTap: () => _open(items[index]),
            ),
          ),
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.candidate, required this.posterAvailable, required this.onTap});

  final SkinVideoCandidate candidate;
  final bool posterAvailable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 260,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: gc.bgRaised),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Poster(candidate: candidate, posterAvailable: posterAvailable, fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xDD000000)],
                  stops: [0.35, 1],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: gc.accent, borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          categoryLabel(candidate.category).toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1,
                            fontWeight: FontWeight.w700,
                            color: gc.onEmber,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        candidate.durationLabel,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    candidate.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    candidate.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.35),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: onTap,
                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                        label: const Text('Watch'),
                        style: FilledButton.styleFrom(
                          backgroundColor: gc.accent,
                          foregroundColor: gc.onEmber,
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
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.candidate,
    required this.posterAvailable,
    required this.progress,
    required this.onTap,
  });

  final SkinVideoCandidate candidate;
  final bool posterAvailable;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 210,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: gc.bgRaised),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Poster(candidate: candidate, posterAvailable: posterAvailable, fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xCC000000)],
                  stops: [0.3, 1],
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    candidate.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 3),
                  Text(candidate.durationLabel, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ],
              ),
            ),
            Align(
              alignment: Alignment.center,
              child: Container(
                decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                padding: const EdgeInsets.all(8),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(value: progress, minHeight: 3, backgroundColor: Colors.white24),
            ),
          ],
        ),
      ),
    );
  }
}

class _PosterCard extends StatelessWidget {
  const _PosterCard({
    required this.candidate,
    required this.posterAvailable,
    required this.saved,
    required this.onTap,
  });

  final SkinVideoCandidate candidate;
  final bool posterAvailable;
  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 148,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: gc.bgRaised),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _Poster(candidate: candidate, posterAvailable: posterAvailable, fit: BoxFit.cover),
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          candidate.durationLabel,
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
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: Container(
                            decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                            padding: const EdgeInsets.all(5),
                            child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              candidate.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}

class _LessonListTile extends StatelessWidget {
  const _LessonListTile({
    required this.candidate,
    required this.posterAvailable,
    required this.saved,
    required this.progress,
    required this.onTap,
  });

  final SkinVideoCandidate candidate;
  final bool posterAvailable;
  final bool saved;
  final double? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: gc.bgRaised),
        clipBehavior: Clip.antiAlias,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 132,
              height: 92,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Poster(candidate: candidate, posterAvailable: posterAvailable, fit: BoxFit.cover),
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        candidate.durationLabel,
                        style: const TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                  ),
                  if (progress != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 3,
                        backgroundColor: Colors.white24,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      categoryLabel(candidate.category),
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1,
                        color: gc.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      candidate.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.2),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      candidate.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, height: 1.3, color: gc.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8, top: 8),
              child: Icon(
                saved ? Icons.bookmark : Icons.chevron_right,
                size: 18,
                color: saved ? gc.accent : gc.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.candidate, required this.posterAvailable, required this.fit});

  final SkinVideoCandidate candidate;
  final bool posterAvailable;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final fallback = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [gc.bgRaised2, gc.bgRaised],
        ),
      ),
      child: Center(child: Icon(collectionIcon(candidate.category), size: 30, color: gc.accentSoft)),
    );
    final posterUrl = skinPosterUrl(candidate, localServer: posterAvailable);
    if (posterUrl == null) return fallback;
    return Image.network(posterUrl, fit: fit, gaplessPlayback: true, errorBuilder: (_, _, _) => fallback);
  }
}

class SkinVideoLessonScreen extends StatefulWidget {
  const SkinVideoLessonScreen({
    super.key,
    required this.candidate,
    required this.playbackEnabled,
    required this.mediaUrl,
    required this.isSaved,
    this.onToggleSaved,
    this.localServer = false,
  });

  final SkinVideoCandidate candidate;
  final bool playbackEnabled;
  final String mediaUrl;
  final bool isSaved;
  final VoidCallback? onToggleSaved;
  final bool localServer;

  @override
  State<SkinVideoLessonScreen> createState() => _SkinVideoLessonScreenState();
}

class _SkinVideoLessonScreenState extends State<SkinVideoLessonScreen> {
  final _playerKey = GlobalKey<_LessonPlayerState>();
  final _position = ValueNotifier<Duration>(Duration.zero);
  late bool _saved = widget.isSaved;
  int _chapter = -1;
  final bool _pauseAtChapter = false;
  final _done = <int>{};

  SkinVideoCandidate get _item => widget.candidate;
  List<SkinVideoChapterCandidate> get _chapters => _item.chapterCandidates;

  @override
  void initState() {
    super.initState();
    _position.addListener(_onPosition);
  }

  @override
  void dispose() {
    _position.removeListener(_onPosition);
    _position.dispose();
    super.dispose();
  }

  int _chapterAt(int ms) {
    final cues = _chapters;
    for (var index = 0; index < cues.length; index++) {
      if (ms >= cues[index].startMs && ms < cues[index].endMs) return index;
    }
    if (cues.isNotEmpty && ms >= cues.last.endMs) return cues.length - 1;
    return -1;
  }

  void _onPosition() {
    final index = _chapterAt(_position.value.inMilliseconds);
    if (index == _chapter) return;
    setState(() => _chapter = index);
    if (_pauseAtChapter && index >= 0 && _playerKey.currentState?.isPlaying == true) {
      _playerKey.currentState?.pause();
    }
  }

  void _seek(int ms) => _playerKey.currentState?.seekTo(ms);

  void _step(int direction) {
    if (_chapters.isEmpty) return;
    final target = (_chapter < 0 ? 0 : _chapter + direction).clamp(0, _chapters.length - 1);
    _seek(_chapters[target].startMs);
  }

  void _replayStep() {
    if (_chapters.isEmpty) return;
    final index = _chapter < 0 ? 0 : _chapter;
    _seek(_chapters[index].startMs);
    _playerKey.currentState?.play();
  }

  bool get _held => _item.disposition.toLowerCase().contains('hold');

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Scaffold(
      backgroundColor: gc.bg,
      appBar: AppBar(
        title: Text(_item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (widget.onToggleSaved != null)
            IconButton(
              tooltip: _saved ? 'Remove from saved' : 'Save lesson',
              isSelected: _saved,
              onPressed: () {
                widget.onToggleSaved?.call();
                setState(() => _saved = !_saved);
              },
              icon: Icon(_saved ? Icons.bookmark : Icons.bookmark_border),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 40),
            children: [
              if (widget.playbackEnabled)
                _LessonPlayer(
                  key: _playerKey,
                  candidate: _item,
                  mediaUrl: widget.mediaUrl,
                  localServer: widget.localServer,
                  position: _position,
                  onFullscreen: _openFullscreen,
                )
              else
                _lockedPlayer(gc),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _chip(gc, categoryLabel(_item.category), icon: collectionIcon(_item.category)),
                  _chip(gc, _item.durationLabel, icon: Icons.schedule),
                  if (_chapters.isNotEmpty)
                    _chip(gc, '${_chapters.length} moments', icon: Icons.format_list_numbered_rounded),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _item.title,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.15),
              ),
              const SizedBox(height: 6),
              Text(
                _item.description,
                style: TextStyle(fontSize: 14.5, height: 1.45, color: gc.textSecondary),
              ),
              if (_held) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: gc.warn.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: gc.warn.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 18, color: gc.warn),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'This demonstration shows a technique that needs care. Read the guidance below before trying it.',
                          style: TextStyle(fontSize: 12.5, height: 1.35, color: gc.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ..._integrated(gc),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(GymColors gc, String label, {IconData? icon, bool muted = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: muted ? Colors.transparent : gc.bgRaised,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: gc.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: muted ? gc.textTertiary : gc.accent),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: muted ? gc.textTertiary : gc.textSecondary),
          ),
        ),
      ],
    ),
  );

  Widget _lockedPlayer(GymColors gc) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: gc.bgRaised,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: gc.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.lock_outline_rounded, color: gc.textSecondary),
        const SizedBox(height: 8),
        Text(
          skinIsLoopbackWeb
              ? 'Local playback is unavailable until the media server is running.'
              : 'This video is not published yet.',
          style: TextStyle(color: gc.textSecondary),
        ),
      ],
    ),
  );

  List<Widget> _integrated(GymColors gc) => [
    _currentChapterCard(gc),
    const SizedBox(height: 10),
    Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _step(-1),
            icon: const Icon(Icons.skip_previous_rounded),
            label: const Text('Previous'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            onPressed: _replayStep,
            icon: const Icon(Icons.replay_rounded),
            label: const Text('Replay step'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _step(1),
            icon: const Icon(Icons.skip_next_rounded),
            label: const Text('Next'),
          ),
        ),
      ],
    ),
    const SizedBox(height: 14),
    _ExpandableSection(
      icon: Icons.format_list_numbered_rounded,
      title: 'Step by step',
      subtitle: _chapters.isEmpty ? 'No step cues for this demonstration' : 'Tap a moment to jump to it',
      initiallyExpanded: true,
      children: [
        for (var index = 0; index < _chapters.length; index++) _stepRow(gc, index),
        if (_chapters.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Watch the demonstration from the beginning and follow the actions on screen.',
              style: TextStyle(fontSize: 13, height: 1.45, color: gc.textSecondary),
            ),
          ),
      ],
    ),
    if (_item.materialsObserved.isNotEmpty || _item.quantityNote.isNotEmpty)
      _ExpandableSection(
        icon: Icons.shopping_basket_outlined,
        title: 'What you will need',
        subtitle: 'Ingredients and amounts seen in the source',
        children: [
          if (_item.materialsObserved.isNotEmpty) _materials(gc),
          if (_item.quantityNote.isNotEmpty) _quantities(gc),
        ],
      ),
    _ExpandableSection(
      icon: Icons.health_and_safety_outlined,
      title: _held ? 'Good to know · read before trying' : 'Good to know',
      subtitle: 'Safety, context and source notes',
      initiallyExpanded: _held,
      children: [
        if (_item.observedSummary.isNotEmpty && _item.observedSummary != _item.description) _observed(gc),
        _safety(gc),
      ],
    ),
    _ExpandableSection(
      icon: Icons.subtitles_outlined,
      badge: _chapters.isEmpty ? null : '${_chapters.length}',
      title: 'Descriptive transcript',
      subtitle: 'A cue-by-cue description of sampled source moments',
      children: [_transcript(gc)],
    ),
    const SizedBox(height: 18),
    Text(
      'More in ${categoryLabel(_item.category)}',
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: gc.text),
    ),
    const SizedBox(height: 8),
    _RelatedLessons(candidate: _item, localServer: widget.localServer),
  ];

  Widget _stepRow(GymColors gc, int index) {
    final cue = _chapters[index];
    final active = index == _chapter;
    final done = _done.contains(index);
    return InkWell(
      onTap: () => _seek(cue.startMs),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.fromLTRB(6, 6, 4, 6),
        decoration: BoxDecoration(
          color: active ? gc.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: done ? 'Mark as not done' : 'Mark as done',
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => done ? _done.remove(index) : _done.add(index)),
              icon: Icon(
                done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                size: 20,
                color: done ? gc.accent : gc.textTertiary,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cue.cue,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.3,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: gc.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_time(cue.startMs)} – ${_time(cue.endMs)}',
                    style: TextStyle(fontSize: 11, color: gc.textTertiary),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Jump to this step',
              visualDensity: VisualDensity.compact,
              onPressed: () => _seek(cue.startMs),
              icon: Icon(Icons.play_arrow_rounded, size: 20, color: active ? gc.accent : gc.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _subheading(GymColors gc, String label, {IconData? icon}) => Row(
    children: [
      if (icon != null) ...[Icon(icon, size: 16, color: gc.accent), const SizedBox(width: 7)],
      Expanded(
        child: Text(
          label,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: gc.text),
        ),
      ),
    ],
  );

  static final _materialTag = RegExp(r'^(.*?)\s*\[([^\]]+)\]$');

  String _provenance(String tag) => switch (tag.toLowerCase()) {
    'visual' => 'seen on screen',
    'overlay' => 'on-screen text',
    'spoken' || 'audio' => 'mentioned',
    'inferred' => 'inferred',
    _ => tag,
  };

  String _displayName(String name) => name.isEmpty ? name : '${name[0].toUpperCase()}${name.substring(1)}';

  /// Ingredients are shown as readable chips. Source markers such as
  /// `[visual]` become plain words instead of internal bracket tags.
  Widget _materials(GymColors gc) {
    final entries = _item.materialsObserved
        .split(',')
        .map((entry) => entry.trim())
        .where((entry) => entry.isNotEmpty)
        .map((entry) {
          final match = _materialTag.firstMatch(entry);
          final name = (match?.group(1) ?? entry).trim();
          final tag = match?.group(2);
          return (name: name, provenance: tag == null ? null : _provenance(tag));
        })
        .toList(growable: false);

    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _subheading(gc, 'Ingredients & materials', icon: Icons.eco_outlined),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in entries)
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  decoration: BoxDecoration(
                    color: gc.bgRaised2,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: gc.border.withValues(alpha: 0.7)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 6, color: gc.accent),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          _displayName(entry.name),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: gc.text),
                        ),
                      ),
                      if (entry.provenance case final provenance?) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            provenance,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 10.5, color: gc.textTertiary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Quantities are never invented. When the source does not measure them, the
  /// card says so plainly instead of turning the absence into a recipe.
  Widget _quantities(GymColors gc) {
    final note = _item.quantityNote;
    final unknown = note.toLowerCase().contains('unknown');
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: gc.bgRaised2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gc.border.withValues(alpha: 0.7)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(unknown ? Icons.straighten_rounded : Icons.scale_outlined, size: 18, color: gc.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    unknown ? 'No measured amounts' : 'Quantities',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: gc.text),
                  ),
                  const SizedBox(height: 3),
                  Text(note, style: TextStyle(fontSize: 12.5, height: 1.4, color: gc.textSecondary)),
                  if (unknown) ...[
                    const SizedBox(height: 4),
                    Text(
                      'The source shows the technique; exact proportions are not given.',
                      style: TextStyle(fontSize: 12, height: 1.4, color: gc.textTertiary),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _observed(GymColors gc) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _subheading(gc, 'What the clip shows', icon: Icons.visibility_outlined),
        const SizedBox(height: 6),
        Text(_item.observedSummary, style: TextStyle(fontSize: 13.5, height: 1.5, color: gc.textSecondary)),
      ],
    ),
  );

  Widget _safety(GymColors gc) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
    decoration: BoxDecoration(
      color: gc.warn.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: gc.warn.withValues(alpha: 0.3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.health_and_safety_outlined, size: 18, color: gc.warn),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Before you try this',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: gc.text),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final line in const [
          'Patch-test any topical preparation before using it.',
          'Keep hot liquids and steam away from the face.',
          'Stop if the skin reacts; seek professional help for persistent concerns.',
          'These demonstrations are for learning, not medical advice.',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Icon(Icons.circle, size: 5, color: gc.warn),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(line, style: TextStyle(fontSize: 13, height: 1.45, color: gc.textSecondary)),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _currentChapterCard(GymColors gc) {
    final cue = _chapter >= 0 && _chapter < _chapters.length ? _chapters[_chapter] : null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [gc.accentSoft, gc.bgRaised]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gc.accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: gc.accent, shape: BoxShape.circle),
            child: Icon(Icons.graphic_eq_rounded, color: gc.onEmber, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NOW SHOWING',
                  style: TextStyle(
                    fontSize: 9.5,
                    letterSpacing: 1.5,
                    color: gc.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  cue?.cue ?? 'Press play to follow the demonstration.',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, height: 1.28),
                ),
                if (cue != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${_time(cue.startMs)} – ${_time(cue.endMs)} · step ${_chapter + 1} of ${_chapters.length} · sampled cue',
                    style: TextStyle(fontSize: 11.5, color: gc.textSecondary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _transcript(GymColors gc) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 10),
        child: Text(
          'Sampled cues, not a verbatim caption track. Tap a moment to jump to it.',
          style: TextStyle(fontSize: 12, height: 1.4, color: gc.textTertiary),
        ),
      ),
      if (_chapters.isEmpty)
        Text(
          'No cues were sampled for this demonstration.',
          style: TextStyle(fontSize: 13.5, color: gc.textSecondary),
        )
      else
        for (var index = 0; index < _chapters.length; index++) _transcriptRow(gc, index),
    ],
  );

  Widget _transcriptRow(GymColors gc, int index) {
    final cue = _chapters[index];
    final active = index == _chapter;
    return InkWell(
      onTap: () => _seek(cue.startMs),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 46,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  _time(cue.startMs),
                  style: TextStyle(fontSize: 11.5, color: active ? gc.accent : gc.textTertiary),
                ),
              ),
            ),
            Column(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: active ? gc.accent : gc.border),
                ),
                if (index < _chapters.length - 1)
                  Container(width: 1, height: 26, color: gc.border.withValues(alpha: 0.6)),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  cue.cue,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: active ? gc.text : gc.textSecondary,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _time(int ms) {
    final seconds = ms ~/ 1000;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  void _openFullscreen() {
    final player = _playerKey.currentState;
    if (player == null) return;
    player.openFullscreen(context);
  }
}

class _ExpandableSection extends StatelessWidget {
  const _ExpandableSection({
    required this.title,
    required this.subtitle,
    required this.children,
    this.icon,
    this.badge,
    this.initiallyExpanded = false,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final IconData? icon;
  final String? badge;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gc.border.withValues(alpha: 0.7)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent, splashColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(15, 0, 15, 12),
          iconColor: gc.accent,
          collapsedIconColor: gc.textTertiary,
          leading: icon == null ? null : Icon(icon, size: 20, color: gc.accent),
          title: Row(
            children: [
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              ),
              if (badge != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: gc.bgRaised2,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: gc.border.withValues(alpha: 0.7)),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: gc.textSecondary),
                  ),
                ),
              ],
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(subtitle, style: TextStyle(fontSize: 11.5, color: gc.textTertiary)),
          ),
          children: children,
        ),
      ),
    );
  }
}

class _RelatedLessons extends StatefulWidget {
  const _RelatedLessons({required this.candidate, required this.localServer});
  final SkinVideoCandidate candidate;
  final bool localServer;

  @override
  State<_RelatedLessons> createState() => _RelatedLessonsState();
}

class _RelatedLessonsState extends State<_RelatedLessons> {
  List<SkinVideoCandidate> _related = const [];

  @override
  void initState() {
    super.initState();
    SkinVideoCandidate.loadAll().then((all) {
      if (!mounted) return;
      setState(() {
        _related = all
            .where((item) => item.category == widget.candidate.category && item.id != widget.candidate.id)
            .take(4)
            .toList();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    if (_related.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final item in _related)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: gc.bgRaised,
              child: Icon(collectionIcon(item.category), size: 18, color: gc.accent),
            ),
            title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(item.durationLabel),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => SkinVideoLessonScreen(
                  candidate: item,
                  playbackEnabled: skinPlaybackEnabled(item, localServer: widget.localServer),
                  mediaUrl: skinVideoMediaUrl(item, localServer: widget.localServer),
                  isSaved: false,
                  localServer: widget.localServer,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _LessonPlayer extends StatefulWidget {
  const _LessonPlayer({
    super.key,
    required this.candidate,
    required this.mediaUrl,
    required this.localServer,
    required this.position,
    required this.onFullscreen,
  });

  final SkinVideoCandidate candidate;
  final String mediaUrl;
  final bool localServer;
  final ValueNotifier<Duration> position;
  final VoidCallback onFullscreen;

  @override
  State<_LessonPlayer> createState() => _LessonPlayerState();
}

class _LessonPlayerState extends State<_LessonPlayer> {
  VideoPlayerController? _controller;
  String? _error;
  bool _loading = true;

  bool get isPlaying => _controller?.value.isPlaying ?? false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.mediaUrl),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = controller;
    try {
      await controller.initialize();
      final preferences = await SharedPreferences.getInstance();
      final resume = jsonDecode(preferences.getString(skinResumeKey) ?? '{}');
      final milliseconds = resume is Map ? (resume[widget.candidate.id] as num?)?.toInt() : null;
      if (milliseconds != null &&
          milliseconds > 0 &&
          milliseconds < controller.value.duration.inMilliseconds) {
        await controller.seekTo(Duration(milliseconds: milliseconds));
      }
      controller.addListener(_onTick);
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _controller = null;
        _loading = false;
        _error = widget.localServer
            ? 'Local video playback failed. Check that the localhost media server is running.'
            : 'This lesson video could not be loaded. Check your connection and try again.';
      });
    }
  }

  int _lastSaved = 0;

  void _onTick() {
    final controller = _controller;
    if (controller == null || !mounted) return;
    final value = controller.value;
    if (value.hasError) {
      setState(() => _error = 'The source could not be decoded by this browser.');
      return;
    }
    widget.position.value = value.position;
    final ms = value.position.inMilliseconds;
    if ((ms - _lastSaved).abs() >= 5000) {
      _lastSaved = ms;
      _saveResume(ms);
    }
  }

  Future<void> _saveResume(int milliseconds) async {
    final preferences = await SharedPreferences.getInstance();
    Map<String, dynamic> current;
    try {
      current = jsonDecode(preferences.getString(skinResumeKey) ?? '{}') as Map<String, dynamic>;
    } catch (_) {
      current = {};
    }
    current[widget.candidate.id] = milliseconds;
    await preferences.setString(skinResumeKey, jsonEncode(current));
  }

  Future<void> seekTo(int milliseconds) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final end = controller.value.duration.inMilliseconds;
    await controller.seekTo(Duration(milliseconds: milliseconds.clamp(0, end)));
  }

  void pause() => _controller?.pause();

  void play() => _controller?.play();

  Future<void> _replay() async {
    final controller = _controller;
    if (controller == null) return;
    await controller.seekTo(Duration.zero);
    await controller.play();
  }

  void openFullscreen(BuildContext context) {
    final controller = _controller;
    if (controller == null) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, title: Text(widget.candidate.title)),
          body: Center(
            child: AspectRatio(aspectRatio: controller.value.aspectRatio, child: VideoPlayer(controller)),
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => controller.value.isPlaying ? controller.pause() : controller.play(),
            child: Icon(controller.value.isPlaying ? Icons.pause : Icons.play_arrow),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onTick);
      if (controller.value.isInitialized) {
        _saveResume(controller.value.position.inMilliseconds);
      }
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_error case final error?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(error),
          TextButton.icon(onPressed: _initialize, icon: const Icon(Icons.refresh), label: Text(t.retry)),
        ],
      );
    }
    if (_loading || controller == null || !controller.value.isInitialized) {
      return const AspectRatio(
        aspectRatio: 16 / 9,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Container(
      decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final ratio = controller.value.aspectRatio;
              final width = constraints.maxWidth;
              final height = (width / ratio).clamp(220.0, 520.0);
              return SizedBox(
                width: width,
                height: height,
                child: Center(
                  child: AspectRatio(aspectRatio: ratio, child: VideoPlayer(controller)),
                ),
              );
            },
          ),
          ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final duration = value.duration.inMilliseconds;
              final position = value.position.inMilliseconds.clamp(0, duration).toDouble();
              return Column(
                children: [
                  Slider(
                    value: position,
                    max: duration <= 0 ? 1 : duration.toDouble(),
                    onChanged: duration <= 0 ? null : (ms) => seekTo(ms.round()),
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: value.isPlaying ? 'Pause' : 'Play',
                        color: Colors.white,
                        onPressed: value.isPlaying ? controller.pause : controller.play,
                        icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                      ),
                      IconButton(
                        tooltip: 'Replay',
                        color: Colors.white,
                        onPressed: _replay,
                        icon: const Icon(Icons.replay),
                      ),
                      Text(
                        '${_time(value.position)} / ${_time(value.duration)}',
                        style: const TextStyle(color: Colors.white),
                      ),
                      const Spacer(),
                      PopupMenuButton<double>(
                        tooltip: 'Playback speed',
                        onSelected: controller.setPlaybackSpeed,
                        itemBuilder: (_) => [
                          for (final rate in [0.75, 1.0, 1.25, 1.5, 2.0])
                            PopupMenuItem(value: rate, child: Text('$rate×')),
                        ],
                        child: const Padding(
                          padding: EdgeInsets.all(12),
                          child: Icon(Icons.speed, color: Colors.white),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Fullscreen',
                        color: Colors.white,
                        onPressed: widget.onFullscreen,
                        icon: const Icon(Icons.fullscreen),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  String _time(Duration value) {
    final seconds = value.inSeconds;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}

/// Development inspector for source provenance and publication state.
///
/// This keeps editorial identifiers, rights and safety dispositions out of the
/// member experience while preserving the full review record for developers.
class SkinSourceReviewScreen extends StatefulWidget {
  const SkinSourceReviewScreen({super.key, required this.candidates});

  final List<SkinVideoCandidate> candidates;

  @override
  State<SkinSourceReviewScreen> createState() => _SkinSourceReviewScreenState();
}

class _SkinSourceReviewScreenState extends State<SkinSourceReviewScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final query = _search.text.trim().toLowerCase();
    final visible = widget.candidates
        .where(
          (item) =>
              query.isEmpty ||
              '${item.id} ${item.title} ${item.category} ${item.disposition}'.toLowerCase().contains(query),
        )
        .toList();
    final cleared = widget.candidates.where((item) => item.hasPublishedVideo).length;
    final chapters = widget.candidates.fold<int>(0, (sum, item) => sum + item.chapterCandidates.length);
    return Scaffold(
      backgroundColor: gc.bg,
      appBar: AppBar(title: const Text('Source review')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${widget.candidates.length} source records · $chapters candidate chapter cues · $cleared cleared for member streaming',
                  style: TextStyle(fontSize: 12.5, color: gc.textSecondary),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Filter by ID, title, category or disposition',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: visible.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final item = visible[index];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text('${item.id} · ${item.title}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '${item.category} · ${item.durationLabel} · ${item.disposition} · rights ${item.rightsStatus}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Icon(
                    item.hasPublishedVideo ? Icons.check_circle_outline : Icons.visibility_outlined,
                    size: 18,
                    color: item.hasPublishedVideo ? gc.sage : gc.textTertiary,
                  ),
                  onTap: () => Navigator.of(
                    context,
                  ).push<void>(MaterialPageRoute(builder: (_) => _ReviewDetailScreen(candidate: item))),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewDetailScreen extends StatelessWidget {
  const _ReviewDetailScreen({required this.candidate});

  final SkinVideoCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final item = candidate;
    return Scaffold(
      backgroundColor: gc.bg,
      appBar: AppBar(title: Text(item.id)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(item.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            '${item.category} · ${item.durationLabel} · ${item.chapterCandidates.length} candidate cues',
            style: TextStyle(fontSize: 13, color: gc.textSecondary),
          ),
          const SizedBox(height: 16),
          _reviewField(context, 'Observed summary', item.observedSummary),
          _reviewField(context, 'Reviewed detail', item.reviewedDetail),
          _reviewField(context, 'Materials observed', item.materialsObserved),
          _reviewField(context, 'Quantity note', item.quantityNote),
          _reviewField(context, 'Creator claim to review', item.creatorClaimToReview),
          _reviewField(context, 'Editorial action', item.editorialAction),
          _reviewField(context, 'Disposition', item.disposition),
          _reviewField(context, 'Rights status', item.rightsStatus),
          _reviewField(
            context,
            'Publication',
            'text approved: ${item.textApproved} · media approved: ${item.mediaApproved} · '
                'eligible: ${item.publicationEligible} · hosted URL: ${item.publicVideoUrl ?? 'none'}',
          ),
          const SizedBox(height: 10),
          Text(
            'Candidate chapter anchors',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: gc.text),
          ),
          const SizedBox(height: 6),
          for (final cue in item.chapterCandidates)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 58,
                    child: Text(
                      '${(cue.startMs / 1000).toStringAsFixed(1)}s',
                      style: TextStyle(fontSize: 12, color: gc.accent),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cue.cue, style: const TextStyle(fontSize: 13.5)),
                        Text(cue.status, style: TextStyle(fontSize: 11.5, color: gc.textTertiary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _reviewField(BuildContext context, String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(fontSize: 10, letterSpacing: 1.2, color: context.gc.textTertiary),
          ),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontSize: 14, height: 1.45)),
        ],
      ),
    );
  }
}
