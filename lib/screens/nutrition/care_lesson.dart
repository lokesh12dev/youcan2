// Care lesson: plays one demonstration from the 420-video library with a
// bundled poster, resume position, playback speed, fullscreen, saving and a
// route back into the source pin.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../../l10n/l10n.dart';
import '../../../models/care_video.dart';
import '../../../services/care_video_store.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import 'care_category.dart';
import 'care_style.dart';
import 'care_widgets.dart';

class CareLessonScreen extends StatefulWidget {
  const CareLessonScreen({super.key, required this.catalogue, required this.video});

  final CareCatalogue catalogue;
  final CareVideo video;

  @override
  State<CareLessonScreen> createState() => _CareLessonScreenState();
}

class _CareLessonScreenState extends State<CareLessonScreen> {
  final _store = CareStore.instance;
  VideoPlayerController? _controller;
  late final CareVideo _video;
  bool _loading = true;
  bool _fullscreen = false;
  String? _error;
  int _lastSaved = 0;

  CareCatalogue get _catalogue => widget.catalogue;

  @override
  void initState() {
    super.initState();
    _video = widget.video;
    _store.addListener(_onStore);
    if (!_store.isLoaded) _store.load();
    _initialize();
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_onTick);
      _savePosition(controller, notify: true);
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  Future<void> _initialize() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(_video.mp4),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || _controller != controller) return;
      final savedMs = _store.resumeMs(_video.id);
      final durationMs = controller.value.duration.inMilliseconds;
      if (savedMs > 3000 && durationMs > 0 && savedMs < durationMs - 2000) {
        await controller.seekTo(Duration(milliseconds: savedMs));
        _lastSaved = savedMs;
      }
      controller.addListener(_onTick);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted || _controller != controller) return;
      controller.removeListener(_onTick);
      setState(() {
        _controller = null;
        _loading = false;
        _error = 'This video could not be loaded. Check your connection and try again.';
      });
      // A controller whose initialize() failed can wait forever inside
      // dispose(); release it without blocking the error state.
      unawaited(controller.dispose());
    }
  }

  void _onTick() {
    final controller = _controller;
    if (controller == null || !mounted) return;
    final value = controller.value;
    if (value.hasError) {
      if (_error == null) {
        setState(() => _error = 'This video could not be decoded by this browser.');
      }
      return;
    }
    final ms = value.position.inMilliseconds;
    if (value.isPlaying && (ms - _lastSaved).abs() >= 5000) {
      _lastSaved = ms;
      _store.saveResume(_video.id, ms);
    }
  }

  void _savePosition(VideoPlayerController controller, {bool notify = false}) {
    if (!controller.value.isInitialized) return;
    final value = controller.value;
    final ms = value.position.inMilliseconds;
    final durationMs = value.duration.inMilliseconds;
    final finished = value.isCompleted || (durationMs > 0 && ms >= durationMs - 1500);
    if (finished) {
      _store.saveResume(_video.id, 0, notify: notify);
    } else if (ms > 1000) {
      _store.saveResume(_video.id, ms, notify: notify);
    }
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      final value = controller.value;
      if (value.duration > Duration.zero && value.position >= value.duration) {
        controller.seekTo(Duration.zero);
      }
      controller.play();
    }
  }

  Future<void> _replay() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    await controller.seekTo(Duration.zero);
    await controller.play();
  }

  void _seekTo(int milliseconds) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final end = controller.value.duration.inMilliseconds;
    controller.seekTo(Duration(milliseconds: milliseconds.clamp(0, end)));
  }

  void _toggleSaved() {
    unawaited(_store.toggleSaved(_video.id));
  }

  Future<void> _openSource() async {
    final uri = Uri.tryParse(_video.pinUrl);
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the original pin.')),
      );
    }
  }

  void _openCategory() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CareCategoryScreen(
          catalogue: _catalogue,
          domain: _video.domain,
          categoryId: _video.categoryId,
        ),
      ),
    );
  }

  Future<void> _openOther(CareVideo video) async {
    await _store.markOpened(video.id);
    if (!mounted) return;
    unawaited(
      Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute(builder: (_) => CareLessonScreen(catalogue: _catalogue, video: video)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return PopScope<Object?>(
      canPop: !_fullscreen,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _fullscreen) setState(() => _fullscreen = false);
      },
      child: _fullscreen ? _buildFullscreen(gc) : _buildPage(gc),
    );
  }

  Widget _buildPage(GymColors gc) {
    final saved = _store.isSaved(_video.id);
    final categoryItems = _catalogue.videosIn(_video.domain, _video.categoryId);
    final related = categoryItems.where((item) => item.id != _video.id).take(10).toList(growable: false);
    return Scaffold(
      backgroundColor: gc.pageBg,
      appBar: AppBar(
        backgroundColor: gc.pageBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          _video.category,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: gc.textSecondary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: saved ? 'Remove from saved' : 'Save video',
            isSelected: saved,
            onPressed: _toggleSaved,
            icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: saved ? gc.accent : gc.text),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 40),
            children: [
              _buildPlayer(gc),
              const SizedBox(height: 18),
              _categoryPill(gc),
              const SizedBox(height: 10),
              Text(_video.title, style: AppTheme.heading(27, color: gc.text)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${careDomainLabel(_video.domain)} care library',
                    style: TextStyle(fontSize: 11.5, color: gc.textTertiary),
                  ),
                  Text('·', style: TextStyle(fontSize: 11.5, color: gc.textTertiary)),
                  Text(
                    '${categoryItems.length} in ${_video.category}',
                    style: TextStyle(fontSize: 11.5, color: gc.textTertiary),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: _toggleSaved,
                    style: FilledButton.styleFrom(
                      backgroundColor: gc.accent,
                      foregroundColor: gc.onEmber,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                    ),
                    icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, size: 18),
                    label: Text(saved ? 'Saved' : 'Save video'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _openSource,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: gc.text,
                      side: BorderSide(color: gc.border),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 17),
                    label: const Text('Original pin'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Playback streams the source demonstration. If a clip pauses, check your connection and tap play again. '
                'Wellness content is general education, not medical advice.',
                style: TextStyle(fontSize: 11.5, height: 1.5, color: gc.textTertiary),
              ),
              if (related.isNotEmpty) ...[
                const SizedBox(height: 26),
                Text('More in ${_video.category}', style: AppTheme.heading(21, color: gc.text)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 234,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: related.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final other = related[index];
                      return SizedBox(
                        width: 150,
                        child: CareVideoTile(
                          video: other,
                          saved: _store.isSaved(other.id),
                          onTap: () => _openOther(other),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryPill(GymColors gc) => Align(
    alignment: Alignment.centerLeft,
    child: InkWell(
      onTap: _openCategory,
      borderRadius: BorderRadius.circular(100),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: gc.accentSoft,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(careCategoryIcon(_video.categoryId), size: 15, color: gc.accent),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                _video.category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: gc.accent,
                ),
              ),
            ),
            const SizedBox(width: 5),
            Icon(Icons.arrow_forward_rounded, size: 14, color: gc.accent),
          ],
        ),
      ),
    ),
  );

  Widget _buildPlayer(GymColors gc) {
    final controller = _controller;
    final initialized = controller != null && controller.value.isInitialized && !_loading;
    if (_error case final error?) {
      return Container(
        decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        _video.thumb,
                        fit: BoxFit.cover,
                        cacheWidth: 720,
                        errorBuilder: (_, _, _) => ColoredBox(color: gc.bgRaised2),
                      ),
                      const ColoredBox(color: Color(0x99000000)),
                      const Center(child: Icon(Icons.wifi_off_rounded, size: 34, color: Colors.white70)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Inter', fontSize: 13, height: 1.4, color: Colors.white),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _initialize,
              style: TextButton.styleFrom(foregroundColor: gc.accent),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(t.retry),
            ),
          ],
        ),
      );
    }
    if (!initialized) {
      return Container(
        decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.all(14),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 440),
            child: AspectRatio(
              aspectRatio: 9 / 16,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      _video.thumb,
                      fit: BoxFit.cover,
                      cacheWidth: 720,
                      errorBuilder: (_, _, _) => ColoredBox(color: gc.bgRaised2),
                    ),
                    const ColoredBox(color: Color(0x40000000)),
                    const Center(
                      child: SizedBox(
                        width: 30,
                        height: 30,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final ratio = controller.value.aspectRatio > 0 ? controller.value.aspectRatio : 9 / 16;
    return Container(
      decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;
              var width = maxWidth;
              var height = width / ratio;
              if (height > 560) {
                height = 560;
                width = height * ratio;
              }
              if (width > maxWidth) {
                width = maxWidth;
                height = width / ratio;
              }
              return SizedBox(
                width: maxWidth,
                height: height,
                child: Center(
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        VideoPlayer(controller),
                        ValueListenableBuilder<VideoPlayerValue>(
                          valueListenable: controller,
                          builder: (context, value, _) {
                            if (value.isPlaying) return const SizedBox.shrink();
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _togglePlay,
                              child: const Center(
                                child: CircleAvatar(
                                  radius: 30,
                                  backgroundColor: Color(0x99000000),
                                  child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          _controls(controller, gc),
        ],
      ),
    );
  }

  Widget _controls(VideoPlayerController controller, GymColors gc) => ValueListenableBuilder<VideoPlayerValue>(
    valueListenable: controller,
    builder: (context, value, _) {
      final durationMs = value.duration.inMilliseconds;
      final positionMs = durationMs <= 0 ? 0.0 : value.position.inMilliseconds.clamp(0, durationMs).toDouble();
      final time = '${careTimeLabel(value.position.inMilliseconds)} / ${careTimeLabel(durationMs)}';
      return Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              trackHeight: 3,
            ),
            child: Slider(
              value: durationMs <= 0 ? 0 : positionMs,
              max: durationMs <= 0 ? 1 : durationMs.toDouble(),
              activeColor: gc.accent,
              inactiveColor: Colors.white24,
              onChanged: durationMs <= 0 ? null : (ms) => _seekTo(ms.round()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Row(
              children: [
                IconButton(
                  tooltip: value.isPlaying ? 'Pause' : 'Play',
                  color: Colors.white,
                  onPressed: _togglePlay,
                  icon: Icon(value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                ),
                IconButton(
                  tooltip: 'Replay',
                  color: Colors.white,
                  onPressed: _replay,
                  icon: const Icon(Icons.replay_rounded),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          time,
                          maxLines: 1,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                PopupMenuButton<double>(
                  tooltip: 'Playback speed',
                  color: gc.bgRaised,
                  onSelected: controller.setPlaybackSpeed,
                  itemBuilder: (_) => [
                    for (final rate in const [0.75, 1.0, 1.25, 1.5, 2.0])
                      PopupMenuItem<double>(value: rate, child: Text('${rate}x')),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(Icons.speed_rounded, color: Colors.white),
                  ),
                ),
                IconButton(
                  tooltip: _fullscreen ? 'Exit fullscreen' : 'Fullscreen',
                  color: Colors.white,
                  onPressed: () => setState(() => _fullscreen = !_fullscreen),
                  icon: Icon(_fullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _buildFullscreen(GymColors gc) {
    final controller = _controller;
    final initialized = controller != null && controller.value.isInitialized && !_loading;
    final saved = _store.isSaved(_video.id);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  color: Colors.white,
                  onPressed: () => setState(() => _fullscreen = false),
                  icon: const Icon(Icons.close_rounded),
                ),
                Expanded(
                  child: Text(
                    _video.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: saved ? 'Remove from saved' : 'Save video',
                  color: Colors.white,
                  onPressed: _toggleSaved,
                  icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
                ),
                const SizedBox(width: 4),
              ],
            ),
            Expanded(
              child: initialized
                  ? Center(
                      child: AspectRatio(
                        aspectRatio: controller.value.aspectRatio > 0 ? controller.value.aspectRatio : 9 / 16,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            VideoPlayer(controller),
                            ValueListenableBuilder<VideoPlayerValue>(
                              valueListenable: controller,
                              builder: (context, value, _) {
                                if (value.isPlaying) return const SizedBox.shrink();
                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _togglePlay,
                                  child: const Center(
                                    child: CircleAvatar(
                                      radius: 30,
                                      backgroundColor: Color(0x99000000),
                                      child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    )
                  : _buildPlayer(gc),
            ),
            if (initialized) Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: _controls(controller, gc)),
          ],
        ),
      ),
    );
  }
}
