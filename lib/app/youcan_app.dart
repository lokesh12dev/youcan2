import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../auth/auth_style.dart';
import '../auth/youcan_auth.dart';
import '../connect/connect_push.dart';
import '../l10n/l10n.dart';
import '../screens/nutrition/skin_hub.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/keyboard_guard.dart';
import 'app_shell.dart';
import 'desktop.dart';

class YouCanApp extends StatefulWidget {
  const YouCanApp({super.key, this.authOverride});

  static const maxTextScale = 1.15;

  /// Test/embedding hook for the root gate. The production app leaves this
  /// null and the gate creates the single shared Clerk state itself.
  final YouCanClerkAuth? authOverride;

  @override
  State<YouCanApp> createState() => _YouCanAppState();
}

class _YouCanAppState extends State<YouCanApp> {
  var _look = (fit.themeMode, fit.locale, fit.themePref == 'amoled', fit.textSize, fit.calmMotion);
  final _navigator = GlobalKey<NavigatorState>();
  StreamSubscription<RemoteMessage>? _push;

  /// Whether the root gate has authorized the local UI. This only guards
  /// navigation; server resources keep their own authorization.
  bool _verified = false;
  String? _pendingRoute;
  final _gate = GlobalKey<AuthGateState>();
  Uri? _initialDeepLink;

  @override
  void initState() {
    super.initState();
    fit.addListener(_watch);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _push = watchConnectPush(_navigator, canOpen: () => _verified);
    });
  }

  @override
  void dispose() {
    fit.removeListener(_watch);
    unawaited(_push?.cancel());
    super.dispose();
  }

  void _watch() {
    final look = (fit.themeMode, fit.locale, fit.themePref == 'amoled', fit.textSize, fit.calmMotion);
    if (look != _look) setState(() => _look = look);
  }

  void _setAccess(bool value) {
    final wasVerified = _verified;
    _verified = value;
    if (!value) {
      if (!wasVerified) return;
      // Losing the session must also remove every route pushed on top of the
      // gate (Connect, Skin & Nutrition, dialogs, sheets), not just replace
      // the home screen underneath them.
      _pendingRoute = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigator.currentState?.popUntil((route) => route.isFirst);
      });
      return;
    }
    final route = _pendingRoute;
    if (route == null) return;
    _pendingRoute = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = _navigator.currentState;
      if (navigator == null) return;
      navigator.popUntil((route) => route.isFirst);
      try {
        unawaited(navigator.pushNamed<Object?>(route).then((_) {}, onError: (_) {}));
      } catch (_) {
        // Unknown destinations fall back to the home experience.
      }
    });
  }

  Route<dynamic> _rootRoute() => MaterialPageRoute<dynamic>(
    settings: const RouteSettings(name: '/'),
    builder: (_) => AuthGate(
      key: _gate,
      authOverride: widget.authOverride,
      initialDeepLink: _initialDeepLink,
      onAccessChanged: _setAccess,
      child: const AppShell(),
    ),
  );

  static Uri? _oauthLink(String? name) {
    final uri = name == null ? null : Uri.tryParse(name);
    if (uri == null || uri.scheme != 'youcan' || uri.host != 'auth-callback') return null;
    return uri;
  }

  Route<dynamic>? _route(RouteSettings settings) {
    if (_oauthLink(settings.name) case final link?) {
      unawaited(_gate.currentState?.handleDeepLink(link));
      return MaterialPageRoute<dynamic>(settings: settings, builder: (_) => const _CompletingSignInPage());
    }
    if (settings.name == SkinHub.routeName) {
      if (!_verified) {
        _pendingRoute = settings.name;
        return MaterialPageRoute<dynamic>(settings: settings, builder: (_) => const _SignInRequiredPage());
      }
      return MaterialPageRoute<dynamic>(settings: settings, builder: (_) => const SkinHub());
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
        navigatorKey: _navigator,
        title: 'YouCan',
        debugShowCheckedModeBanner: false,
        scrollBehavior: kIsWeb ? const _WebScroll() : null,
        theme: AppTheme.light,
        darkTheme: _look.$3 ? AppTheme.amoled : AppTheme.dark,
        themeMode: _look.$1,
        locale: _look.$2,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) {
          final media = MediaQuery.of(context);
          final system = media.textScaler.clamp(maxScaleFactor: YouCanApp.maxTextScale).scale(100) / 100;
          return MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(system * fit.textFactor),
              disableAnimations: media.disableAnimations || fit.calmMotion,
            ),
            child: kIsWeb ? _WebFrame(child: child!) : KeyboardGuard(child: _ButtonNavScrim(child: child!)),
          );
        },
        onGenerateInitialRoutes: (initialRoute) {
          if (_oauthLink(initialRoute) case final link?) {
            _initialDeepLink = link;
          } else if (initialRoute.isNotEmpty && initialRoute != '/') {
            _pendingRoute = initialRoute;
          }
          return [_rootRoute()];
        },
        onGenerateRoute: _route,
    );
  }
}

/// Brief bridge while an OAuth callback from the external browser is handed
/// to the shared Clerk state.
class _CompletingSignInPage extends StatefulWidget {
  const _CompletingSignInPage();

  @override
  State<_CompletingSignInPage> createState() => _CompletingSignInPageState();
}

class _CompletingSignInPageState extends State<_CompletingSignInPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

/// Shown when a protected destination is opened directly while signed out.
/// The requested destination is remembered by the app and resumed after
/// successful authentication.
class _SignInRequiredPage extends StatelessWidget {
  const _SignInRequiredPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const BackButton()),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 34, color: context.gc.accent),
                  const SizedBox(height: 18),
                  Text(t.signInToContinue, style: authTitle(context, 30), textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  Text(
                    t.signInRequiredBody,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.gc.textSecondary, height: 1.45),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                    child: Text(t.goToSignIn),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ButtonNavScrim extends StatelessWidget {
  const _ButtonNavScrim({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bar = MediaQuery.viewPaddingOf(context).bottom;
    final buttons = MediaQuery.systemGestureInsetsOf(context).left == 0;
    return Stack(
      children: [
        child,
        if (buttons && bar > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: bar,
            child: IgnorePointer(child: ColoredBox(color: context.gc.bg)),
          ),
      ],
    );
  }
}

class _WebScroll extends MaterialScrollBehavior {
  const _WebScroll();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

class _WebFrame extends StatelessWidget {
  const _WebFrame({required this.child});

  final Widget child;

  static const _column = 640.0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    if (size.width <= _column + 40 || DesktopScope.wideFor(size.width)) return child;
    return ColoredBox(
      color: context.gc.bg,
      child: Center(
        child: SizedBox(
          width: _column,
          child: MediaQuery(
            data: media.copyWith(size: Size(_column, size.height)),
            child: child,
          ),
        ),
      ),
    );
  }
}
