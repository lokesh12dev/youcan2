/// Web-specific implementation of Clerk JS SDK authentication adapter.
///
/// This file is only compiled when `dart.library.js_interop` is available (i.e., on web).
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'clerk_web_auth_stub.dart';

/// Pinned Clerk JS build used for the browser OAuth handshake.
///
/// The UMD bundle no longer exposes a stable `window.Clerk` global, so the
/// ES module build is loaded and its exported `Clerk` constructor is captured.
/// Pinning avoids a silently changed API on `@latest`.
const _clerkJsModuleUrl = 'https://cdn.jsdelivr.net/npm/@clerk/clerk-js@6.50.1/+esm';

/// Event dispatched once the Clerk ES module has been evaluated.
const _clerkModuleReadyEvent = 'youcan:clerk-module-ready';

/// Singleton instance of the Clerk web auth adapter.
ClerkWebAuth? _clerkWebAuthInstance;

/// Gets or creates the Clerk web auth singleton.
///
/// This should be called once during app startup on web.
Future<ClerkWebAuth> getClerkWebAuth(String publishableKey) async {
  if (_clerkWebAuthInstance != null) return _clerkWebAuthInstance!;
  _clerkWebAuthInstance = ClerkWebAuth._(publishableKey);
  await _clerkWebAuthInstance!._initialize();
  return _clerkWebAuthInstance!;
}

/// Resets the singleton (for testing).
void resetClerkWebAuthForTesting() {
  _clerkWebAuthInstance = null;
}

/// Web-specific Clerk authentication using the Clerk JS SDK.
///
/// This class bridges the Flutter/Dart Clerk Auth state with the Clerk JS SDK
/// to provide proper OAuth flows, session management, and reload persistence.
class ClerkWebAuth extends ClerkWebAuthBase {
  ClerkWebAuth._(this.publishableKey);

  final String publishableKey;
  bool _initialized = false;
  JSObject? _clerk;
  final _initCompleter = Completer<void>();

  /// Whether the Clerk JS SDK is initialized and ready.
  @override
  bool get isInitialized => _initialized;

  /// Initializes the Clerk JS SDK.
  Future<void> _initialize() async {
    if (_initialized) return;

    await _loadClerkJSSDK();
    await _waitForClerkModule();

    final clerkCtor = globalContext['Clerk'];
    if (clerkCtor == null || !clerkCtor.isA<JSFunction>()) {
      throw Exception('Clerk JS constructor not available');
    }

    // clerk-js v6: `new Clerk(publishableKey)` then `await clerk.load()`.
    _clerk = (clerkCtor as JSFunction)
        .callAsConstructorVarArgs<JSObject>([publishableKey.toJS]);

    final loadResult = _clerk!.callMethodVarArgs<JSAny?>('load'.toJS, const []);
    if (loadResult != null && loadResult.isA<JSPromise>()) {
      await (loadResult as JSPromise).toDart;
    }

    await _waitForClerkReady();

    _initialized = true;
    if (!_initCompleter.isCompleted) _initCompleter.complete();
  }

