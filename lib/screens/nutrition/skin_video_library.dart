import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_video_candidate.dart';

const _localMediaBase = 'http://127.0.0.1:8651';

/// Authorized hosted origin for published member lessons. Configured at build
/// time; individual clips are only playable when their record carries a
/// cleared [SkinVideoCandidate.publicVideoUrl].
const _hostedMediaBase = String.fromEnvironment('YOUCAN_SKIN_VIDEO_BASE');
bool get _hostedConfigured => _hostedMediaBase.isNotEmpty;
const _savedKey = 'skin_video_candidates_saved_v1';
const _resumeKey = 'skin_video_candidates_resume_v1';

bool get _isLoopbackWeb => kIsWeb && const {'127.0.0.1', 'localhost'}.contains(Uri.base.host);

class SkinVideoLibraryScreen extends StatefulWidget {
  const SkinVideoLibraryScreen({super.key});

  @override
  State<SkinVideoLibraryScreen> createState() => _SkinVideoLibraryScreenState();
}

class _SkinVideoLibraryScreenState extends State<SkinVideoLibraryScreen> {
  final _search = TextEditingController();
  List<SkinVideoCandidate> _all = const [];
  Set<String> _saved = {};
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
      if (_isLoopbackWeb && !_hostedConfigured) {
        try {
          final response = await http
              .get(Uri.parse('$_localMediaBase/health'))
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
        _saved = preferences.getStringList(_savedKey)?.toSet() ?? {};
        _localServer = serverReady;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'The video lesson records could not be loaded.';
        _loading = false;
      });
    }
  }

  List<String> get _categories {
    final categories = _all.map((item) => item.category).toSet().toList()..sort();
    return ['All videos', ...categories];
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
            item.editorialAction,
          ].join(' ').toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  Future<void> _open(SkinVideoCandidate item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SkinVideoCandidateDetailScreen(
          candidate: item,
          playbackEnabled: (_isLoopbackWeb && _localServer) || item.hasPublishedVideo,
          mediaUrl: item.publicVideoUrl ?? '$_localMediaBase/clip/${item.id}',
          isSaved: _saved.contains(item.id),
          onToggleSaved: () => _toggleSaved(item.id),
          reviewMode: _isLoopbackWeb,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _toggleSaved(String id) async {
    final updated = {..._saved};
    if (!updated.add(id)) updated.remove(id);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_savedKey, updated.toList()..sort());
    if (mounted) setState(() => _saved = updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final visible = _visible;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(t.skinVideoLessons),
        actions: [
          if (_isLoopbackWeb)
            IconButton(
              tooltip: _localServer ? 'Local source playback is ready' : 'Local source server is offline',
              onPressed: _load,
              icon: Icon(_localServer ? Icons.lan_rounded : Icons.lan_outlined),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!))
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isLoopbackWeb ? '${_all.length} original source videos' : 'Guided wellness lessons',
                          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          !_isLoopbackWeb
                              ? 'Video demonstrations appear as they are published. Written guidance is available now.'
                              : _localServer
                              ? 'Private localhost review is ready. These source clips are not member-published.'
                              : 'All source records are indexed. Rights and safety review is incomplete, so no public playback is offered.',
                          style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        if (!_localServer && _isLoopbackWeb) ...[
                          const SizedBox(height: 8),
                          Text(
                            t.skinVideoLocalReviewHint,
                            style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextField(
                          controller: _search,
                          onChanged: (_) => setState(() {}),
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: t.skinVideoSearchHint,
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
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 42,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final category in _categories)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(category),
                                    selected: _category == category && !_savedOnly,
                                    onSelected: (_) => setState(() {
                                      _category = category;
                                      _savedOnly = false;
                                    }),
                                  ),
                                ),
                              if (_isLoopbackWeb)
                                ChoiceChip(
                                  label: Text('Saved (${_saved.length})'),
                                  selected: _savedOnly,
                                  onSelected: (_) => setState(() => _savedOnly = !_savedOnly),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${visible.length} lessons · ${visible.fold<int>(0, (sum, item) => sum + item.chapterCandidates.length)} candidate chapter cues · 0 cleared for member streaming',
                          style: theme.textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
                if (visible.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Text(_savedOnly ? 'No saved source lessons yet.' : 'No matching lessons.'),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                    sliver: SliverList.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, index) => _CandidateTile(
                        candidate: visible[index],
                        localPlayback: _localServer && _isLoopbackWeb,
                        playable: (_localServer && _isLoopbackWeb) || visible[index].hasPublishedVideo,
                        saved: _saved.contains(visible[index].id),
                        onTap: () => _open(visible[index]),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({
    required this.candidate,
    required this.localPlayback,
    required this.playable,
    required this.saved,
    required this.onTap,
  });

  final SkinVideoCandidate candidate;
  final bool localPlayback;
  final bool playable;
  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(candidate.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            '${candidate.id} · ${candidate.category}\n${candidate.durationLabel} · ${candidate.chapterCandidates.length} candidate cues · rights unverified',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        isThreeLine: true,
        leading: SizedBox(
          width: 60,
          height: 66,
          child: localPlayback
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    '$_localMediaBase/poster/${candidate.id}',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _candidateIcon(colors, true),
                  ),
                )
              : _candidateIcon(colors, false),
        ),
        trailing: Icon(saved ? Icons.bookmark : Icons.chevron_right, color: colors.primary),
      ),
    );
  }

  Widget _candidateIcon(ColorScheme colors, bool localPlayback) => CircleAvatar(
    backgroundColor: colors.primaryContainer,
    foregroundColor: colors.onPrimaryContainer,
    child: Icon(
      localPlayback ? Icons.play_circle_outline_rounded : playable ? Icons.play_arrow_rounded : Icons.video_library_outlined,
    ),
  );
}

