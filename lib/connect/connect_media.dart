import 'dart:async';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'connect_api.dart';
import 'connect_entry.dart';
import 'connect_image.dart';
import '../theme/app_colors.dart';

Future<String?> showConnectAttachments(BuildContext context, {required bool trainer}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: DefaultTabController(
          length: 2,
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .58,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text('Share in Connect', style: connectTitle(context, 32)),
                  ),
                ),
                const TabBar(
                  tabs: [
                    Tab(text: 'Media'),
                    Tab(text: 'Coaching'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _attachmentOptions(context, [
                        ('images', 'Choose photos', Icons.photo_library_outlined),
                        ('video', 'Choose a video', Icons.video_library_outlined),
                        if (!kIsWeb &&
                            (defaultTargetPlatform == TargetPlatform.iOS ||
                                defaultTargetPlatform == TargetPlatform.android)) ...[
                          ('camera', 'Take a photo', Icons.photo_camera_outlined),
                          ('capture', 'Record exercise video', Icons.videocam_outlined),
                          ('voice', 'Record voice note', Icons.mic_none),
                        ],
                        ('document', 'Attach a file', Icons.description_outlined),
                      ]),
                      _attachmentOptions(context, [
                        if (trainer) ...[
                          ('workout', 'Assign a workout', Icons.fitness_center),
                          ('check_in', 'Request a check-in', Icons.checklist_rounded),
                          ('nutrition_plan', 'Share a meal plan', Icons.restaurant_menu),
                        ],
                        ('library_recipe', 'Share a YouCan recipe', Icons.menu_book_outlined),
                        ('exercise_reference', 'Share an exercise', Icons.fitness_center_outlined),
                        ('progress_update', 'Share a progress update', Icons.insights_outlined),
                        ('appointment_share', 'Share a consultation', Icons.event_outlined),
                        ('skin_resource', 'Share a Skin & Nutrition guide', Icons.auto_stories_outlined),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

Widget _attachmentOptions(BuildContext context, List<(String, String, IconData)> options) => ListView(
  children: [
    for (final (id, label, icon) in options)
      ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(context, id)),
  ],
);

class ConnectPickedMedia {
  const ConnectPickedMedia(
    this.name,
    this.size,
    this.open, {
    this.localPath,
    this.temporary = false,
    this.metadata,
  });
  final String name;
  final int size;
  final Stream<List<int>> Function() open;
  final String? localPath;
  final bool temporary;
  final Json? metadata;
}

Future<List<ConnectPickedMedia>> pickConnectMedia(BuildContext context, String choice) async {
  if (choice == 'voice') {
    final file = await showModalBottomSheet<ConnectPickedMedia>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => const _VoiceRecorder(),
    );
    return [?file];
  }
  if (choice == 'document') {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'mp4', 'mov', 'mp3', 'm4a', 'wav', 'ogg'],
      withData: kIsWeb,
    );
    final file = result?.files.single;
    if (file == null) return [];
    final bytes = file.bytes;
    if (bytes != null) return [ConnectPickedMedia(file.name, file.size, () => Stream.value(bytes))];
    final disk = File(file.path!);
    return [ConnectPickedMedia(file.name, file.size, disk.openRead, localPath: file.path)];
  }
  final picker = ImagePicker();
  final List<XFile> picks;
  if (choice == 'images') {
    picks = await picker.pickMultiImage(
      limit: 8,
      maxWidth: 2160,
      imageQuality: 88,
      requestFullMetadata: false,
    );
  } else {
    final XFile? pick;
    if (choice == 'camera') {
      pick = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 2160,
        imageQuality: 88,
        requestFullMetadata: false,
      );
    } else {
      pick = await picker.pickVideo(
        source: choice == 'capture' ? ImageSource.camera : ImageSource.gallery,
        maxDuration: const Duration(minutes: 3),
      );
    }
    picks = [?pick];
  }
  return [
    for (final file in picks)
      ConnectPickedMedia(file.name, await file.length(), file.openRead, localPath: kIsWeb ? null : file.path),
  ];
}

