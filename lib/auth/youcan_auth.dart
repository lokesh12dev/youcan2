import 'dart:async';
import 'dart:io';

import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:clerk_flutter/clerk_flutter.dart';
// The pinned beta SDK does not export its cache interface. A no-op cache keeps
// authentication independent of path_provider (which has no web support).
// ignore: implementation_imports
import 'package:clerk_flutter/src/utils/clerk_file_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../connect/connect_api.dart';
import '../services/local_store.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'auth_style.dart';
import 'auth_welcome.dart';
import 'clerk_web_auth.dart';
import 'dev_auth.dart';
import 'http_client.dart';
import 'oauth_callbacks.dart';
import 'session_validity.dart';

final _callbackOwners = Expando<OAuthCallbacks>();

/// Local development bypass for the Clerk gate.
///
/// Enabled only by `--dart-define=YOUCAN_DEV_BYPASS_AUTH=true`. Never pass
/// this define in a build that is distributed to users.
const bool youcanDevBypassAuth = bool.fromEnvironment('YOUCAN_DEV_BYPASS_AUTH');

void beginYouCanSignIn(ClerkAuthState auth) => _callbackOwners[auth]?.beginAttempt();

Future<void> cancelYouCanSignIn(ClerkAuthState auth) async {
  await _callbackOwners[auth]?.invalidate(logout: false);
  await auth.resetClient();
}

Future<void> signOutYouCan(ClerkAuthState auth) async {
  await _callbackOwners[auth]?.invalidate();
  await auth.signOut();
}

/// Whether this build has a usable Clerk configuration.
///
/// Authentication is mandatory whenever it is configured. A release build
/// without it refuses to enter the application instead of silently skipping
/// the gate; debug/test builds stay usable for local development.
bool get youcanAuthConfigured {
  if (!RegExp(r'^pk_(test|live)_[A-Za-z0-9+/=_-]+$').hasMatch(clerkPublishableKey)) return false;
  if (kReleaseMode && clerkPublishableKey.startsWith('pk_test_')) return false;
  return true;
}

class _NoopFileCache implements ClerkFileCache {
  const _NoopFileCache();

  @override
  Future<void> initialize() async {}

  @override
  void terminate() {}

  @override
  Stream<File> stream(Uri uri, {Duration ttl = ClerkFileCache.defaultTTL, Map<String, String>? headers}) =>
      const Stream.empty();
}

/// Browser-safe Clerk transport.
///
/// The pinned beta SDK still attaches a bearer client token on web, while the
/// browser also sends `Origin`; Clerk rejects that combination
/// (`origin_authorization_headers_conflict`). On web the session cookie is the
/// credential, so the authorization header is omitted and the browser client
/// is created with credentials enabled. Native builds keep the SDK's header.
class _YouCanHttpService implements clerk.HttpService {
  _YouCanHttpService() : _client = createAuthHttpClient();

  final http.Client _client;
  void Function(Uri, http.Response)? onResponse;

  Map<String, String> _headers(Map<String, String> headers) {
    if (!kIsWeb) return headers;
    return {
      for (final entry in headers.entries)
        if (entry.key.toLowerCase() != 'authorization') entry.key: entry.value,
    };
  }

  @override
  Future<void> initialize() async {}

  @override
  void terminate() => _client.close();

