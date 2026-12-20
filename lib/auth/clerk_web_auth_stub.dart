/// Stub implementation of Clerk web auth for non-web platforms.
///
/// This provides no-op implementations that are used when not running on web.
/// The real implementation is in `clerk_web_auth_web.dart` and is used
/// when `dart.library.js_interop` is available (i.e., on web).
library;

/// Base class for Clerk web auth implementations.
/// 
/// On web, this is extended by [ClerkWebAuth] from clerk_web_auth_web.dart.
/// On non-web platforms, this is the actual implementation used.
abstract class ClerkWebAuthBase {
  const ClerkWebAuthBase();

  bool get isInitialized => false;

  Future<void> startGoogleSignIn() async {
    throw UnsupportedError('Clerk web auth not available on this platform');
  }

  Future<bool> handleRedirectCallback() async => false;

  Future<String?> getSessionToken() async => null;

  Future<bool> hasActiveSession() async => false;

  Future<void> signOut() async {}

  void onSessionChange(void Function() callback) {}
}

/// On non-web platforms, ClerkWebAuthBase IS the stub implementation.
typedef ClerkWebAuth = ClerkWebAuthBase;

/// Gets the Clerk web auth singleton (stub).
Future<ClerkWebAuth> getClerkWebAuth(String publishableKey) async {
  return const _ClerkWebAuthBaseStub();
}

/// Private stub implementation for non-web platforms.
class _ClerkWebAuthBaseStub extends ClerkWebAuthBase {
  const _ClerkWebAuthBaseStub();
}

/// Resets the singleton (for testing).
void resetClerkWebAuthForTesting() {}

/// Checks if the current page has OAuth callback parameters (stub).
bool get hasOAuthCallbackParameters => false;