class SkinVideoCandidateDetailScreen extends StatefulWidget {
  const SkinVideoCandidateDetailScreen({
    super.key,
    required this.candidate,
    required this.playbackEnabled,
    required this.mediaUrl,
    required this.isSaved,
    this.onToggleSaved,
    this.reviewMode = false,
  });

  final SkinVideoCandidate candidate;
  final bool playbackEnabled;
  final String mediaUrl;
  final bool isSaved;
  final VoidCallback? onToggleSaved;

  /// Review mode exposes internal editorial/safety provenance. Member mode
  /// keeps the same content without publication-internal messaging.
  final bool reviewMode;

  @override
  State<SkinVideoCandidateDetailScreen> createState() => _SkinVideoCandidateDetailScreenState();
}

class _SkinVideoCandidateDetailScreenState extends State<SkinVideoCandidateDetailScreen> {
  final _playerKey = GlobalKey<_LocalSourcePlayerState>();
  late bool _saved = widget.isSaved;

  @override
  Widget build(BuildContext context) {
    final item = widget.candidate;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.reviewMode ? item.id : item.title),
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(item.category.toUpperCase(), style: theme.textTheme.labelMedium?.copyWith(letterSpacing: 1.4)),
          const SizedBox(height: 8),
          Text(item.title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
            widget.reviewMode
                ? '${item.durationLabel} · ${item.chapterCandidates.length} candidate chapter cues'
                : item.durationLabel,
          ),
          const SizedBox(height: 18),
          if (widget.reviewMode) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: colors.errorContainer, borderRadius: BorderRadius.circular(16)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_rounded, color: colors.onErrorContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.disposition.toLowerCase().contains('hold')
                          ? 'Safety hold · do not follow this source demonstration. Local playback is for editorial review only.'
                          : 'Editorial review required · this source is not approved member guidance.',
                      style: theme.textTheme.bodyMedium?.copyWith(color: colors.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (widget.playbackEnabled)
            _LocalSourcePlayer(key: _playerKey, candidate: item, mediaUrl: widget.mediaUrl)
          else
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lock_outline_rounded),
                  const SizedBox(height: 10),
                  Text(
                    widget.reviewMode ? t.skinVideoPlaybackDisabled : t.skinVideoComingSoon,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (widget.reviewMode) ...[
                    const SizedBox(height: 5),
                    Text(t.skinVideoRightsNotApproved),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 20),
          _DetailSection(title: t.skinVideoSourceShows, body: item.description),
          if (item.materialsObserved.isNotEmpty)
            _DetailSection(title: t.skinVideoMaterials, body: item.materialsObserved),
          if (item.quantityNote.isNotEmpty)
            _DetailSection(title: t.skinVideoQuantity, body: item.quantityNote),
          if (widget.reviewMode && item.creatorClaimToReview.isNotEmpty)
            _DetailSection(title: t.skinVideoCreatorClaim, body: item.creatorClaimToReview),
          if (widget.reviewMode && item.editorialAction.isNotEmpty)
            _DetailSection(title: t.skinVideoEditorialReview, body: item.editorialAction),
          const SizedBox(height: 6),
          Text(
            t.skinVideoChapterAnchors,
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            t.skinVideoSampledRanges,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          for (final cue in item.chapterCandidates)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_rounded),
              title: Text('${(cue.startMs / 1000).toStringAsFixed(1)} s · ${cue.cue}'),
              subtitle: widget.reviewMode ? Text(cue.status) : null,
              onTap: widget.playbackEnabled ? () => _playerKey.currentState?.seekTo(cue.startMs) : null,
            ),
          const SizedBox(height: 10),
          Text(
            'Publication status: ${item.publicationEligible ? 'eligible' : 'held'} · Rights: ${item.rightsStatus} · ${item.disposition}',
            style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(body),
        ],
      ),
    );
  }
}