  @override
  Future<bool> ping(Uri uri, {required Duration timeout}) async {
    try {
      return (await _client.head(uri).timeout(timeout)).statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<http.Response> send(
    clerk.HttpMethod method,
    Uri uri, {
    Map<String, String>? headers,
    Map<String, dynamic>? params,
    String? body,
  }) async {
    final request = http.Request(method.toString(), uri);
    if (headers != null) request.headers.addAll(_headers(headers));
    if (params != null) request.bodyFields = params.map((key, value) => MapEntry(key, '$value'));
    if (body != null) request.body = body;
    final response = await http.Response.fromStream(await _client.send(request));
    onResponse?.call(uri, response);
    return response;
  }

  @override
  Future<http.Response> sendByteStream(
    clerk.HttpMethod method,
    Uri uri,
    http.ByteStream byteStream,
    int length,
    Map<String, String> headers,
  ) async {
    final request = http.MultipartRequest(method.toString(), uri)
      ..headers.addAll(_headers(headers))
      ..files.add(http.MultipartFile('file', byteStream, length));
    return http.Response.fromStream(await _client.send(request));
  }
}

/// The single application-wide Clerk identity.
///
/// Every signed-in surface (including Connect) consumes this scope; none of
/// them creates a second authentication state.
typedef YouCanClerkAuth = ClerkAuthState;

class YouCanAuthScope extends InheritedNotifier<ClerkAuthState> {
  const YouCanAuthScope({super.key, required ClerkAuthState auth, required super.child})
    : super(notifier: auth);

  static ClerkAuthState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<YouCanAuthScope>()?.notifier;

  static ClerkAuthState of(BuildContext context) {
    final auth = maybeOf(context);
    assert(
      auth != null,
      'YouCanAuthScope is missing. Authentication must be resolved at the application root.',
    );
    return auth!;
  }
}

/// Root authentication gate.
///
/// Owns the only [ClerkAuthState] instance in the application and decides
/// between the branded signed-out experience and the signed-in application.
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.child,
    this.onAccessChanged,
    this.authOverride,
    this.initialDeepLink,
    this.authFactory,
    this.devAuth,
  });

  final Widget child;

  /// Reports whether the signed-in application (or the documented offline
  /// fallback) may be shown. Used by the route guard, never as authorization
  /// for server resources.
  final ValueChanged<bool>? onAccessChanged;

  /// Optional pre-built Clerk state for tests and embedding hosts.
  ///
  /// The normal application never sets this: the gate creates and owns the one
  /// shared [ClerkAuthState]. An injected state is owned by its caller and is
  /// not terminated by the gate.
  final ClerkAuthState? authOverride;

  /// OAuth callback received before the gate was first built.
  final Uri? initialDeepLink;

  /// Async initialization seam; returned states are owned by the gate.
  @visibleForTesting
  final Future<ClerkAuthState> Function()? authFactory;

  /// Testing seam for the compile-time development sign-in switch.
  /// The application leaves this null and uses [youcanDevAuthEnabled].
  @visibleForTesting
  final bool? devAuth;

  @override
  State<AuthGate> createState() => AuthGateState();
}

class AuthGateState extends State<AuthGate> {
  ClerkAuthState? _auth;
  bool _loading = youcanAuthConfigured;
  bool _slow = false;
  bool _offline = false;
  bool _hasStoredSession = false;
  int _attempt = 0;
  Timer? _slowTimer;
  final _callbacks = OAuthCallbacks();
  bool _wasSignedIn = false;
  SessionValidity? _validity;
  bool _devSignedIn = false;

  bool get _devAuth => widget.devAuth ?? youcanDevAuthEnabled;

  @visibleForTesting
  OAuthCallbackState? callbackState(Uri uri) => _callbacks.stateOf(uri);

  /// The OAuth redirect used by native apps. It is registered by iOS and
  /// Android and must also be allowed in the Clerk instance's redirect URLs.
  static final nativeOAuthRedirect = Uri.parse('youcan://auth-callback');

  @override
  void initState() {
    super.initState();
    // Development builds can replace Clerk with a local credential screen.
    // Nothing Clerk-related is created in that mode.
    if (_devAuth) {
      _loading = false;
      _devSignedIn = restoreDevAuthSession();
      return;
    }
    _callbacks.addListener(_callbackChanged);
    if (widget.initialDeepLink case final uri?) unawaited(handleDeepLink(uri));
    if (youcanDevBypassAuth) return;
    if (widget.authOverride case final auth?) {
      unawaited(_attachAuth(auth));
      _loading = false;
    } else if (youcanAuthConfigured || widget.authFactory != null) {
      unawaited(_restore());
    }
  }

