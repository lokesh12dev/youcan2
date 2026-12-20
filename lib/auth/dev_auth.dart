import 'package:flutter/material.dart';

import '../services/local_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'auth_style.dart';

/// Compile-time development authentication switch.
///
/// Local development builds can pass `--dart-define=YOUCAN_DEV_AUTH=true` to
/// replace Clerk with a local credential screen. Production builds never set
/// the flag, so Clerk remains the only public authentication path.
const bool _devAuthFlag = bool.fromEnvironment('YOUCAN_DEV_AUTH');

/// Whether this build uses local development sign-in instead of Clerk.
bool get youcanDevAuthEnabled => _devAuthFlag;

/// Credentials accepted by the development sign-in screen.
///
/// Override them at build time with `--dart-define=YOUCAN_DEV_USER=...` and
/// `--dart-define=YOUCAN_DEV_PASSWORD=...`.
const String devAuthUser = String.fromEnvironment('YOUCAN_DEV_USER', defaultValue: 'dev');
const String devAuthPassword = String.fromEnvironment('YOUCAN_DEV_PASSWORD', defaultValue: 'dev');

const _sessionKey = 'youcan_dev_auth_session';

/// Restores a previous development session from local storage.
bool restoreDevAuthSession() => Store.instance.prefs?.getBool(_sessionKey) ?? false;

/// Remembers the development session across reloads.
Future<void> persistDevAuthSession(bool signedIn) async {
  await Store.instance.prefs?.setBool(_sessionKey, signedIn);
}

/// Local sign-in used only by development builds compiled with
/// `YOUCAN_DEV_AUTH=true`. It never contacts Clerk or any server, and it grants
/// no access to server-backed resources: Connect keeps its own authorization.
class DevAuthScreen extends StatefulWidget {
  const DevAuthScreen({super.key, required this.onSignedIn});

  final VoidCallback onSignedIn;

  @override
  State<DevAuthScreen> createState() => _DevAuthScreenState();
}

class _DevAuthScreenState extends State<DevAuthScreen> {
  late final _user = TextEditingController(text: devAuthUser);
  late final _password = TextEditingController(text: devAuthPassword);
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_user.text.trim() == devAuthUser && _password.text == devAuthPassword) {
      setState(() => _error = null);
      await persistDevAuthSession(true);
      widget.onSignedIn();
      return;
    }
    setState(() => _error = 'Invalid development credentials.');
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: gc.warn.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: gc.warn.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.terminal, size: 15, color: gc.warn),
                          const SizedBox(width: 6),
                          Text(
                            'DEVELOPMENT BUILD',
                            style: AppTheme.f(11, color: gc.warn, weight: FontWeight.w700, letterSpacing: 0.8),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text('Development sign-in', style: authTitle(context, 36)),
                    const SizedBox(height: 12),
                    Text(
                      'Clerk is disabled in this build. Sign in with the local development '
                      'credentials to open the app without an account.',
                      style: AppTheme.f(15, color: gc.textSecondary, height: 1.45),
                    ),
                    const SizedBox(height: 26),
                    TextField(
                      key: const ValueKey('dev-auth-user'),
                      controller: _user,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Username'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('dev-auth-password'),
                      controller: _password,
                      obscureText: _obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        ),
                      ),
                    ),
                    if (_error case final error?) ...[
                      const SizedBox(height: 12),
                      Text(error, style: AppTheme.f(13, color: gc.danger)),
                    ],
                    const SizedBox(height: 22),
                    FilledButton(
                      key: const ValueKey('dev-auth-submit'),
                      onPressed: _submit,
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      child: const Text('Enter dev session'),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Defaults are “$devAuthUser” / “$devAuthPassword”. Override with '
                      '--dart-define=YOUCAN_DEV_USER and YOUCAN_DEV_PASSWORD.',
                      style: AppTheme.f(12, color: gc.textTertiary, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
