import 'package:flutter/foundation.dart';

import 'connect_api.dart';

/// Development-only identity for a loopback Connect server.
///
/// This exists so the real workspace can be exercised end-to-end against the
/// real Connect API and PostgreSQL without a Clerk sign-in. It is compiled in
/// only from explicit `--dart-define`s, is ignored in release builds, and is
/// ignored unless the Connect backend is a loopback address. Production
/// authorization is never bypassed: the local server still validates the JWT
/// it is given.
@immutable
class DevConnectIdentity {
  const DevConnectIdentity({required this.userId, required this.token});

  final String userId;
  final String token;
}

const String _devConnectJwt = String.fromEnvironment('YOUCAN_DEV_CONNECT_JWT');
const String _devConnectUser = String.fromEnvironment('YOUCAN_DEV_CONNECT_USER');

bool get _loopbackBackend {
  final host = Uri.tryParse(connectBackend)?.host ?? '';
  return host == '127.0.0.1' || host == 'localhost' || host == '::1';
}

/// The configured development identity, or null when absent or not allowed.
DevConnectIdentity? get devConnectIdentity {
  if (kReleaseMode) return null;
  if (_devConnectJwt.isEmpty || _devConnectUser.isEmpty) return null;
  if (!_loopbackBackend) return null;
  return DevConnectIdentity(userId: _devConnectUser, token: _devConnectJwt);
}
