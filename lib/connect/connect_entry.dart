import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../auth/dev_auth.dart';
import '../auth/youcan_auth.dart';
import '../theme/app_colors.dart';
import 'connect_demo.dart';
import 'connect_workspace.dart';

Future<void>? _connectRoute;

Future<void> openConnect(BuildContext context) => _connectRoute ??= Navigator.of(context)
    .push<void>(MaterialPageRoute(builder: (_) => const ConnectEntry()))
    .whenComplete(() => _connectRoute = null);

TextStyle connectTitle(BuildContext context, [double size = 42]) => TextStyle(
  fontFamily: 'Inter',
  fontSize: size,
  fontWeight: FontWeight.w700,
  height: 1.04,
  letterSpacing: -size * 0.025,
  color: context.gc.text,
);

void connectNotice(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

/// Connect consumes the application-wide Clerk identity.
///
/// It never starts its own sign-in flow: signed-out users are sent back to the
/// root gate, and only a verified session can open the coaching workspace.
class ConnectEntry extends StatelessWidget {
  const ConnectEntry({super.key, this.onExit});

  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context) {
    final auth = YouCanAuthScope.maybeOf(context);
    if (auth == null || !auth.isSignedIn || auth.user == null) {
      // Development builds run an isolated, synthetic demo instead of Clerk.
      // Production builds never compile this branch.
      if (youcanDevAuthEnabled || youcanDevBypassAuth) {
        return ConnectDemoEntry(onExit: onExit);
      }
      return _ConnectSessionRequired(onExit: onExit);
    }
    return ClerkAuthBuilder(
      builder: (context, current) {
        final user = current.user;
        if (!current.isSignedIn || user == null) return _ConnectSessionRequired(onExit: onExit);
        return ConnectWorkspace(
          key: ValueKey(user.id),
          auth: current,
          preference: 'client',
          onAccountChange: (_) {},
          onExit: onExit,
        );
      },
    );
  }
}

class _ConnectSessionRequired extends StatelessWidget {
  const _ConnectSessionRequired({this.onExit});

  final VoidCallback? onExit;

  void _exit(BuildContext context) {
    if (onExit case final onExit?) {
      onExit();
    } else {
      Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gc;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => _exit(context)),
        title: const Text('YouCan Connect'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(27),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(color: colors.accentSoft, borderRadius: BorderRadius.circular(16)),
                    child: Icon(Icons.lock_outline_rounded, color: colors.accent),
                  ),
                  const SizedBox(height: 20),
                  Text('Verify your session to open Connect', style: connectTitle(context, 34)),
                  const SizedBox(height: 12),
                  Text(
                    'Coaching conversations, trainer tools and client records need a verified YouCan account. '
                    'Reconnect and sign in from the welcome screen.',
                    style: theme.textTheme.bodyLarge?.copyWith(color: colors.textSecondary, height: 1.45),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton(
                    onPressed: () => _exit(context),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    child: const Text('Back to YouCan'),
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
