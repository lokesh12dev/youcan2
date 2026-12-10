import 'dart:async';
import 'dart:convert';

import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:http/http.dart' as http;

/// The beta SDK renews JWTs without updating its Client on token rejection.
/// Keep the root gate honest without restarting the racing client-refresh timer.
class SessionValidity {
  SessionValidity(this.auth) {
    auth.addListener(_changed);
    _changed();
  }

  final ClerkAuthState auth;
  Timer? _expiry;

  void _changed() {
    _expiry?.cancel();
    final session = auth.session;
    if (session == null) return;
    final remaining = session.expireAt.difference(DateTime.now());
    if (!session.isActive || remaining <= Duration.zero) {
      // Do not notify recursively from the SDK's listener traversal.
      scheduleMicrotask(() => _invalidate(session.id));
    } else {
      _expiry = Timer(remaining, () => _invalidate(session.id));
    }
  }

  bool _disposed = false;

  void _invalidate(String sessionId) {
    if (_disposed || auth.session?.id != sessionId) return;
    auth.client = clerk.Client.empty;
    auth.update();
  }

  void observe(Uri uri, http.Response response) {
    final parts = uri.pathSegments;
    final index = parts.indexOf('sessions');
    if (index < 0 || parts.length <= index + 2 || parts[index + 2] != 'tokens') return;
    final sessionId = parts[index + 1];
    // A temporary outage must not log the user out. A definitive token
    // rejection only invalidates the session that made that request.
    if (response.statusCode == 401) {
      _invalidate(sessionId);
      return;
    }
    if (response.statusCode < 400) return;
    try {
      final body = jsonDecode(response.body);
      if (body is! Map || body['errors'] is! List) return;
      const terminalCodes = {'session_not_found', 'session_expired', 'session_revoked', 'session_ended'};
      if ((body['errors'] as List).whereType<Map>().any((e) => terminalCodes.contains(e['code']))) {
        _invalidate(sessionId);
      }
    } on FormatException {
      // Non-JSON proxy failures are not proof of revocation.
    }
  }

  void dispose() {
    _disposed = true;
    _expiry?.cancel();
    auth.removeListener(_changed);
  }
}