Future<Json?> sendConnectMedia(
  BuildContext context,
  ConnectApi api,
  String conversation,
  ConnectPickedMedia file,
) async {
  if (file.size < 1 || file.size > 32 * 1024 * 1024) {
    connectNotice(context, 'Choose a file smaller than 32 MB.');
    return null;
  }
  try {
    return await showDialog<Json>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UploadDialog(api: api, conversation: conversation, file: file),
    );
  } finally {
    if (file.temporary && file.localPath != null) {
      await File(file.localPath!).delete().catchError((Object _) => File(file.localPath!));
    }
  }
}

class _UploadDialog extends StatefulWidget {
  const _UploadDialog({required this.api, required this.conversation, required this.file});
  final ConnectApi api;
  final String conversation;
  final ConnectPickedMedia file;

  @override
  State<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends State<_UploadDialog> {
  final _id = operationId();
  final _caption = TextEditingController();
  Completer<void>? _abort;
  double? _progress;
  String? _error;
  late final _extension = widget.file.name.split('.').last.toLowerCase();
  bool get _photo => const ['jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'].contains(_extension);
  bool get _video => const ['mp4', 'mov'].contains(_extension);
  bool get _audio => const ['m4a', 'mp3', 'wav', 'ogg'].contains(_extension);
  late final Future<Uint8List> _photoBytes = _readPhoto();
  VideoPlayerController? _previewVideo;
  Future<void>? _videoReady;

  @override
  void initState() {
    super.initState();
    final path = widget.file.localPath;
    if (_video && path != null) {
      final video = VideoPlayerController.file(File(path));
      _previewVideo = video;
      _videoReady = video.initialize();
    }
  }

  Future<Uint8List> _readPhoto() async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in widget.file.open()) {
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  Future<void> _send() async {
    await _previewVideo?.pause();
    if (!mounted || _progress != null) return;
    setState(() {
      _progress = 0;
      _error = null;
    });
    final abort = Completer<void>();
    _abort = abort;
    try {
      final stored = await widget.api.upload(
        widget.conversation,
        _id,
        widget.file.name,
        widget.file.size,
        widget.file.open(),
        (value) {
          if (mounted && !abort.isCompleted && (value - (_progress ?? 0) >= .02 || value == 1)) {
            setState(() => _progress = value);
          }
        },
        abort.future,
      );
      if (!mounted || abort.isCompleted) return;
      Navigator.pop(context, {
        'kind': 'attachment',
        'attachmentId': stored['id'],
        'body': _caption.text.trim(),
        'payload': ?widget.file.metadata,
      });
    } catch (error) {
      if (mounted && !abort.isCompleted) {
        setState(() {
          _error = connectError(error);
          _progress = null;
        });
      }
    } finally {
      if (!abort.isCompleted) abort.complete();
    }
  }

  @override
  void dispose() {
    if (_abort case final abort? when !abort.isCompleted) abort.complete();
    unawaited(_previewVideo?.dispose());
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.file.metadata?['purpose'] == 'voice_note'
          ? 'Preview voice note'
          : _photo
          ? 'Preview photo'
          : _video
          ? 'Preview video'
          : 'Share attachment',
      style: connectTitle(context, 33),
    ),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.file.name, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 4),
        Text('${(widget.file.size / 1024).ceil()} KB · Shared with this coaching contact'),
        if (_photo)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FutureBuilder<Uint8List>(
              future: _photoBytes,
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Text('Photo preview unavailable.');
                if (!snapshot.hasData) return const LinearProgressIndicator();
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    snapshot.requireData,
                    height: 185,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Text('Photo preview unavailable.'),
                  ),
                );
              },
            ),
          ),
        if (_previewVideo case final video?)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FutureBuilder<void>(
              future: _videoReady,
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Text('Video preview unavailable.');
                if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                return SizedBox(height: 220, child: ConnectVideoControls(video: video, fullscreen: true));
              },
            ),
          ),
        if (widget.file.localPath case final path? when _audio) ...[
          const SizedBox(height: 10),
          _AudioControls(source: DeviceFileSource(path), metadata: widget.file.metadata),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _caption,
          maxLines: 3,
          maxLength: 2000,
          enabled: _progress == null,
          decoration: const InputDecoration(labelText: 'Caption (optional)'),
        ),
        if (_progress case final value?) ...[
          LinearProgressIndicator(value: value == 1 ? null : value),
          const SizedBox(height: 5),
          Text(value == 1 ? 'Checking upload…' : '${(value * 100).round()}% uploaded'),
        ],
        if (_error case final error?)
          Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        onPressed: _progress == null ? _send : null,
        child: Text(_error == null ? 'Upload and send' : 'Retry upload'),
      ),
    ],
  );
}

