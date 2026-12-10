import 'dart:async';

import 'package:flutter/foundation.dart';

enum OAuthCallbackState {
  received,
  queued,
  processing,
  consumed,
  failed,
  retryable,
  cancelled,
  invalidatedByLogout,
}

typedef OAuthExchange = Future<OAuthCallbackState> Function(Uri uri, bool Function() isCurrent);

/// Serializes callback exchanges, independently of when auth initialization
/// finishes. Callback URLs are kept in memory only and never logged.
class OAuthCallbacks extends ChangeNotifier {
  final Map<Uri, OAuthCallbackState> _states = {};
  OAuthExchange? _exchange;
  Future<void>? _running;
  int _generation = 0;
  bool _accepting = true;
  bool _disposed = false;

  OAuthCallbackState? stateOf(Uri uri) => _states[uri];
  OAuthCallbackState? get latestState => _states.isEmpty ? null : _states.values.last;
  Future<void> retryLast() async {
    if (_states.isNotEmpty) await receive(_states.keys.last, retry: true);
  }

  bool get blocked => !_accepting;
  bool get processing => _running != null;

  void _set(Uri uri, OAuthCallbackState state) {
    _states[uri] = state;
    // Intentionally exclude URLs, nonces, identities and exception messages.
    debugPrint('YouCan OAuth: ${state.name}');
    if (!_disposed) notifyListeners();
  }

  Future<void> receive(Uri uri, {bool retry = false}) async {
    final previous = _states[uri];
    if (previous != null && !(retry && previous == OAuthCallbackState.retryable)) return;
    _set(uri, OAuthCallbackState.received);
    if (!_accepting) {
      _set(uri, OAuthCallbackState.invalidatedByLogout);
      return;
    }
    _set(uri, OAuthCallbackState.queued);
    await _drain();
  }

  Future<void> attach(OAuthExchange exchange) async {
    _exchange = exchange;
    await _drain();
  }

  Future<void> _drain() {
    if (_running case final running?) return running;
    if (_exchange == null || !_accepting || _disposed) return Future.value();
    final done = Completer<void>();
    _running = done.future;
    unawaited(() async {
      try {
        while (_accepting && !_disposed) {
          final uri = _states.entries.where((e) => e.value == OAuthCallbackState.queued).firstOrNull?.key;
          if (uri == null) break;
          final generation = _generation;
          bool current() => !_disposed && _accepting && generation == _generation;
          _set(uri, OAuthCallbackState.processing);
          try {
            final result = await _exchange!(uri, current);
            if (current()) _set(uri, result);
          } catch (_) {
            if (current()) _set(uri, OAuthCallbackState.failed);
          }
        }
      } finally {
        _running = null;
        done.complete();
      }
    }());
    return done.future;
  }

  /// Invalidate synchronously, then let an already-sent SDK request settle
  /// before signing out. Otherwise its response could restore the old client.
  Future<void> invalidate({bool logout = true}) async {
    _generation++;
    _accepting = false;
    for (final uri in _states.keys.toList()) {
      if (_states[uri] != OAuthCallbackState.consumed) {
        _set(uri, logout ? OAuthCallbackState.invalidatedByLogout : OAuthCallbackState.cancelled);
      }
    }
    if (!_disposed) notifyListeners();
    await _running;
  }

  void beginAttempt() {
    _accepting = true;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _accepting = false;
    super.dispose();
  }
}
