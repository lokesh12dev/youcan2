import 'dart:async';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_nutrition.dart';
import '../../../state/skin_state.dart';
import '../../../widgets/local_image.dart';

class SkinPlayer extends StatefulWidget {
  const SkinPlayer({super.key, required this.lesson, required this.initialStep, required this.onAction})
    : _fixturePath = null;

  @visibleForTesting
  const SkinPlayer.testOnly({
    super.key,
    required this.lesson,
    required this.initialStep,
    required this.onAction,
    required String existingBundledAsset,
  }) : _fixturePath = existingBundledAsset;

  final SkinLesson lesson;
  final int initialStep;
  final ValueChanged<int> onAction;
  final String? _fixturePath;
  @override
  State<SkinPlayer> createState() => SkinPlayerState();
}

class SkinPlayerState extends State<SkinPlayer> with WidgetsBindingObserver {
  VideoPlayerController? _player;
  bool _failed = false, _ready = false, _seeking = false, _captions = true;
  int? _pending, _step;
  int _savedMs = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    final lesson = widget.lesson;
    if (!lesson.hasApprovedMedia) return;
    final media = lesson.media!;
    final path = widget._fixturePath ?? media.path;
    try {
      final bytes = await rootBundle.load(path);
      if (sha256.convert(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes)).toString() !=
          media.sha256) {
        throw const FormatException('Asset revision mismatch');
      }
      if (!mounted) return;
      final player = _player = bundledVideo(path);
      await player.initialize();
      if (!mounted) return;
      if ((player.value.duration.inMilliseconds - media.durationMs).abs() > 100) {
        throw const FormatException('Duration mismatch');
      }
      if (media.hasAudio && media.captions != null) {
        await player.setClosedCaptionFile(rootBundle.loadString(media.captions!).then(WebVTTCaptionFile.new));
      }
      if (!mounted) return;
      final resume = SkinState.instance.getResume(lesson.id);
      final first = lesson.chapters.where((c) => c.index == widget.initialStep).firstOrNull;
      final position = resume?.revision == lesson.revision && resume?.chapterIndex == widget.initialStep
          ? resume?.positionMs
          : null;
      await player.seekTo(
        Duration(milliseconds: (position ?? first?.startMs ?? 0).clamp(0, media.durationMs - 1)),
      );
      if (!mounted) return;
      player.addListener(_tick);
      setState(() => _ready = true);
      _tick();
    } catch (_) {
      if (mounted) await _fail();
    }
  }

  Future<void> _fail() async {
    if (_failed) return;
    final player = _player;
    player?.removeListener(_tick);
    setState(() {
      _ready = false;
      _failed = true;
      _player = null;
      _pending = null;
    });
    await player?.dispose();
  }

  void _tick() {
    final value = _player!.value;
    if (!mounted || _seeking || _failed) return;
    if (value.hasError) {
      unawaited(_fail());
      return;
    }
    final ms = value.position.inMilliseconds;
    final cue = widget.lesson.chapters.lastWhere(
      (c) => c.startMs <= ms,
      orElse: () => widget.lesson.chapters.first,
    );
    if (_step != cue.index) {
      _step = cue.index;
      widget.onAction(cue.index);
    }
    if (!value.isPlaying || (ms - _savedMs).abs() >= 5000) _save(ms);
  }

  void _save(int ms) {
    if (widget._fixturePath != null || _savedMs == ms || _step == null) return;
    _savedMs = ms;
    unawaited(
      SkinState.instance.updateResume(
        widget.lesson.id,
        revision: widget.lesson.revision,
        positionMs: ms,
        chapterIndex: _step,
      ),
    );
  }

  void selectAction(int index) {
    if (!widget.lesson.capabilities.contains(ContentCapability.seek)) return;
    final cue = widget.lesson.chapters.where((c) => c.index == index).firstOrNull;
    if (cue != null) _seek(cue.startMs);
  }

  /// Pauses playback without leaving the player (used when a guided step
  /// boundary should hold the learner).
  void pause() => _player?.pause();

  /// Seeks back to the start of the chapter currently being followed.
  void replayAction() {
    if (_step case final step?) selectAction(step);
  }

  Future<void> _seek(int target) async {
    final player = _player;
    if (player == null ||
        !_ready ||
        _failed ||
        !widget.lesson.capabilities.contains(ContentCapability.seek)) {
      return;
    }
    _pending = target;
    if (_seeking) return;
    _seeking = true;
    try {
      while (mounted && _pending != null) {
        final next = _pending!;
        _pending = null;
        await player.seekTo(Duration(milliseconds: next));
      }
    } catch (_) {
      if (mounted) await _fail();
    } finally {
      _seeking = false;
      if (mounted && _ready) _tick();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _ready) _player?.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _player?.removeListener(_tick);
    if (_ready) _save(_player!.value.position.inMilliseconds);
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = _player;
    if (_failed) {
      return ListTile(
        title: Text(t.skinMediaUnavailable),
        trailing: IconButton(
          tooltip: t.skinRetry,
          icon: const Icon(Icons.refresh),
          onPressed: () async {
            setState(() {
              _failed = false;
              _step = null;
            });
            if (mounted) await _load();
          },
        ),
      );
    }
    if (player == null || !_ready) return const LinearProgressIndicator();
    final lesson = widget.lesson;
    Widget frame() => AspectRatio(
      aspectRatio: player.value.aspectRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          VideoPlayer(player),
          if (_captions)
            ValueListenableBuilder(
              valueListenable: player,
              builder: (_, value, _) => Align(
                alignment: Alignment.bottomCenter,
                child: ClosedCaption(text: value.caption.text),
              ),
            ),
        ],
      ),
    );
    return Column(
      children: [
        frame(),
        ValueListenableBuilder(
          valueListenable: player,
          builder: (_, v, _) => Slider(
            value: v.position.inMilliseconds.toDouble().clamp(0, lesson.media!.durationMs.toDouble()),
            max: lesson.media!.durationMs.toDouble(),
            onChanged: lesson.capabilities.contains(ContentCapability.seek) ? (v) => _seek(v.round()) : null,
          ),
        ),
        Wrap(
          children: [
            ValueListenableBuilder(
              valueListenable: player,
              builder: (_, v, _) => IconButton(
                tooltip: v.isPlaying ? t.skinPause : t.skinPlay,
                icon: Icon(v.isPlaying ? Icons.pause : Icons.play_arrow),
                onPressed: v.isPlaying ? player.pause : player.play,
              ),
            ),
            PopupMenuButton<double>(
              tooltip: t.skinPlaybackSpeed,
              onSelected: player.setPlaybackSpeed,
              itemBuilder: (_) => [
                for (final rate in [0.75, 1.0, 1.25, 1.5, 2.0])
                  PopupMenuItem(value: rate, child: Text('$rate×')),
              ],
            ),
            if (lesson.media!.hasAudio && lesson.media!.captions != null)
              IconButton(
                tooltip: t.skinCaptions,
                isSelected: _captions,
                onPressed: () => setState(() => _captions = !_captions),
                icon: const Icon(Icons.closed_caption),
              ),
            IconButton(
              tooltip: t.skinFullscreen,
              icon: const Icon(Icons.fullscreen),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: Text(lesson.name)),
                    body: Center(child: frame()),
                    floatingActionButton: ValueListenableBuilder(
                      valueListenable: player,
                      builder: (_, v, _) => FloatingActionButton(
                        tooltip: v.isPlaying ? t.skinPause : t.skinPlay,
                        onPressed: v.isPlaying ? player.pause : player.play,
                        child: Icon(v.isPlaying ? Icons.pause : Icons.play_arrow),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: Text(t.skinChapterList),
          children: [
            for (final cue in lesson.chapters)
              ListTile(
                title: Text(cue.label),
                onTap: lesson.capabilities.contains(ContentCapability.seek) ? () => _seek(cue.startMs) : null,
              ),
          ],
        ),
        ExpansionTile(
          title: Text(t.skinTranscript),
          children: [Padding(padding: const EdgeInsets.all(16), child: Text(lesson.media!.transcript))],
        ),
      ],
    );
  }
}