  void _callbackChanged() {
    if (_callbacks.blocked) widget.onAccessChanged?.call(false);
    if (mounted) setState(() {});
  }

  Future<void> _attachAuth(ClerkAuthState auth) async {
    _validity?.dispose();
    _auth?.removeListener(_authChanged);
    _auth = auth;
    _callbackOwners[auth] = _callbacks;
    _wasSignedIn = auth.isSignedIn;
    auth.addListener(_authChanged);
    _validity = SessionValidity(auth);
    if (auth.config.httpService case final _YouCanHttpService service) {
      service.onResponse = _validity!.observe;
    }
    await _callbacks.attach((uri, isCurrent) => _finishOAuth(auth, uri, isCurrent));
  }

  void _authChanged() {
    final signedIn = _auth?.isSignedIn == true;
    if (_wasSignedIn && !signedIn) unawaited(_callbacks.invalidate());
    _wasSignedIn = signedIn;
  }

  /// Completes an OAuth sign-in after the external browser returns through
  /// the app's custom URL scheme.
  Future<void> handleDeepLink(Uri uri, {bool retry = false}) => _callbacks.receive(uri, retry: retry);

  /// Parses the callback, then finishes the session the SDK may have created
  /// without activating it. Returning from Google must never leave a valid
  /// session sitting inactive (which looks like a redirect back to sign-in).
  Future<OAuthCallbackState> _finishOAuth(ClerkAuthState auth, Uri uri, bool Function() isCurrent) async {
    final native = uri.scheme == nativeOAuthRedirect.scheme && uri.host == nativeOAuthRedirect.host;
    final web = kIsWeb && uri.origin == Uri.base.origin;
    if (!native && !web) return OAuthCallbackState.failed;
    if (uri.queryParameters['error'] == 'access_denied') return OAuthCallbackState.cancelled;
    if (uri.queryParameters.containsKey('error')) return OAuthCallbackState.failed;
    final nonce = uri.queryParameters['rotating_token_nonce'];
    if (nonce == null || nonce.isEmpty) return OAuthCallbackState.failed;
    if (auth.isSignedIn) return OAuthCallbackState.consumed;
    // The beta parser returns true even when it did nothing. Require an
    // actual pending OAuth attempt before presenting the nonce to Clerk.
    final verification = auth.signIn?.verification;
    if (verification == null || !verification.strategy.isSSO) return OAuthCallbackState.failed;
    clerk.ClerkError? sdkError;
    final errors = auth.errorStream.listen((error) => sdkError = error);
    OAuthCallbackState failure() {
      const retryableCodes = {'socket_exception', 'too_many_requests'};
      return sdkError?.errors?.errors?.any((e) => retryableCodes.contains(e.code)) == true
          ? OAuthCallbackState.retryable
          : OAuthCallbackState.failed;
    }

    try {
      await auth.completeOAuthSignIn(token: nonce);
      // Clerk's error stream is asynchronous; a completed Future alone does
      // not mean the exchange succeeded.
      await Future<void>.value();
      if (!isCurrent()) return OAuthCallbackState.invalidatedByLogout;
      if (sdkError != null) return failure();
      await reconcileSession(auth, isCurrent: isCurrent);
      await Future<void>.value();
      if (sdkError != null) return failure();
      final created = auth.signIn?.createdSessionId ?? auth.signUp?.createdSessionId;
      if (created != null && auth.client.lastActiveSessionId != created) return OAuthCallbackState.failed;
      final verified =
          auth.signIn?.verification?.status.isVerified == true || auth.signUp?.isTransferable == true;
      return auth.isSignedIn || verified ? OAuthCallbackState.consumed : OAuthCallbackState.failed;
    } on TimeoutException {
      return OAuthCallbackState.retryable;
    } on http.ClientException {
      return OAuthCallbackState.retryable;
    } catch (_) {
      return OAuthCallbackState.failed;
    } finally {
      unawaited(errors.cancel());
    }
  }

