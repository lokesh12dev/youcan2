import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:livekit_client/livekit_client.dart' as livekit;

import '../theme/app_colors.dart';
import 'connect_api.dart';
import 'connect_entry.dart';
import 'connect_session.dart';

class ConnectCallPanel extends StatefulWidget {
  const ConnectCallPanel({
    super.key,
    required this.session,
    required this.path,
    required this.peer,
    this.appointment,
  });

  final ConnectSession session;
  final String path;
  final String peer;
  final String? appointment;

  @override
  State<ConnectCallPanel> createState() => _ConnectCallPanelState();
}

class _ConnectCallPanelState extends State<ConnectCallPanel> {
  Json? _call;
  bool _available = false;
  bool _loading = false;
  bool _refreshAgain = false;
  bool _acting = false;
  int _change = -1;
  String get _path => '${widget.path}/call';

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_changed);
    unawaited(_refresh());
  }

  void _changed() {
    if (_change == widget.session.change) return;
    _change = widget.session.change;
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    if (_loading) {
      _refreshAgain = true;
      return;
    }
    _loading = true;
    try {
      final result = await widget.session.api.request('GET', _path) as Json;
      if (mounted) {
        setState(() {
          _available = result['available'] == true;
          _call = result['call'] as Json?;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _available = false);
    } finally {
      _loading = false;
      if (_refreshAgain && mounted) {
        _refreshAgain = false;
        unawaited(_refresh());
      }
    }
  }

  Future<void> _action(String action, {bool video = false}) async {
    if (_acting) return;
    final path = action == 'start' ? _path : '$_path/${_call!['id']}/$action';
    setState(() => _acting = true);
    try {
      final result = await widget.session.api.request(
        'POST',
        path,
        body: action == 'start' ? {'video': video, 'appointment': ?widget.appointment} : null,
      );
      if (!mounted) return;
      if (action == 'join') {
        final endPath = '${path.substring(0, path.lastIndexOf('/'))}/end';
        final api = widget.session.api;
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => _CoachingCall(
              grant: result as Json,
              peer: widget.peer,
              rejoin: () async => await api.request('POST', path) as Json,
              onEnd: () async {
                await api.request('POST', endPath);
              },
            ),
          ),
        );
      }
      await _refresh();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
      await _refresh();
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _history() async {
    try {
      final calls = jsonRows(await widget.session.api.request('GET', '$_path/history'));
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Call history')),
              if (calls.isEmpty) const ListTile(title: Text('No previous calls.')),
              for (final call in calls)
                ListTile(
                  leading: Icon(call['video'] == true ? Icons.videocam_outlined : Icons.call_outlined),
                  title: Text(
                    '${call['outgoing'] == true ? 'Outgoing' : 'Incoming'} '
                    '${call['video'] == true ? 'video' : 'voice'} call',
                  ),
                  subtitle: Text(
                    '${DateFormat.MMMEd().add_jm().format(DateTime.parse(call['created_at'] as String).toLocal())} · ${call['accepted_at'] == null ? 'Unanswered' : 'Ended'}',
                  ),
                ),
            ],
          ),
        ),
      );
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_available) {
      return widget.appointment == null || _loading
          ? const SizedBox.shrink()
          : const ListTile(title: Text('Calling is temporarily unavailable.'));
    }
    final call = _call;
    if (call != null && widget.appointment != null && call['appointment_id'] != widget.appointment) {
      return const ListTile(title: Text('Another call is already active in this conversation.'));
    }
    if (call == null) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: PopupMenuButton<String>(
          tooltip: 'Start a coaching call',
          enabled: !_acting,
          icon: const Icon(Icons.phone_outlined),
          onSelected: (choice) =>
              choice == 'history' ? _history() : _action('start', video: choice == 'video'),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'voice', child: Text('Request a voice call')),
            PopupMenuItem(value: 'video', child: Text('Request a video call')),
            PopupMenuItem(value: 'history', child: Text('Call history')),
          ],
        ),
      );
    }
    final accepted = call['accepted_at'] != null;
    final outgoing = call['outgoing'] == true;
    final type = call['video'] == true ? 'Video call' : 'Voice call';
    return ListTile(
      dense: true,
      title: Text(type),
      subtitle: Text(
        accepted
            ? 'Ready to join'
            : outgoing
            ? 'Waiting for acceptance'
            : 'Incoming request',
      ),
      trailing: Wrap(
        children: [
          TextButton(
            onPressed: _acting ? null : () => _action('end'),
            child: Text(accepted ? 'End' : 'Dismiss'),
          ),
          if (accepted || !outgoing)
            FilledButton.tonal(
              onPressed: _acting ? null : () => _action(accepted ? 'join' : 'accept'),
              child: Text(accepted ? 'Join' : 'Accept'),
            ),
        ],
      ),
    );
  }
}

class _CoachingCall extends StatefulWidget {
  const _CoachingCall({required this.grant, required this.peer, required this.rejoin, required this.onEnd});

