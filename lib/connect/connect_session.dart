import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'connect_api.dart';

List<Json> jsonRows(Object? value) => (value as List).cast<Json>();
int sequence(Object? value) => int.tryParse('$value') ?? 0;

class ConnectSession extends ChangeNotifier {
  ConnectSession(this.api);
  final ConnectApi api;
  final activity = StreamController<Json>.broadcast();

  Json? user;
  List<Json> conversations = [];
  List<Json> outgoing = [];
  bool loading = true;
  bool online = false;
  String? error;
  String? activeConversation;
  bool _closed = false;
  bool _prepared = false;
  bool _starting = false;
  bool _connecting = false;
  bool _flushing = false;
  bool _refreshing = false;
  bool _refreshAgain = false;
  int _failures = 0;
  int change = 0;
  Timer? _retry;
  Timer? _debounce;
  Timer? _recovery;
  WebSocketChannel? _socket;
  StreamSubscription<dynamic>? _subscription;
  Future<void> _storageWrites = Future.value();

  bool get trainer => user?['trainer'] == true;
  String get actor => user!['id'] as String;

  Future<void> start() async {
    if (_closed || _starting) return;
    _starting = true;
    try {
      if (!_prepared) {
        final cached = await api.storage.read('conversations');
        final queued = await api.storage.read('outbox');
        final profile = await api.storage.read('profile');
        if (_closed) return;
        if (cached != null) conversations = jsonRows(jsonDecode(cached));
        if (queued != null) outgoing = jsonRows(jsonDecode(queued));
        if (profile != null) user = jsonDecode(profile) as Json;
        _prepared = true;
      }
      await refreshProfile();
      await refresh();
    } catch (failure) {
      if (!_closed) error = connectError(failure);
    } finally {
      loading = false;
      _starting = false;
      _emit();
      if (!_closed && _prepared) {
        unawaited(_connect());
        _recovery ??= Timer.periodic(const Duration(seconds: 20), (_) => _reconcile());
      }
    }
  }

  Future<void> refreshProfile() async {
    final value = await api.request('GET', '/me') as Json;
    if (_closed) return;
    user = value;
    await api.storage.write('profile', jsonEncode(value));
    _emit();
  }

  Future<void> refresh() async {
    if (_closed) return;
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    try {
      final result = jsonRows(await api.request('GET', '/conversations'));
      if (_closed) return;
      conversations = result;
      error = null;
      await api.storage.write('conversations', jsonEncode(result));
    } catch (failure) {
      if (_closed) return;
      error = connectError(failure);
      if (failure is ConnectException && failure.status == 401) {
        user = null;
        conversations = [];
      }
    } finally {
      _refreshing = false;
      change++;
      _emit();
      if (_refreshAgain) {
        _refreshAgain = false;
        unawaited(refresh());
      }
    }
  }

  Future<void> _connect() async {
    if (_closed || _connecting || _socket != null) return;
    _connecting = true;
    try {
      final channel = await api.socket();
      if (_closed) {
        unawaited(channel.sink.close());
        return;
      }
      _socket = channel;
      _subscription = channel.stream.listen(
        (event) {
          if (event == 'ready') {
            _failures = 0;
            online = true;
            _reconcile();
          } else if (event == 'changed') {
            _reconcile();
          } else if (event is String && event.startsWith('{') && !_closed) {
            activity.add(jsonDecode(event) as Json);
          }
        },
        onDone: _disconnected,
        onError: (Object _) => _disconnected(),
        cancelOnError: true,
      );
    } catch (_) {
      _disconnected();
    } finally {
      _connecting = false;
    }
  }

  void sendActivity(String room, String state) {
    if (online && !_closed) _socket?.sink.add(jsonEncode({'room': room, 'state': state}));
  }

  void _reconcile() {
    if (_closed) return;
    _debounce ??= Timer(const Duration(milliseconds: 150), () async {
      _debounce = null;
      if (_closed) return;
      if (user == null || trainer || user?['trainer_review'] == 'pending') {
        try {
          await refreshProfile();
        } catch (_) {
          /* Keep the retry state visible. */
        }
      }
      if (activeConversation == null) {
        await refresh();
      } else {
        change++;
        _emit();
      }
      await flush();
    });
  }

  void _disconnected() {
    online = false;
    _emit();
    _closeSocket();
    if (_closed) return;
    final delay = 1 << min(_failures++, 5);
    _retry ??= Timer(Duration(milliseconds: delay * 1000 + Random().nextInt(400)), () {
      _retry = null;
      unawaited(_connect());
    });
  }

  Future<void> queue(String conversation, Json input) async {
    final pending = <String, dynamic>{
      ...input,
      'clientId': operationId(),
      'conversation': conversation,
      'queued_at': DateTime.now().toUtc().toIso8601String(),
    };
    await _updateQueue((entries) => [...entries, pending]);
    unawaited(flush());
  }

  Future<void> remove(String id) =>
      _updateQueue((entries) => entries.where((entry) => entry['clientId'] != id).toList());

  Future<void> _updateQueue(List<Json> Function(List<Json>) update) {
    final write = _storageWrites.then((_) async {
      if (_closed) return;
      final updated = update(outgoing);
      await api.storage.write('outbox', jsonEncode(updated));
      if (_closed) return;
      outgoing = updated;
      _emit();
    });
    _storageWrites = write.catchError((Object _) {});
    return write;
  }

  Future<void> retry(String id) async {
    await _updateQueue(
      (entries) => [
        for (final entry in entries)
          if (entry['clientId'] == id) ({...entry}..remove('failure')) else entry,
      ],
    );
    await flush();
  }

  Future<void> flush() async {
    if (_flushing || _closed || user == null) return;
    _flushing = true;
    try {
      while (!_closed) {
        final pending = outgoing.where((entry) => entry['failure'] == null).firstOrNull;
        if (pending == null) return;
        final id = pending['clientId'] as String;
        final room = pending['conversation'] as String;
        try {
          await api.request(
            'POST',
            '/conversations/$room/messages',
            body: {
              for (final key in ['clientId', 'kind', 'body', 'replyTo', 'payload', 'attachmentId'])
                if (pending.containsKey(key)) key: pending[key],
            },
          );
          await remove(id);
          _reconcile();
        } catch (failure) {
          if (failure is! ConnectException || failure.retryable) return;
          await _updateQueue(
            (entries) => [
              for (final entry in entries)
                if (entry['clientId'] == id) {...entry, 'failure': failure.message} else entry,
            ],
          );
        }
      }
    } finally {
      _flushing = false;
    }
  }

  void _emit() {
    if (!_closed) notifyListeners();
  }

  void _closeSocket() {
    unawaited(_subscription?.cancel());
    unawaited(_socket?.sink.close());
    _subscription = null;
    _socket = null;
  }

  Future<void> clearPrivateData() async {
    stop();
    await _storageWrites;
    await api.storage.clear();
  }

  void stop() {
    _closed = true;
    _closeSocket();
    _retry?.cancel();
    _debounce?.cancel();
    _recovery?.cancel();
    api.close();
  }

  @override
  void dispose() {
    stop();
    unawaited(activity.close());
    super.dispose();
  }
}