class _VoiceRecorder extends StatefulWidget {
  const _VoiceRecorder();

  @override
  State<_VoiceRecorder> createState() => _VoiceRecorderState();
}

class _VoiceRecorderState extends State<_VoiceRecorder> with WidgetsBindingObserver {
  final _recorder = AudioRecorder();
  final _watch = Stopwatch();
  Timer? _timer;
  bool _working = false;
  bool _keepFile = false;
  bool _recording = false;
  String? _path;
  String? _error;
  final _samples = <int>[];
  StreamSubscription<Amplitude>? _levels;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> _start() async {
    setState(() {
      _working = true;
      _error = null;
      _samples.clear();
      _watch.reset();
    });
    try {
      if (!await _recorder.hasPermission()) {
        throw const ConnectException('Allow microphone access in Settings to record.');
      }
      final directory = await getTemporaryDirectory();
      final path = '${directory.path}/voice-${operationId()}.m4a';
      if (!mounted) return;
      _path = path;
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, numChannels: 1),
        path: path,
      );
      if (!mounted) return;
      _recording = true;
      _watch.start();
      _levels = _recorder.onAmplitudeChanged(const Duration(milliseconds: 150)).listen((value) {
        if (mounted && _watch.isRunning && value.current.isFinite) {
          setState(() => _samples.add(((value.current + 60) / 60 * 100).clamp(0, 100).round()));
        }
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_watch.elapsed.inMinutes >= 5) {
          unawaited(_finish());
        } else {
          setState(() {});
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = connectError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _togglePause() async {
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      if (_watch.isRunning) {
        await _recorder.pause();
        _watch.stop();
      } else {
        await _recorder.resume();
        _watch.start();
      }
    } catch (error) {
      if (mounted) _error = connectError(error);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _finish() async {
    if (_working || !_recording) return;
    setState(() => _working = true);
    _timer?.cancel();
    await _levels?.cancel();
    _watch.stop();
    try {
      final path = await _recorder.stop();
      _recording = false;
      if (path == null) throw const ConnectException('The recording could not be saved.');
      final file = File(path);
      final size = await file.length();
      if (!mounted) return;
      final stride = (_samples.length / 96).ceil().clamp(1, 100);
      final waveform = [for (var index = 0; index < _samples.length; index += stride) _samples[index]];
      _keepFile = true;
      Navigator.pop(
        context,
        ConnectPickedMedia(
          'Voice note.m4a',
          size,
          file.openRead,
          localPath: path,
          temporary: true,
          metadata: {
            'purpose': 'voice_note',
            'duration_ms': _watch.elapsedMilliseconds.clamp(1, 305000),
            'amplitude': waveform,
          },
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = connectError(error);
          _working = false;
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _recording) unawaited(_finish());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(_levels?.cancel());
    final path = _path;
    unawaited(
      _recorder
          .dispose()
          .whenComplete(() async {
            if (!_keepFile && path != null) {
              final file = File(path);
              if (await file.exists()) await file.delete();
            }
          })
          .catchError((Object _) {}),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Voice note', style: connectTitle(context, 34)),
          const SizedBox(height: 13),
          Text(
            _recording
                ? '${_mediaTime(_watch.elapsed)}${_watch.isRunning ? '' : ' · Paused'}'
                : 'You can preview your recording before sending.',
          ),
          if (_samples.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: _Waveform(samples: _samples.reversed.take(48).toList().reversed.toList(), progress: 1),
            ),
          if (_error case final error?)
            Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _working ? null : (_recording ? _finish : _start),
            icon: Icon(_recording ? Icons.stop_circle_outlined : Icons.mic_none),
            label: Text(_recording ? 'Stop and preview' : 'Start recording'),
          ),
          if (_recording)
            TextButton(
              onPressed: _working ? null : _togglePause,
              child: Text(_watch.isRunning ? 'Pause recording' : 'Resume recording'),
            ),
          TextButton(onPressed: _working ? null : () => Navigator.pop(context), child: const Text('Discard')),
        ],
      ),
    ),
  );
}

class ConnectMediaTile extends StatelessWidget {
  const ConnectMediaTile({
    super.key,
    required this.api,
    required this.conversation,
    required this.attachment,
    this.metadata,
  });
  final ConnectApi api;
  final String conversation;
  final Json attachment;
  final Json? metadata;

  @override
  Widget build(BuildContext context) {
    final mime = attachment['mime'] as String;
    final icon = mime.startsWith('image/')
        ? Icons.image_outlined
        : mime.startsWith('video/')
        ? Icons.play_circle_outline
        : mime.startsWith('audio/')
        ? Icons.graphic_eq
        : Icons.description_outlined;
    return TextButton.icon(
      onPressed: () => openConnectMedia(context, api, conversation, attachment, metadata: metadata),
      icon: mime.startsWith('image/')
          ? SizedBox.square(
              dimension: 48,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ConnectImage(
                  key: ValueKey(attachment['id']),
                  api: api,
                  path: '/conversations/$conversation/attachments/${attachment['id']}/thumbnail',
                  fallback: Icon(icon),
                ),
              ),
            )
          : Icon(icon),
      label: Flexible(
        child: Text(
          metadata?['purpose'] == 'voice_note'
              ? 'Voice note · ${_mediaTime(Duration(milliseconds: metadata!['duration_ms'] as int))}'
              : attachment['filename'] as String,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

Future<void> openConnectMedia(
  BuildContext context,
  ConnectApi api,
  String conversation,
  Json attachment, {
  Duration? start,
  Json? metadata,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => _MediaViewer(
      api: api,
      conversation: conversation,
      attachment: attachment,
      start: start,
      metadata: metadata,
    ),
  ),
);

class _MediaViewer extends StatefulWidget {
  const _MediaViewer({
    required this.api,
    required this.conversation,
    required this.attachment,
    this.start,
    this.metadata,
  });
  final ConnectApi api;
  final String conversation;
  final Json attachment;
  final Duration? start;
  final Json? metadata;

  @override
  State<_MediaViewer> createState() => _MediaViewerState();
}

class _MediaViewerState extends State<_MediaViewer> {
  VideoPlayerController? _video;
  Future<void>? _loading;
  Map<String, String>? _headers;
  Uint8List? _image;
  late final _mime = widget.attachment['mime'] as String;
  late final _uri = widget.api.uri(
    '/conversations/${widget.conversation}/attachments/${widget.attachment['id']}',
  );
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loading = _initialize();
  }

  Future<void> _initialize() async {
    final headers = await widget.api.authorization();
    if (!mounted) return;
    _headers = headers;
    if (_mime.startsWith('video/') && !kIsWeb) {
      final video = VideoPlayerController.networkUrl(_uri, httpHeaders: headers);
      _video = video;
      await video.initialize().timeout(const Duration(seconds: 20));
      if (widget.start case final start? when mounted) {
        await video.seekTo(start > video.value.duration ? video.value.duration : start);
      }
    }
    if (_mime.startsWith('image/')) {
      final response = await http.get(_uri, headers: headers).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) throw const ConnectException('Attachment unavailable.');
      _image = response.bodyBytes;
    }
  }

  Future<void> _previewPdf() async {
    setState(() => _saving = true);
    try {
      final response = await http
          .get(_uri, headers: await widget.api.authorization())
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) throw const ConnectException('Document unavailable.');
      if (mounted) {
        await const MethodChannel(
          'youcan/connect_document',
        ).invokeMethod<void>('previewPdf', {
          'bytes': response.bodyBytes,
          'filename': widget.attachment['filename'] as String,
        });
      }
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _retry() {
    final previous = _video;
    _video = null;
    unawaited(previous?.dispose());
    setState(() => _loading = _initialize());
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final response = await http
          .get(_uri, headers: await widget.api.authorization())
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200) throw const ConnectException('Attachment unavailable.');
      final filename = widget.attachment['filename'] as String;
      final result = await FilePicker.platform.saveFile(fileName: filename, bytes: response.bodyBytes);
      if (result != null && mounted) connectNotice(context, 'Attachment saved.');
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    unawaited(_video?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.attachment['filename'] as String),
      actions: [
        IconButton(
          tooltip: 'Save attachment',
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.download),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: FutureBuilder<void>(
          future: _loading,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(connectError(snapshot.error!)),
                  TextButton(onPressed: _retry, child: const Text('Retry preview')),
                ],
              );
            }
            if (snapshot.connectionState != ConnectionState.done) return const CircularProgressIndicator();
            if (_image case final bytes?) return InteractiveViewer(maxScale: 5, child: Image.memory(bytes));
            if (_video case final video?) return ConnectVideoControls(video: video, fullscreen: true);
            if (_mime.startsWith('audio/') && !kIsWeb) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: _AudioControls(
                  source: UrlSource(_uri.toString(), mimeType: _mime),
                  headers: _headers,
                  metadata: widget.metadata,
                ),
              );
            }
            if (_mime == 'application/pdf' && !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
              return FilledButton.tonalIcon(
                onPressed: _saving ? null : _previewPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(_saving ? 'Opening document…' : 'Preview PDF'),
              );
            }
            return FilledButton.tonalIcon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.download),
              label: const Text('Download attachment'),
            );
          },
        ),
      ),
    ),
  );
}

