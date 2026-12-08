import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import 'connect_api.dart';
import 'connect_auth.dart';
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

class ConnectEntry extends StatefulWidget {
  const ConnectEntry({super.key, this.onExit});

  final VoidCallback? onExit;

  @override
  State<ConnectEntry> createState() => _ConnectEntryState();
}

class _ConnectEntryState extends State<ConnectEntry> {
  Future<ClerkAuthState>? _auth;
  ClerkAuthState? _activeAuth;
  String _preference = 'client';
  ConnectAuthIntent? _intent;

  @override
  void initState() {
    super.initState();
    if (_configured) _auth = _restore();
  }

  Future<ClerkAuthState> _restore() async {
    final auth = await ClerkAuthState.create(
      config: ClerkAuthConfig(
        publishableKey: clerkPublishableKey,
        persistor: SecureClerkPersistor(),
        supportsHardwareSecurityKeys: false,
      ),
    );
    if (mounted) {
      _activeAuth = auth;
    } else {
      auth.terminate();
    }
    return auth;
  }

  void _exit() {
    if (widget.onExit case final onExit?) {
      onExit();
    } else {
      Navigator.maybePop(context);
    }
  }

  void _backToWelcome() {
    setState(() => _intent = null);
  }

  @override
  void dispose() {
    _activeAuth?.terminate();
    super.dispose();
  }

  bool get _configured {
    final uri = Uri.tryParse(connectBackend);
    if (!RegExp(r'^pk_(test|live)_[A-Za-z0-9+/=_-]+$').hasMatch(clerkPublishableKey) || uri == null) {
      return false;
    }
    final development = clerkPublishableKey.startsWith('pk_test_');
    if (kReleaseMode && development) return false;
    return uri.host.isNotEmpty &&
        (uri.scheme == 'https' ||
            (development && uri.scheme == 'http' && const ['localhost', '127.0.0.1'].contains(uri.host)));
  }

  @override
  Widget build(BuildContext context) {
    if (_auth != null) {
      return FutureBuilder<ClerkAuthState>(
        future: _auth,
        builder: (context, snapshot) {
          if (snapshot.data case final ClerkAuthState auth) return _account(auth);
          return Scaffold(
            appBar: AppBar(
              leading: BackButton(onPressed: _exit),
              title: const Text('Account access'),
            ),
            body: Center(
              child: snapshot.hasError
                  ? OutlinedButton.icon(
                      onPressed: () => setState(() => _auth = _restore()),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Couldn’t restore your secure session · Retry'),
                    )
                  : const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 20),
                        Text('Restoring your secure session…'),
                      ],
                    ),
            ),
          );
        },
      );
    }
    return _welcome(context);
  }

  Widget _account(ClerkAuthState state) {
    return ClerkAuth(
      authState: state,
      child: ClerkErrorListener(
        child: ClerkAuthBuilder(
          signedInBuilder: (context, auth) => ConnectWorkspace(
            key: ValueKey(auth.user!.id),
            auth: auth,
            preference: _preference,
            onExit: widget.onExit,
            onAccountChange: (switching) {
              if (mounted) setState(() => _intent = switching ? ConnectAuthIntent.signIn : null);
            },
          ),
          signedOutBuilder: (context, auth) => _intent == null
              ? _welcome(context)
              : ConnectAuthScreen(
                  auth: auth,
                  intent: _intent!,
                  trainer: _preference == 'trainer',
                  onBack: _backToWelcome,
                  legal: const _LegalLinks(),
                ),
        ),
      ),
    );
  }

  Widget _welcome(BuildContext context) {
    final colors = context.gc;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _exit),
        title: const Text('YouCan'),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 24),
            child: Text('CONNECT', style: theme.textTheme.labelMedium?.copyWith(letterSpacing: 2)),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 510),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(27, 22, 27, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.topEnd,
                      end: AlignmentDirectional.bottomStart,
                      colors: [Color.alphaBlend(colors.accentSoft, colors.bgRaised), colors.bgRaised],
                    ),
                    border: Border.all(color: colors.border),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.hub_outlined, size: 23, color: colors.accent),
                          const SizedBox(width: 10),
                          Text(
                            'PRIVATE COACHING',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.accent,
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Text('Make progress\ntogether.', style: connectTitle(context, 53)),
                      const SizedBox(height: 12),
                      Text(
                        'A private space for your coaching conversations, training plans and feedback.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text('How will you use Connect?', style: theme.textTheme.titleMedium),
                const SizedBox(height: 11),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'client',
                      icon: Icon(Icons.person_outline),
                      label: Text('As a client'),
                    ),
                    ButtonSegment(
                      value: 'trainer',
                      icon: Icon(Icons.fitness_center),
                      label: Text('As a trainer'),
                    ),
                  ],
                  selected: {_preference},
                  onSelectionChanged: (value) => setState(() => _preference = value.single),
                ),
                const SizedBox(height: 10),
                Text(
                  _preference == 'trainer'
                      ? 'The trainer workspace opens after your professional access is approved.'
                      : 'Join your trainer with a private invitation after signing in.',
                  style: TextStyle(color: colors.textSecondary),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _configured ? () => setState(() => _intent = ConnectAuthIntent.signIn) : null,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  child: Text(_preference == 'trainer' ? 'Trainer sign-in' : 'Client sign-in'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _configured ? () => setState(() => _intent = ConnectAuthIntent.register) : null,
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(49)),
                  child: Text(_preference == 'trainer' ? 'Register as a trainer' : 'Create client account'),
                ),
                if (!_configured) ...[
                  const SizedBox(height: 10),
                  const Text('Connected coaching is unavailable in this build.', textAlign: TextAlign.center),
                ],
                TextButton(onPressed: _exit, child: const Text('Back to my training')),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.lock_outline, size: 17, color: colors.textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Your device workouts, food logs and skin records stay separate from Connect.',
                        style: theme.textTheme.bodySmall?.copyWith(color: colors.textSecondary),
                      ),
                    ),
                  ],
                ),
                const _LegalLinks(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LegalLinks extends StatelessWidget {
  const _LegalLinks();

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    alignment: WrapAlignment.center,
    children: [
      for (final (label, value) in [('Terms', connectTerms), ('Privacy', connectPrivacy)])
        if (Uri.tryParse(value)?.scheme == 'https')
          TextButton(
            onPressed: () async {
              if (!await launchUrl(Uri.parse(value)) && context.mounted) {
                connectNotice(context, 'Couldn’t open $label.');
              }
            },
            child: Text(label),
          ),
    ],
  );
}
