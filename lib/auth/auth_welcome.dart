import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'auth_code_screen.dart';
import 'auth_style.dart';
import 'web_redirect.dart';
import 'youcan_auth.dart';
import 'oauth_callbacks.dart';

/// The signed-out, first-install experience.
///
/// Social providers are only offered when the Clerk instance actually has
/// them enabled; taps run the SDK's real OAuth flow, never a placeholder.
class AuthWelcomeScreen extends StatefulWidget {
  const AuthWelcomeScreen({super.key, required this.auth, this.callbackState, this.onRetryCallback});

  final ClerkAuthState auth;
  final OAuthCallbackState? callbackState;
  final VoidCallback? onRetryCallback;

  @override
  State<AuthWelcomeScreen> createState() => _AuthWelcomeScreenState();
}

class _AuthWelcomeScreenState extends State<AuthWelcomeScreen> {
  clerk.Strategy? _busy;
  String? _error;
  YouCanAuthIntent? _intent;
  YouCanAuthChannel? _channel;
  bool _trainer = false;

  ClerkAuthState get _auth => widget.auth;

  Widget _callbackNotice() {
    final message = switch (widget.callbackState) {
      OAuthCallbackState.failed => 'This sign-in link could not be completed. Start over to try again.',
      OAuthCallbackState.retryable => 'The sign-in service could not be reached. You can retry this link.',
      OAuthCallbackState.cancelled => 'Sign-in was cancelled.',
      _ => null,
    };
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(message, style: AppTheme.f(14, color: context.gc.textSecondary)),
          if (widget.callbackState == OAuthCallbackState.retryable)
            TextButton(onPressed: widget.onRetryCallback, child: const Text('Retry sign-in link')),
        ],
      ),
    );
  }

  clerk.SocialConnection? _connection(clerk.Strategy strategy) {
    if (_auth.isNotAvailable) return null;
    return _auth.env.socialConnections
        .where((connection) => connection.strategy == strategy && connection.isEnabled)
        .firstOrNull;
  }

  bool get _applePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS);
  bool get _appleVisible => (_applePlatform || kIsWeb);

  Future<void> _social(clerk.Strategy strategy) async {
    if (_busy != null) return;
    beginYouCanSignIn(_auth);
    setState(() {
      _busy = strategy;
      _error = null;
    });
    await _auth.safelyCall(
      context,
      () async {
        if (kIsWeb) {
          await _auth.oauthSignIn(strategy: strategy, redirect: Uri.base);
          final url = _auth.signIn?.firstFactorVerification?.externalVerificationRedirectUrl;
          if (url == null) {
            throw clerk.ClerkError.clientAppError(
              message: 'The sign-in provider did not return a destination. Try again.',
            );
          }
          redirectTo(url);
          return;
        }
        await _auth.ssoSignIn(context, strategy, launchMode: LaunchMode.externalApplication);
      },
      onError: (error) {
        if (mounted) setState(() => _error = error.message);
      },
    );
    if (mounted) setState(() => _busy = null);
  }

  void _open(YouCanAuthIntent intent, {YouCanAuthChannel? channel, bool trainer = false}) {
    beginYouCanSignIn(_auth);
    setState(() {
      _intent = intent;
      _channel = channel;
      _trainer = trainer;
      _error = null;
    });
  }

  void _back() => setState(() {
    _intent = null;
    _channel = null;
    _trainer = false;
  });

  @override
  Widget build(BuildContext context) {
    final flow = _intent;
    final pending = !_auth.isSignedIn && (_auth.signIn != null || _auth.signUp != null);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: flow == null
          ? (pending ? _pending(context) : _welcome(context))
          : YouCanAuthScreen(
              key: ValueKey((flow, _channel, _trainer)),
              auth: _auth,
              intent: flow,
              trainer: _trainer,
              initialChannel: _channel,
              onBack: _back,
              legal: const Padding(padding: EdgeInsets.only(top: 26), child: AuthLegalLinks()),
            ),
    );
  }

  /// OAuth returned but the account still needs a step (for example a new
  /// sign-up that must collect required fields). Never bounce silently to the
  /// welcome buttons as if nothing happened.
  Widget _pending(BuildContext context) {
    final gc = context.gc;
    return Scaffold(
      key: const ValueKey('auth-pending'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.verified_user_outlined, size: 32, color: gc.accent),
                  const SizedBox(height: 16),
                  Text('Finish signing in', style: authTitle(context, 32)),
                  const SizedBox(height: 8),
                  Text(
                    'Continue your sign-in or complete any remaining account details.',
                    style: AppTheme.f(14.5, color: gc.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  _callbackNotice(),
                  const ClerkAuthentication(),
                  TextButton(onPressed: () => cancelYouCanSignIn(_auth), child: const Text('Start over')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _welcome(BuildContext context) {
    final google = _connection(clerk.Strategy.oauthGoogle);
    final apple = _connection(clerk.Strategy.oauthApple);
    final phone = !_auth.isNotAvailable && _auth.env.supportsPhoneCode;
    final email = !_auth.isNotAvailable && _auth.env.supportsEmailCode;
    final card = _authCard(context, google: google, apple: apple, phone: phone, email: email);
    return Scaffold(
      key: const ValueKey('auth-welcome'),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const _WelcomeBackdrop(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 900;
                if (!wide) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [_brandPanel(context, compact: true), const SizedBox(height: 16), card],
                        ),
                      ),
                    ),
                  );
                }
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(40),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: _brandPanel(context, compact: false)),
                          const SizedBox(width: 56),
                          SizedBox(width: 430, child: card),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _authCard(
    BuildContext context, {
    required clerk.SocialConnection? google,
    required clerk.SocialConnection? apple,
    required bool phone,
    required bool email,
  }) {
    final gc = context.gc;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
      decoration: BoxDecoration(
        color: gc.bgRaised.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: gc.border.withValues(alpha: 0.7)),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 34, offset: Offset(0, 20))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'WELCOME TO YOUCAN',
            textAlign: TextAlign.center,
            style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 2.2),
          ),
          const SizedBox(height: 16),
          _callbackNotice(),
          _actions(context, google: google, apple: apple, phone: phone, email: email),
          const SizedBox(height: 8),
          _footer(context),
        ],
      ),
    );
  }

  Widget _brandPanel(BuildContext context, {required bool compact}) {
    final gc = context.gc;
    return Container(
      key: const ValueKey('auth-brand-panel'),
      padding: compact ? const EdgeInsets.fromLTRB(24, 26, 24, 24) : EdgeInsets.zero,
      decoration: compact
          ? BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.alphaBlend(gc.accent.withValues(alpha: 0.16), gc.bgRaised), gc.bgRaised],
              ),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: gc.border.withValues(alpha: 0.7)),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Monogram(color: gc.text, accent: gc.accent),
              const SizedBox(width: 12),
              Text(
                'YOUCAN',
                style: AppTheme.f(11.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 3.2),
              ),
              const Spacer(),
              Icon(PhosphorIconsRegular.sparkle, size: 18, color: gc.accent),
            ],
          ),
          SizedBox(height: compact ? 30 : 54),
          Text('Become your\nbetter self.', style: authTitle(context, compact ? 38 : 58)),
          const SizedBox(height: 14),
          Text(
            'Fitness, nutrition, personal care and professional coaching. All in one place.',
            style: AppTheme.f(
              compact ? 14.5 : 17,
              weight: FontWeight.w500,
              color: gc.textSecondary,
              height: 1.45,
            ),
          ),
          SizedBox(height: compact ? 18 : 28),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              _FeatureChip(icon: Icons.fitness_center_rounded, label: 'Train'),
              _FeatureChip(icon: Icons.restaurant_rounded, label: 'Nourish'),
              _FeatureChip(icon: Icons.people_alt_outlined, label: 'Coach'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actions(
    BuildContext context, {
    required clerk.SocialConnection? google,
    required clerk.SocialConnection? apple,
    required bool phone,
    required bool email,
  }) {
    final gc = context.gc;
    final busy = _busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GoogleButton(
          busy: busy == clerk.Strategy.oauthGoogle,
          enabled: google != null && busy == null,
          onPressed: google == null ? null : () => _social(google.strategy),
        ),
        if (google == null)
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Text(
              'Google sign-in is not enabled for this deployment yet.',
              textAlign: TextAlign.center,
              style: AppTheme.f(11.5, color: context.gc.textTertiary),
            ),
          ),
        if (_appleVisible && apple != null) ...[
          const SizedBox(height: 10),
          _AppleButton(
            busy: busy == clerk.Strategy.oauthApple,
            enabled: busy == null,
            onPressed: () => _social(apple.strategy),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: gc.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: gc.danger.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 18, color: gc.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_error!, style: TextStyle(color: gc.danger, fontSize: 13)),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_auth.isNotAvailable) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _auth.refreshEnvironment(),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Sign-in temporarily unavailable · Retry'),
          ),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: Divider(color: gc.border)),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  'or continue with',
                  textAlign: TextAlign.center,
                  style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
                ),
              ),
            ),
            Expanded(child: Divider(color: gc.border)),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _ChannelButton(
                key: const ValueKey('auth-phone'),
                icon: Icons.phone_outlined,
                label: 'Phone number',
                onPressed: phone && busy == null
                    ? () => _open(YouCanAuthIntent.signIn, channel: YouCanAuthChannel.phone)
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ChannelButton(
                key: const ValueKey('auth-email'),
                icon: Icons.mail_outline_rounded,
                label: 'Email address',
                onPressed: email && busy == null
                    ? () => _open(YouCanAuthIntent.signIn, channel: YouCanAuthChannel.email)
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextButton(
          key: const ValueKey('auth-create'),
          onPressed: busy == null ? () => _open(YouCanAuthIntent.register) : null,
          child: Text(
            'New here? Create an account',
            style: TextStyle(color: gc.textSecondary, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _footer(BuildContext context) {
    final gc = context.gc;
    return Column(
      children: [
        TextButton(
          key: const ValueKey('auth-trainer'),
          onPressed: _busy == null ? () => _open(YouCanAuthIntent.register, trainer: true) : null,
          child: Text.rich(
            TextSpan(
              text: 'Professional fitness enthusiast?  ',
              style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary),
              children: [
                TextSpan(
                  text: 'Join as a trainer',
                  style: AppTheme.f(13, weight: FontWeight.w700, color: gc.accent),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 2),
        const AuthLegalLinks(),
      ],
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: gc.bgRaised.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: gc.border.withValues(alpha: 0.8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: gc.accent),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _ChannelButton extends StatelessWidget {
  const _ChannelButton({super.key, required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final enabled = onPressed != null;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(62),
        side: BorderSide(color: enabled ? gc.border : gc.border.withValues(alpha: 0.5)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        foregroundColor: gc.text,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19, color: enabled ? gc.text : gc.textTertiary),
          const SizedBox(height: 7),
          Text(
            label,
            style: AppTheme.f(13, weight: FontWeight.w600, color: enabled ? gc.text : gc.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, required this.enabled, required this.onPressed});

  final bool busy;
  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      key: const ValueKey('auth-google'),
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1F1F1F),
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.45),
        disabledForegroundColor: const Color(0xFF1F1F1F).withValues(alpha: 0.5),
        minimumSize: const Size.fromHeight(55),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy)
            const SizedBox.square(
              dimension: 19,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1F1F1F)),
            )
          else
            const _GoogleMark(size: 20),
          const SizedBox(width: 12),
          const Flexible(
            child: Text(
              'Continue with Google',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppleButton extends StatelessWidget {
  const _AppleButton({required this.busy, required this.enabled, required this.onPressed});

  final bool busy;
  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return OutlinedButton(
      key: const ValueKey('auth-apple'),
      onPressed: enabled ? onPressed : null,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(55),
        side: BorderSide(color: gc.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        foregroundColor: gc.text,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy)
            SizedBox.square(dimension: 19, child: CircularProgressIndicator(strokeWidth: 2, color: gc.text))
          else
            Icon(PhosphorIconsRegular.appleLogo, size: 21, color: gc.text),
          const SizedBox(width: 12),
          const Flexible(
            child: Text(
              'Continue with Apple',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Monogram extends StatelessWidget {
  const _Monogram({required this.color, required this.accent});

  final Color color;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
      alignment: Alignment.center,
      child: Text(
        'Y',
        style: TextStyle(
          color: accent == color ? Colors.black : context.gc.bg,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Graphite canvas with a warm peach light and fine guiding arcs.
class _WelcomeBackdrop extends StatelessWidget {
  const _WelcomeBackdrop();

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return CustomPaint(
      painter: _BackdropPainter(base: gc.bg, warm: gc.accent, line: gc.text.withValues(alpha: 0.05)),
      child: const SizedBox.expand(),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter({required this.base, required this.warm, required this.line});

  final Color base;
  final Color warm;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [base, Color.alphaBlend(warm.withValues(alpha: 0.05), base)],
        ).createShader(rect),
    );
    final center = Offset(size.width * 0.86, size.height * 0.08);
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [warm.withValues(alpha: 0.20), warm.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: size.width * 0.9));
    canvas.drawRect(rect, glow);

    final linePaint = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(size.width * 0.9, -size.height * 0.16),
        size.width * (0.55 + i * 0.16),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.base != base || old.warm != warm || old.line != line;
}

/// The official four-colour Google "G", drawn as vectors so no remote asset
/// or bundled trademark file is needed.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark({this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _GoogleGPainter());
}

class _GoogleGPainter extends CustomPainter {
  static const _blue = Color(0xFF4285F4);
  static const _red = Color(0xFFEA4335);
  static const _yellow = Color(0xFFFBBC05);
  static const _green = Color(0xFF34A853);

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final radius = side * 0.36;
    final stroke = side * 0.19;
    final center = Offset(side / 2, side / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    void arc(Color color, double from, double sweep) {
      canvas.drawArc(rect, from, sweep, false, paint..color = color);
    }

    const d = 3.141592653589793 / 180;
    arc(_red, 195 * d, 125 * d);
    arc(_blue, 320 * d, 55 * d);
    arc(_green, 15 * d, 90 * d);
    arc(_yellow, 105 * d, 90 * d);

    final bar = Paint()..color = _blue;
    canvas.drawRect(
      Rect.fromLTRB(
        center.dx - side * 0.02,
        center.dy - stroke / 2,
        center.dx + radius + stroke / 2,
        center.dy + stroke / 2,
      ),
      bar,
    );
  }

  @override
  bool shouldRepaint(_GoogleGPainter oldDelegate) => false;
}