  @visibleForTesting
  static Future<void> reconcileSession(ClerkAuthState auth, {bool Function()? isCurrent}) async {
    if (isCurrent?.call() == false) return;
    try {
      if (auth.signIn?.isTransferable == true || auth.signUp?.isTransferable == true) {
        await auth.transfer();
      }
      if (isCurrent?.call() == false) return;
      // Only the session created by this authentication attempt may be
      // activated. Falling back to a historical session could silently sign a
      // user back in after an explicit sign-out.
      final wanted = auth.signIn?.createdSessionId ?? auth.signUp?.createdSessionId;
      if (wanted == null) return;
      final sessions = auth.client.sessions;
      final session = sessions.where((item) => item.id == wanted).firstOrNull;
      if (session != null && auth.client.lastActiveSessionId != wanted) await auth.activate(session);
    } catch (_) {
      debugPrint('OAuth session completion failed.');
    }
    debugPrint(
      'OAuth completion: signedIn=${auth.isSignedIn} signIn=${auth.signIn?.status} signUp=${auth.signUp?.status}',
    );
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _validity?.dispose();
    _auth?.removeListener(_authChanged);
    if (_auth case final auth?) _callbackOwners[auth] = null;
    _callbacks.dispose();
    if (widget.authOverride == null) _auth?.terminate();
    super.dispose();
  }

  Future<void> _restore() async {
    final attempt = ++_attempt;
    setState(() {
      _loading = true;
      _slow = false;
    });
    _slowTimer?.cancel();
    _slowTimer = Timer(const Duration(seconds: 12), () {
      if (mounted && _loading) setState(() => _slow = true);
    });
    try {
      // Initialize Clerk JS SDK on web for proper OAuth and session persistence
      if (kIsWeb) {
        await getClerkWebAuth(clerkPublishableKey);
      }

      final auth =
          await (widget.authFactory?.call() ??
              ClerkAuthState.create(
                config: ClerkAuthConfig(
                  publishableKey: clerkPublishableKey,
                  persistor: SecureClerkPersistor(),
                  fileCache: const _NoopFileCache(),
                  httpService: _YouCanHttpService(),
                  // clerk-sdk-flutter#425: the 9.7 s periodic client refresh can race
                  // the rotating-token exchange and replace a signed-in client with a
                  // stale session-less one. Disabling the timer removes the race; the
                  // auth-operation responses still update the client and token polling
                  // keeps JWTs current. SessionValidity handles expiry and rejection.
                  clientRefreshPeriod: Duration.zero,
                  supportsHardwareSecurityKeys: false,
                  redirectionGenerator: kIsWeb
                      ? (context, strategy) => Uri.base
                      : (context, strategy) => AuthGateState.nativeOAuthRedirect,
                ),
              ));
      if (!mounted || attempt != _attempt) {
        auth.terminate();
        return;
      }
      await _attachAuth(auth);
      if (kIsWeb) await _completeWebRedirect(auth);
      _hasStoredSession = !kIsWeb && await _storedSessionExists();
      if (!mounted || attempt != _attempt) return;
    } catch (error) {
      debugPrint('YouCan session restore failed: $error');
      if (mounted && attempt == _attempt) {
        _hasStoredSession = !kIsWeb && await _storedSessionExists();
      }
    } finally {
      _slowTimer?.cancel();
      if (mounted && attempt == _attempt) {
        setState(() {
          _loading = false;
          _slow = false;
        });
      }
    }
  }

  Future<bool> _storedSessionExists() async {
    try {
      return await ConnectStorage('youcan.clerk.${Uri.encodeComponent(clerkPublishableKey)}').hasKeys();
    } catch (_) {
      return false;
    }
  }