class _LocalSourcePlayer extends StatefulWidget {
  const _LocalSourcePlayer({super.key, required this.candidate, required this.mediaUrl});
  final SkinVideoCandidate candidate;
  final String mediaUrl;

  @override
  State<_LocalSourcePlayer> createState() => _LocalSourcePlayerState();
}

class _LocalSourcePlayerState extends State<_LocalSourcePlayer> {
  VideoPlayerController? _controller;
  String? _error;
  bool _saving = false;
  int _lastSavedMs = 0;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.mediaUrl),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = controller;
    try {
      await controller.initialize();
      final preferences = await SharedPreferences.getInstance();
      final resume = jsonDecode(preferences.getString(_resumeKey) ?? '{}');
      final milliseconds = resume is Map ? (resume[widget.candidate.id] as num?)?.toInt() : null;
      if (milliseconds != null &&
          milliseconds > 0 &&
          milliseconds < controller.value.duration.inMilliseconds) {
        await controller.seekTo(Duration(milliseconds: milliseconds));
      }
      controller.addListener(_onTick);
      if (mounted) setState(() => _saving = false);
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _controller = null;
        _saving = false;
        _error = widget.mediaUrl.startsWith(_localMediaBase)
            ? 'Local video playback failed. Check that the localhost media server is running.'
            : 'This lesson video could not be loaded. Check your connection and try again.';
      });
    }
  }

  void _onTick() {
    final controller = _controller;
    if (controller == null || !mounted) return;
    final value = controller.value;
    if (value.hasError) {
      setState(() => _error = 'The source could not be decoded by this browser.');
      return;
    }
    final ms = value.position.inMilliseconds;
    if ((ms - _lastSavedMs).abs() >= 5000) {
      _lastSavedMs = ms;
      _saveResume(ms);
    }
  }

  Future<void> _saveResume(int milliseconds) async {
    final preferences = await SharedPreferences.getInstance();
    Map<String, dynamic> current;
    try {
      current = jsonDecode(preferences.getString(_resumeKey) ?? '{}') as Map<String, dynamic>;
    } catch (_) {
      current = {};
    }
    current[widget.candidate.id] = milliseconds;
    await preferences.setString(_resumeKey, jsonEncode(current));
  }

  Future<void> seekTo(int milliseconds) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final end = controller.value.duration.inMilliseconds;
    await controller.seekTo(Duration(milliseconds: milliseconds.clamp(0, end)));
  }

  Future<void> _fullscreen() async {
    final controller = _controller;
    if (controller == null) return;
    await Navigator.of(context).push<void>(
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
          TextButton.icon(
            onPressed: _initialize,
            icon: const Icon(Icons.refresh),
            label: Text(t.retry),
          ),
        ],
      );
    }
    if (_saving || controller == null || !controller.value.isInitialized) {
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
              final height = (width / ratio).clamp(240.0, 560.0);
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
                        onPressed: _fullscreen,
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