class ConnectVideoControls extends StatelessWidget {
  const ConnectVideoControls({super.key, required this.video, this.fullscreen = false});
  final VideoPlayerController video;
  final bool fullscreen;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<VideoPlayerValue>(
    valueListenable: video,
    builder: (context, value, _) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: AspectRatio(aspectRatio: value.aspectRatio, child: VideoPlayer(video)),
        ),
        VideoProgressIndicator(video, allowScrubbing: true, padding: const EdgeInsets.all(12)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: value.isPlaying ? 'Pause' : 'Play',
              icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
              onPressed: value.isPlaying ? video.pause : video.play,
            ),
            Text('${_mediaTime(value.position)} / ${_mediaTime(value.duration)}'),
            PopupMenuButton<double>(
              tooltip: 'Playback speed',
              onSelected: video.setPlaybackSpeed,
              itemBuilder: (_) => [
                for (final speed in [.5, .75, 1.0, 1.5, 2.0])
                  PopupMenuItem(value: speed, child: Text('$speed×')),
              ],
              child: Padding(padding: const EdgeInsets.all(12), child: Text('${value.playbackSpeed}×')),
            ),
            if (fullscreen)
              IconButton(
                tooltip: 'Fullscreen video',
                icon: const Icon(Icons.fullscreen_rounded),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    fullscreenDialog: true,
                    builder: (_) => Scaffold(
                      backgroundColor: Colors.black,
                      appBar: AppBar(title: const Text('Video')),
                      body: SafeArea(
                        child: Center(child: ConnectVideoControls(video: video)),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _AudioControls extends StatefulWidget {
  const _AudioControls({required this.source, this.headers, this.metadata});
  final Source source;
  final Map<String, String>? headers;
  final Json? metadata;

  @override
  State<_AudioControls> createState() => _AudioControlsState();
}

class _AudioControlsState extends State<_AudioControls> {
  final _audio = AudioPlayer();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  late Duration _duration = Duration(milliseconds: widget.metadata?['duration_ms'] as int? ?? 0);
  Duration _position = Duration.zero;
  double _speed = 1;
  bool _playing = false;
  bool _starting = false;
  bool _loaded = false;
  File? _temporary;

  @override
  void initState() {
    super.initState();
    _subscriptions.addAll([
      _audio.onPlayerStateChanged.listen((value) => setState(() => _playing = value == PlayerState.playing)),
      _audio.onDurationChanged.listen((value) => setState(() => _duration = value)),
      _audio.onPositionChanged.listen((value) => setState(() => _position = value)),
      _audio.onPlayerComplete.listen((_) => setState(() => _position = Duration.zero)),
    ]);
  }

  Future<void> _toggle() async {
    setState(() => _starting = true);
    try {
      if (_playing) {
        await _audio.pause();
      } else if (_loaded) {
        await _audio.resume();
      } else {
        var source = widget.source;
        if (source is UrlSource && widget.headers != null) {
          final response = await http
              .get(Uri.parse(source.url), headers: widget.headers)
              .timeout(const Duration(seconds: 30));
          if (response.statusCode != 200) throw const ConnectException('Audio unavailable.');
          final directory = await getTemporaryDirectory();
          if (!mounted) return;
          final extension = switch (source.mimeType) {
            'audio/mpeg' => '.mp3',
            'audio/wav' => '.wav',
            'audio/ogg' => '.ogg',
            _ => '.m4a',
          };
          final file = File('${directory.path}/voice-${operationId()}$extension');
          _temporary = file;
          await file.writeAsBytes(response.bodyBytes);
          if (!mounted) {
            await file.delete();
            return;
          }
          source = DeviceFileSource(file.path, mimeType: source.mimeType);
        }
        await _audio.setReleaseMode(ReleaseMode.stop);
        await _audio.play(source);
        _loaded = true;
        await _audio.setPlaybackRate(_speed);
      }
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(
      _audio
          .dispose()
          .whenComplete(() async {
            if (_temporary case final file? when await file.exists()) await file.delete();
          })
          .catchError((Object _) {}),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _duration.inMilliseconds == 0
        ? 0.0
        : (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);
    final samples = (widget.metadata?['amplitude'] as List?)?.cast<int>() ?? const <int>[];
    return Row(
      children: [
        IconButton(
          tooltip: _playing ? 'Pause audio' : 'Play audio',
          onPressed: _starting ? null : _toggle,
          icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (samples.isNotEmpty) _Waveform(samples: samples, progress: progress),
              Slider(
                value: progress,
                onChanged: !_loaded
                    ? null
                    : (value) =>
                          _audio.seek(Duration(milliseconds: (_duration.inMilliseconds * value).round())),
              ),
              Text('${_mediaTime(_position)} / ${_mediaTime(_duration)}'),
            ],
          ),
        ),
        PopupMenuButton<double>(
          tooltip: 'Audio playback speed',
          onSelected: (speed) async {
            setState(() => _speed = speed);
            if (_loaded) await _audio.setPlaybackRate(speed);
          },
          itemBuilder: (_) => [
            for (final speed in [1.0, 1.5, 2.0]) PopupMenuItem(value: speed, child: Text('$speed×')),
          ],
          child: Padding(padding: const EdgeInsets.all(8), child: Text('$_speed×')),
        ),
      ],
    );
  }
}

class _Waveform extends StatelessWidget {
  const _Waveform({required this.samples, required this.progress});
  final List<int> samples;
  final double progress;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 29,
    child: Row(
      children: [
        for (final (index, sample) in samples.indexed)
          Expanded(
            child: FractionallySizedBox(
              widthFactor: .55,
              child: Container(
                height: 3 + 26 * sample / 100,
                decoration: BoxDecoration(
                  color: index / samples.length < progress ? context.gc.accent : context.gc.textTertiary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

String _mediaTime(Duration value) =>
    '${value.inMinutes.toString().padLeft(2, '0')}:${(value.inSeconds % 60).toString().padLeft(2, '0')}';

class ConnectMessageText extends StatelessWidget {
  const ConnectMessageText(this.body, {super.key});
  final String body;

  @override
  Widget build(BuildContext context) {
    final matches = RegExp(r'https?://[^\s<>]+', caseSensitive: false).allMatches(body);
    if (matches.isEmpty) return Text(body);
    var end = 0;
    return Text.rich(
      TextSpan(
        children: [
          for (final match in matches) ...[
            if (match.start > end) TextSpan(text: body.substring(end, match.start)),
            WidgetSpan(
              child: InkWell(
                onTap: () async {
                  final uri = Uri.tryParse(match.group(0)!);
                  if (uri == null ||
                      uri.host.isEmpty ||
                      !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                    if (context.mounted) connectNotice(context, 'Couldn’t open this link.');
                  }
                },
                child: Text(
                  body.substring(match.start, end = match.end),
                  style: const TextStyle(decoration: TextDecoration.underline),
                ),
              ),
            ),
          ],
          if (end < body.length) TextSpan(text: body.substring(end)),
        ],
      ),
    );
  }
}