  /// Web OAuth returns to this page with a Clerk handshake/token parameter.
  /// Uses Clerk JS SDK's handleRedirectCallback() for proper callback processing.
  Future<void> _completeWebRedirect(ClerkAuthState auth) async {
    final uri = Uri.base;
    final callback =
        uri.queryParameters.containsKey('rotating_token_nonce') ||
        uri.queryParameters.containsKey('__clerk_handshake') ||
        uri.queryParameters.containsKey('__clerk_status');
    if (!callback) return;

    // Use Clerk JS SDK to process the OAuth callback. It establishes the
    // session and the client cookie that the Dart SDK's credentialed web
    // requests authenticate with.
    final clerkWebAuth = await getClerkWebAuth(clerkPublishableKey);
    final handled = await clerkWebAuth.handleRedirectCallback();

    // Pull the now-authenticated client into the Dart SDK so the gate can
    // observe the signed-in user without a second browser handshake.
    if (handled && !auth.isSignedIn) {
      await auth.refreshClient();
      await auth.transfer();
    }
  }

  Future<void> _resetCredentials() async {
    try {
      await ConnectStorage('youcan.clerk.${Uri.encodeComponent(clerkPublishableKey)}').clear();
    } catch (_) {}
    await _restore();
  }

  @override
  Widget build(BuildContext context) {
    // Dev bypass: no Clerk session, no login screen. Local features work;
    // anything that needs a Clerk identity (Connect, coaching) stays locked.
    if (youcanDevBypassAuth) {
      widget.onAccessChanged?.call(true);
      return widget.child;
    }
    // Dev credentials: a local sign-in screen replaces Clerk entirely.
    if (_devAuth) {
      if (_devSignedIn) {
        widget.onAccessChanged?.call(true);
        return KeyedSubtree(key: const ValueKey('dev-auth-app'), child: widget.child);
      }
      widget.onAccessChanged?.call(false);
      return DevAuthScreen(
        onSignedIn: () {
          if (mounted) setState(() => _devSignedIn = true);
        },
      );
    }
    final auth = _auth;
    if (auth != null) {
      return ClerkAuth(
        authState: auth,
        child: ClerkErrorListener(
          child: ClerkAuthBuilder(
            signedInBuilder: (context, auth) => _callbacks.blocked || _callbacks.processing
                ? const _RestoringScreen(slow: false, onRetry: null)
                : _SignedInGate(
                    key: ValueKey('signed-in-${auth.user!.id}'),
                    auth: auth,
                    onAccessChanged: widget.onAccessChanged,
                    child: widget.child,
                  ),
            signedOutBuilder: (context, auth) {
              widget.onAccessChanged?.call(false);
              return YouCanAuthScope(
                auth: auth,
                child: AuthWelcomeScreen(
                  auth: auth,
                  callbackState: _callbacks.latestState,
                  onRetryCallback: _callbacks.retryLast,
                ),
              );
            },
          ),
        ),
      );
    }
    if (!youcanAuthConfigured) {
      // Owner decision (V19): a build with NO Clerk key at all is a
      // local-only app and runs its local surfaces even in release. A key
      // that is present but invalid (malformed, or a test key in release)
      // still refuses, so a typo can never silently drop authentication.
      if (clerkPublishableKey.isEmpty) {
        widget.onAccessChanged?.call(true);
        return widget.child;
      }
      return const _AuthConfigurationScreen();
    }
    if (_offline) {
      widget.onAccessChanged?.call(true);
      return widget.child;
    }
    if (_loading) {
      return _RestoringScreen(slow: _slow, onRetry: _restore);
    }
    return _AuthFailureScreen(
      canGoOffline: _hasStoredSession && Store.instance.hasSavedState,
      onRetry: _restore,
      onReset: _resetCredentials,
      onOffline: () => setState(() => _offline = true),
    );
  }
}

enum LocalOwnerDecision { ready, adopt, blocked }

/// Decides who may see the fitness records stored on this device.
///
/// Unowned historical data is never attached to an account without explicit
/// confirmation, and data bound to one account is never shown to another.
LocalOwnerDecision localOwnerDecision({
  required String? owner,
  required String accountId,
  required bool hasData,
}) {
  if (owner == null) return hasData ? LocalOwnerDecision.adopt : LocalOwnerDecision.ready;
  return owner == accountId ? LocalOwnerDecision.ready : LocalOwnerDecision.blocked;
}