  /// Loads the Clerk JS SDK ES module and exposes its `Clerk` export.
  Future<void> _loadClerkJSSDK() async {
    final script = web.HTMLScriptElement()
      ..type = 'module'
      ..text = 'import { Clerk } from \'$_clerkJsModuleUrl\';'
          ' window.Clerk = Clerk;'
          ' window.dispatchEvent(new Event(\'$_clerkModuleReadyEvent\'));';

    final completer = Completer<void>();
    web.window.addEventListener(
      _clerkModuleReadyEvent,
      ((web.Event _) {
        if (!completer.isCompleted) completer.complete();
      }).toJS,
    );
    // The module may already have been evaluated by an earlier attempt.
    if (globalContext['Clerk'] != null) {
      if (!completer.isCompleted) completer.complete();
    }
    web.document.head?.append(script);
    await completer.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () => throw Exception('Timed out loading Clerk JS SDK'),
    );
  }

  /// Waits for the Clerk global to be available.
  Future<void> _waitForClerkModule() async {
    for (var i = 0; i < 200; i++) {
      final clerk = globalContext['Clerk'];
      if (clerk != null && clerk.isA<JSFunction>()) return;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    throw Exception('Clerk JS SDK not loaded');
  }

  /// Waits for Clerk to be ready (loaded and initialized).
  Future<void> _waitForClerkReady() async {
    for (var i = 0; i < 100; i++) {
      final loaded = _clerk?['loaded'];
      if (loaded != null && loaded.dartify() == true) return;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    throw Exception('Clerk JS SDK not ready');
  }

  /// Starts a Google OAuth sign-in using Clerk JS SDK's redirect flow.
  ///
  /// `SignIn.authenticateWithRedirect` creates the sign-in attempt and
  /// navigates the browser to Google; Clerk then redirects back to this page
  /// where [handleRedirectCallback] completes the session.
  @override
  Future<void> startGoogleSignIn() async {
    await _initCompleter.future;

    final client = _clerk?['client'];
    if (client == null || !client.isA<JSObject>()) {
      throw Exception('Clerk client not available');
    }
    final signIn = (client as JSObject)['signIn'];
    if (signIn == null || !signIn.isA<JSObject>()) {
      throw Exception('Clerk sign-in not available');
    }

    final href = web.window.location.href;
    final params = <String, String>{
      'strategy': 'oauth_google',
      'redirectUrl': href,
      'redirectUrlComplete': href,
    };

    final result = (signIn as JSObject).callMethodVarArgs<JSAny?>(
      'authenticateWithRedirect'.toJS,
      [params.jsify()!],
    );
    // The call navigates away for OAuth; only await if a promise is returned.
    if (result != null && result.isA<JSPromise>()) {
      await (result as JSPromise).toDart;
    }
  }

  /// Handles the OAuth redirect callback using Clerk JS SDK.
  ///
  /// This should be called on page load to process any OAuth callback parameters.
  /// Returns true if a callback was processed.
  @override
  Future<bool> handleRedirectCallback() async {
    await _initCompleter.future;

    try {
      final result = _clerk!.callMethodVarArgs<JSAny?>(
        'handleRedirectCallback'.toJS,
        const [],
      );
      if (result != null && result.isA<JSPromise>()) {
        await (result as JSPromise).toDart;
        return true;
      }
      return result != null;
    } catch (_) {
      // No callback to process or error
      return false;
    }
  }

  /// Gets the current Clerk session token for API calls.
  @override
  Future<String?> getSessionToken() async {
    await _initCompleter.future;
    try {
      final session = _clerk?['session'];
      if (session != null && session.isA<JSObject>()) {
        final token = (session as JSObject)
            .callMethodVarArgs<JSAny?>('getToken'.toJS, const []);
        if (token != null && token.isA<JSPromise>()) {
          final value = await (token as JSPromise).toDart;
          if (value != null) return value.dartify() as String?;
        }
      }
    } catch (_) {
      // No session or error
    }
    return null;
  }

  /// Checks if there's an active Clerk session.
  @override
  Future<bool> hasActiveSession() async {
    await _initCompleter.future;
    try {
      final session = _clerk?['session'];
      return session != null && session.isA<JSObject>();
    } catch (_) {
      return false;
    }
  }

  /// Signs out the current user from Clerk JS SDK.
  @override
  Future<void> signOut() async {
    await _initCompleter.future;
    try {
      final result = _clerk!.callMethodVarArgs<JSAny?>('signOut'.toJS, const []);
      if (result != null && result.isA<JSPromise>()) {
        await (result as JSPromise).toDart;
      }
    } catch (_) {
      // Ignore errors
    }
  }

  /// Listens for session changes.
  @override
  void onSessionChange(void Function() callback) {
    _clerk?.callMethodVarArgs<JSAny?>(
      'addListener'.toJS,
      [((JSAny? _) => callback()).toJS],
    );
  }
}

/// Checks if the current page has OAuth callback parameters.
bool get hasOAuthCallbackParameters {
  final uri = Uri.base;
  return uri.queryParameters.containsKey('rotating_token_nonce') ||
      uri.queryParameters.containsKey('__clerk_handshake') ||
      uri.queryParameters.containsKey('__clerk_status');
}
