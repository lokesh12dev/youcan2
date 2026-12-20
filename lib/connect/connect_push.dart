import 'dart:async';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'connect_api.dart';
import 'connect_entry.dart';

const _project = String.fromEnvironment('YOUCAN_FCM_PROJECT_ID');
const _sender = String.fromEnvironment('YOUCAN_FCM_SENDER_ID');
const _apiKey = String.fromEnvironment('YOUCAN_FCM_API_KEY');
const _iosApp = String.fromEnvironment('YOUCAN_FCM_IOS_APP_ID');
const _androidApp = String.fromEnvironment('YOUCAN_FCM_ANDROID_APP_ID');

bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
bool get connectPushConfigured =>
    !kIsWeb &&
    connectBackend.isNotEmpty &&
    clerkPublishableKey.isNotEmpty &&
    _project.isNotEmpty &&
    _sender.isNotEmpty &&
    _apiKey.isNotEmpty &&
    (_ios ? _iosApp.isNotEmpty : defaultTargetPlatform == TargetPlatform.android && _androidApp.isNotEmpty);

Future<FirebaseMessaging>? _messaging;

Future<FirebaseMessaging> _initialize() async {
  try {
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: _apiKey,
        appId: _ios ? _iosApp : _androidApp,
        messagingSenderId: _sender,
        projectId: _project,
        iosBundleId: _ios ? 'com.youcan.app' : null,
      ),
    );
    return FirebaseMessaging.instance;
  } catch (_) {
    _messaging = null;
    rethrow;
  }
}

class ConnectPush {
  ConnectPush(this.api);

  final ConnectApi api;
  StreamSubscription<String>? _refresh;
  Future<void> _pending = Future.value();
  bool enabled = false;
  bool _disposed = false;

  Future<bool> start() async {
    if (!connectPushConfigured) return false;
    final result = await api.request('GET', '/push') as Json;
    if (_disposed) return false;
    if (result['available'] != true) return false;
    if (await api.storage.read('push_installation') != null) {
      enabled = true;
      try {
        final messaging = await (_messaging ??= _initialize());
        final token = await _token(messaging);
        if (!_disposed) await _register(messaging, token);
      } catch (_) {
        // Keep the saved opt-in visible so it can be removed when service is available.
      }
    }
    return !_disposed;
  }

  Future<String> _token(FirebaseMessaging messaging) async {
    await messaging.setAutoInitEnabled(true);
    for (var attempt = 0; _ios && attempt < 10 && await messaging.getAPNSToken() == null; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (_ios && await messaging.getAPNSToken() == null) {
      throw const ConnectException('Apple hasn’t registered this device yet. Try again shortly.');
    }
    // This server uses FCM HTTP v1 registration tokens rather than installation IDs.
    // ignore: deprecated_member_use
    return await messaging.getToken() ??
        (throw const ConnectException('This device could not register for notifications.'));
  }

  Future<void> _register(FirebaseMessaging messaging, String token) async {
    final installation = await api.storage.read('push_installation') ?? operationId();
    if (_disposed) return;
    await api.storage.write('push_installation', installation);
    await api.request('PUT', '/push/$installation', body: {'token': token});
    enabled = true;
    await _refresh?.cancel();
    if (_disposed) return;
    // ignore: deprecated_member_use
    _refresh = messaging.onTokenRefresh.listen((token) {
      if (_disposed || !enabled) return;
      _pending = _pending
          .then((_) async {
            if (!_disposed && enabled) {
              await api.request('PUT', '/push/$installation', body: {'token': token});
            }
          })
          .catchError((Object _) {});
    });
  }

  Future<void> enable() async {
    final messaging = await (_messaging ??= _initialize());
    final settings = await messaging.requestPermission(alert: true, badge: false, sound: true);
    if (settings.authorizationStatus != AuthorizationStatus.authorized &&
        settings.authorizationStatus != AuthorizationStatus.provisional) {
      throw const ConnectException('Allow YouCan notifications in device settings first.');
    }
    try {
      await _register(messaging, await _token(messaging));
    } catch (_) {
      await messaging.setAutoInitEnabled(false);
      rethrow;
    }
  }

  Future<void> disable() async {
    final installation = await api.storage.read('push_installation');
    if (installation == null) return;
    enabled = false;
    await _refresh?.cancel();
    await _pending;
    try {
      await api.request('DELETE', '/push/$installation');
      await api.storage.delete('push_installation');
      final messaging = await _messaging;
      await messaging?.setAutoInitEnabled(false);
    } catch (_) {
      enabled = true;
      rethrow;
    }
  }

  void dispose() {
    _disposed = true;
    unawaited(_refresh?.cancel());
  }
}

/// Detaches this device's notification registration for [auth]'s account
/// before a sign-out that does not go through the Connect workspace.
///
/// Sign-out still proceeds if the server cannot be reached; the device token
/// is re-registered on the next explicit notification opt-in.
Future<void> detachPushForAccount(ClerkAuthState auth) async {
  final user = auth.user;
  if (!connectPushConfigured || user == null) return;
  final storage = ConnectStorage('youcan.connect.${Uri.encodeComponent(connectBackend)}.${user.id}');
  final installation = await storage.read('push_installation');
  if (installation == null) return;
  final api = ConnectApi(() async => (await auth.sessionToken()).jwt, storage);
  try {
    await api.request('DELETE', '/push/$installation');
    await storage.delete('push_installation');
    final messaging = await _messaging;
    await messaging?.setAutoInitEnabled(false);
  } catch (_) {
    // Never block sign-out on notification cleanup.
  } finally {
    api.close();
  }
}

StreamSubscription<RemoteMessage>? watchConnectPush(GlobalKey<NavigatorState> navigator, {bool Function()? canOpen}) {
  if (!connectPushConfigured) return null;
  void open(RemoteMessage message) {
    if (message.data['type'] != 'youcan_connect') return;
    if (canOpen != null && !canOpen()) return;
    final context = navigator.currentContext;
    if (context != null) unawaited(openConnect(context));
  }

  unawaited(() async {
    try {
      final messaging = await (_messaging ??= _initialize());
      final initial = await messaging.getInitialMessage();
      if (initial != null) open(initial);
    } catch (_) {
      // A failed push setup does not affect the offline application or coaching.
    }
  }());
  return FirebaseMessaging.onMessageOpenedApp.listen(open);
}