/// Signed-in routing: the local record owner must be resolved before any
/// fitness or account data is rendered.
class _SignedInGate extends StatefulWidget {
  const _SignedInGate({super.key, required this.auth, required this.child, this.onAccessChanged});

  final ClerkAuthState auth;
  final Widget child;
  final ValueChanged<bool>? onAccessChanged;

  @override
  State<_SignedInGate> createState() => _SignedInGateState();
}

class _SignedInGateState extends State<_SignedInGate> {
  var _decision = LocalOwnerDecision.ready;
  bool _resolved = false;
  bool _busy = false;

  String get _accountId => widget.auth.user!.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolve());
  }

  Future<void> _resolve() async {
    final hasData = Store.instance.hasSavedState || fit.hasLocalProgress;
    final decision = localOwnerDecision(owner: fit.ownerAccountId, accountId: _accountId, hasData: hasData);
    if (mounted) {
      setState(() {
        _decision = decision;
        _resolved = true;
      });
    }
  }

  void _adopt() {
    fit.bindLocalOwner(_accountId);
    setState(() => _decision = LocalOwnerDecision.ready);
  }

  Future<void> _eraseAndContinue() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Erase local fitness data?'),
        content: const Text(
          'Workouts, nutrition history, saved recipes and settings stored on this device will be permanently removed. '
          'This cannot be undone. Your coaching account is not deleted.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep data')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Erase and continue'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    fit.resetAllData();
    fit.bindLocalOwner(_accountId);
    if (mounted) {
      setState(() {
        _busy = false;
        _decision = LocalOwnerDecision.ready;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_resolved) {
      widget.onAccessChanged?.call(false);
      return const _AuthScaffold(child: Center(child: CircularProgressIndicator()));
    }
    switch (_decision) {
      case LocalOwnerDecision.ready:
        widget.onAccessChanged?.call(true);
        return YouCanAuthScope(
          auth: widget.auth,
          child: KeyedSubtree(key: const ValueKey('auth-signed-in-app'), child: widget.child),
        );
      case LocalOwnerDecision.adopt:
        widget.onAccessChanged?.call(false);
        return _AuthScaffold(
          child: _OwnerAdoptPanel(
            accountLabel: _accountLabel,
            onAdopt: _adopt,
            onSignOut: () => signOutYouCan(widget.auth),
          ),
        );
      case LocalOwnerDecision.blocked:
        widget.onAccessChanged?.call(false);
        return _AuthScaffold(
          child: _OwnerBlockedPanel(
            accountLabel: _accountLabel,
            busy: _busy,
            onSignOut: () => signOutYouCan(widget.auth),
            onErase: _eraseAndContinue,
          ),
        );
    }
  }

  String get _accountLabel {
    final user = widget.auth.user;
    if (user == null) return 'this account';
    final email = user.emailAddresses?.where((item) => item.id == user.primaryEmailAddressId).firstOrNull;
    if (email != null) return email.emailAddress;
    final phone = user.phoneNumbers?.where((item) => item.id == user.primaryPhoneNumberId).firstOrNull;
    if (phone != null) return phone.phoneNumber;
    return user.username ?? 'this account';
  }
}

class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: child),
        ),
      ),
    ),
  );
}

class _OwnerAdoptPanel extends StatelessWidget {
  const _OwnerAdoptPanel({required this.accountLabel, required this.onAdopt, required this.onSignOut});

  final String accountLabel;
  final VoidCallback onAdopt;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(PhosphorIconsRegular.archiveTray, size: 34, color: gc.accent),
        const SizedBox(height: 20),
        Text('Keep your local progress?', style: authTitle(context, 34)),
        const SizedBox(height: 12),
        Text(
          'This device already has workouts, nutrition records or settings saved before sign-in. '
          'They are not uploaded automatically. Do you want them associated with $accountLabel?',
          style: AppTheme.f(15, color: gc.textSecondary, height: 1.45),
        ),
        const SizedBox(height: 26),
        FilledButton(
          key: const ValueKey('owner-adopt'),
          onPressed: onAdopt,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: const Text('This is my data · Keep it'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: onSignOut,
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: const Text('Not my data · Sign out'),
        ),
      ],
    );
  }
}