  final Json grant;
  final String peer;
  final Future<Json> Function() rejoin;
  final Future<void> Function() onEnd;

  @override
  State<_CoachingCall> createState() => _CoachingCallState();
}

class _CoachingCallState extends State<_CoachingCall> {
  final _room = livekit.Room(roomOptions: const livekit.RoomOptions(adaptiveStream: true, dynacast: true));
  bool _connecting = true;
  bool _connected = false;
  bool _microphone = false;
  bool _camera = false;
  bool _changingDevice = false;
  bool _ending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_join());
  }

  Future<void> _join({bool retry = false}) async {
    if (retry) {
      setState(() {
        _connecting = true;
        _error = null;
        _microphone = false;
        _camera = false;
      });
    }
    try {
      final grant = retry ? await widget.rejoin() : widget.grant;
      if (!mounted) return;
      await _room.connect(grant['url'] as String, grant['token'] as String);
      if (mounted) setState(() => _connected = true);
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn’t join the call.');
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _toggle({required bool microphone}) async {
    final participant = _room.localParticipant;
    if (participant == null || _changingDevice || _ending) return;
    setState(() => _changingDevice = true);
    try {
      final enable = microphone ? !_microphone : !_camera;
      final publication = microphone
          ? await participant.setMicrophoneEnabled(enable)
          : await participant.setCameraEnabled(enable);
      if (!mounted) return;
      if (enable && publication == null) throw StateError('Media permission was denied');
      setState(() {
        if (microphone) {
          _microphone = enable;
        } else {
          _camera = enable;
        }
      });
    } catch (_) {
      if (mounted) connectNotice(context, microphone ? 'Microphone unavailable.' : 'Camera unavailable.');
    } finally {
      if (mounted) setState(() => _changingDevice = false);
    }
  }

  Future<void> _leave() async {
    if (_ending) return;
    setState(() => _ending = true);
    try {
      await _room.disconnect();
    } catch (_) {
      // The media connection is disposed when this route closes.
    }
    try {
      await widget.onEnd();
    } catch (_) {
      if (mounted) connectNotice(context, 'You disconnected, but the call status could not be updated.');
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    if (!_ending) unawaited(widget.onEnd().catchError((Object _) {}));
    unawaited(_room.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.grant['video'] == true ? 'Coaching video call' : 'Coaching voice call'),
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _room,
        builder: (context, _) {
          final online = _room.connectionState == livekit.ConnectionState.connected;
          final remote = _room.remoteParticipants.values.firstOrNull;
          final remoteVideo = remote?.videoTrackPublications.where((p) => !p.muted).firstOrNull?.track;
          final localVideo = _room.localParticipant?.videoTrackPublications
              .where((p) => !p.muted)
              .firstOrNull
              ?.track;
          final status =
              _error ??
              (_connecting
                  ? 'Connecting…'
                  : !online
                  ? (_connected && _room.connectionState == livekit.ConnectionState.disconnected
                        ? 'Call disconnected'
                        : 'Reconnecting…')
                  : remote == null
                  ? 'Waiting for your coaching contact'
                  : 'Connected');
          return Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (remoteVideo != null)
                      livekit.VideoTrackRenderer(remoteVideo)
                    else
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 42,
                                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                                foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
                                child: Icon(
                                  widget.grant['video'] == true
                                      ? Icons.videocam_outlined
                                      : Icons.call_outlined,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 22),
                              Text(
                                widget.peer,
                                style: connectTitle(context, 38),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                status,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: online ? context.gc.accent : null),
                              ),
                              if (!_connecting &&
                                  !_ending &&
                                  _room.connectionState == livekit.ConnectionState.disconnected)
                                TextButton(
                                  onPressed: () => _join(retry: true),
                                  child: const Text('Reconnect'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (localVideo != null)
                      PositionedDirectional(
                        end: 12,
                        bottom: 12,
                        width: 100,
                        height: 140,
                        child: livekit.VideoTrackRenderer(localVideo),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 8,
                  children: [
                    IconButton.filledTonal(
                      tooltip: _microphone ? 'Mute' : 'Unmute',
                      onPressed: online && !_changingDevice && !_ending
                          ? () => _toggle(microphone: true)
                          : null,
                      icon: Icon(_microphone ? Icons.mic : Icons.mic_off),
                    ),
                    if (widget.grant['video'] == true)
                      IconButton.filledTonal(
                        tooltip: _camera ? 'Turn off camera' : 'Turn on camera',
                        onPressed: online && !_changingDevice && !_ending
                            ? () => _toggle(microphone: false)
                            : null,
                        icon: Icon(_camera ? Icons.videocam : Icons.videocam_off),
                      ),
                    FilledButton.icon(
                      onPressed: _ending ? null : _leave,
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.errorContainer,
                        foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                      icon: const Icon(Icons.call_end),
                      label: const Text('Leave call'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

bool get connectCallingSupported =>
    kIsWeb || defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;
