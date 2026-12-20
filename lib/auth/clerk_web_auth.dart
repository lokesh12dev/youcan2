/// Clerk JS SDK web authentication adapter.
///
/// This provides a proper Clerk JavaScript integration for web OAuth flows,
/// replacing the legacy full-page redirect approach. It uses the Clerk JS SDK's
/// `SignIn.sso()` and `Clerk.handleRedirectCallback()` methods for supported
/// authentication that works with `dev_browser_unauthenticated` and provides
/// session persistence across page reloads.
library;

export 'clerk_web_auth_stub.dart' if (dart.library.js_interop) 'clerk_web_auth_web.dart';