class _OwnerBlockedPanel extends StatelessWidget {
  const _OwnerBlockedPanel({
    required this.accountLabel,
    required this.busy,
    required this.onSignOut,
    required this.onErase,
  });

  final String accountLabel;
  final bool busy;
  final VoidCallback onSignOut;
  final VoidCallback onErase;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.lock_outline_rounded, size: 34, color: gc.accent),
        const SizedBox(height: 20),
        Text('Local data belongs to another account', style: authTitle(context, 30)),
        const SizedBox(height: 12),
        Text(
          'The fitness records saved on this device are bound to a different YouCan account, '
          'so they are hidden from $accountLabel.',
          style: AppTheme.f(15, color: gc.textSecondary, height: 1.45),
        ),
        const SizedBox(height: 26),
        FilledButton(
          onPressed: busy ? null : onErase,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: busy
              ? const SizedBox.square(dimension: 19, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Erase local data and continue'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: busy ? null : onSignOut,
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: const Text('Sign out'),
        ),
      ],
    );
  }
}

class _RestoringScreen extends StatelessWidget {
  const _RestoringScreen({required this.slow, required this.onRetry});

  final bool slow;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return _AuthScaffold(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [gc.accent, gc.brass]),
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.center,
            child: Text(
              'Y',
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: gc.bg),
            ),
          ),
          const SizedBox(height: 28),
          Text('YouCan', style: authTitle(context, 32)),
          const SizedBox(height: 24),
          SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: gc.accent)),
          const SizedBox(height: 16),
          Text(
            slow ? 'This is taking longer than expected.' : 'Restoring your secure session…',
            style: AppTheme.f(14, color: gc.textSecondary),
            textAlign: TextAlign.center,
          ),
          if (slow) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ],
      ),
    );
  }
}

class _AuthFailureScreen extends StatelessWidget {
  const _AuthFailureScreen({
    required this.canGoOffline,
    required this.onRetry,
    required this.onReset,
    required this.onOffline,
  });

  final bool canGoOffline;
  final VoidCallback onRetry;
  final VoidCallback onReset;
  final VoidCallback onOffline;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return _AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cloud_off_rounded, size: 34, color: gc.accent),
          const SizedBox(height: 20),
          Text('Couldn’t verify your account', style: authTitle(context, 32)),
          const SizedBox(height: 12),
          Text(
            'Check your connection and try again. You are not signed in.',
            style: AppTheme.f(15, color: gc.textSecondary, height: 1.45),
          ),
          const SizedBox(height: 26),
          FilledButton(
            key: const ValueKey('auth-retry'),
            onPressed: onRetry,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: const Text('Try again'),
          ),
          if (canGoOffline) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              key: const ValueKey('auth-offline'),
              onPressed: onOffline,
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: const Text('Continue offline with local workouts'),
            ),
            const SizedBox(height: 8),
            Text(
              'Coaching, messages and trainer tools stay locked until your session is verified.',
              style: AppTheme.f(12, color: gc.textTertiary),
            ),
          ],
          const SizedBox(height: 14),
          TextButton(onPressed: onReset, child: const Text('Use another account')),
        ],
      ),
    );
  }
}

class _AuthConfigurationScreen extends StatelessWidget {
  const _AuthConfigurationScreen();

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return _AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.settings_suggest_outlined, size: 34, color: gc.accent),
          const SizedBox(height: 20),
          Text('Sign-in is not configured', style: authTitle(context, 32)),
          const SizedBox(height: 12),
          Text(
            'This release requires a YouCan account, but no Clerk publishable key was provided at build time. '
            'Rebuild with CLERK_PUBLISHABLE_KEY set to the production instance key.',
            style: AppTheme.f(15, color: gc.textSecondary, height: 1.45),
          ),
        ],
      ),
    );
  }
}
