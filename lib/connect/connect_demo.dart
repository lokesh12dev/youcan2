import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'connect_demo_data.dart';
import 'connect_dev.dart';
import 'connect_entry.dart';
import 'connect_workspace.dart';

/// Entry screen for the isolated coaching demo.
///
/// It is only reachable from development builds (compiled with
/// `YOUCAN_DEV_AUTH` or `YOUCAN_DEV_BYPASS_AUTH`) and uses synthetic identities
/// and in-memory records. No Clerk token, production account or production
/// authorization is involved.
class ConnectDemoEntry extends StatelessWidget {
  const ConnectDemoEntry({super.key, this.onExit});

  final VoidCallback? onExit;

  void _open(BuildContext context, DemoRole role) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => ConnectWorkspace(
          demoRole: role,
          preference: role == DemoRole.trainer ? 'trainer' : 'client',
          onAccountChange: (_) {},
          onExit: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }

  /// Opens the real workspace against the loopback Connect server using the
  /// development identity. No Clerk session is involved, but the local server
  /// still authenticates the request.
  void _openReal(BuildContext context, DevConnectIdentity identity) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => ConnectWorkspace(
          devIdentity: identity,
          preference: 'trainer',
          onAccountChange: (_) {},
          onExit: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Scaffold(
      backgroundColor: gc.bg,
      appBar: AppBar(
        leading: onExit == null ? null : BackButton(onPressed: onExit),
        title: const Text('YouCan Connect'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          children: [
            Text('DEMO', style: TextStyle(fontSize: 11, letterSpacing: 2.4, color: gc.accent)),
            const SizedBox(height: 8),
            Text('Try the coaching experience', style: connectTitle(context, 38)),
            const SizedBox(height: 10),
            Text(
              'Open the real Member or Trainer workspace with synthetic demo accounts. '
              'Both roles share one in-memory demo service, so messages you send in one role appear in the other.',
              style: TextStyle(fontSize: 14.5, height: 1.45, color: gc.textSecondary),
            ),
            const SizedBox(height: 26),
            if (devConnectIdentity case final identity?) ...[
              _DemoRoleCard(
                icon: Icons.storage_rounded,
                title: 'Open local server workspace',
                subtitle: 'Real Connect API and database · trainer view · no Clerk',
                onTap: () => _openReal(context, identity),
              ),
              const SizedBox(height: 14),
            ],
            _DemoRoleCard(
              icon: Icons.fitness_center_rounded,
              title: 'Enter Member Demo',
              subtitle: 'Client home · Connect chat · plans · appointments · profile',
              onTap: () => _open(context, DemoRole.member),
            ),
            const SizedBox(height: 14),
            _DemoRoleCard(
              icon: Icons.insights_rounded,
              title: 'Enter Trainer Demo',
              subtitle: 'Today · clients · Connect · schedule · professional profile',
              onTap: () => _open(context, DemoRole.trainer),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: gc.bgRaised,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: gc.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.science_outlined, size: 17, color: gc.accent),
                      const SizedBox(width: 7),
                      const Text('Synthetic demonstration', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Identities, clients and coaching records are fictional and stored only in memory for this '
                    'session. Messaging, profiles and scheduling screens are interactive. Attachments, voice notes '
                    'and calls are not simulated and are clearly unavailable.',
                    style: TextStyle(fontSize: 12.5, height: 1.45, color: gc.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoRoleCard extends StatelessWidget {
  const _DemoRoleCard({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Material(
      color: gc.bgRaised,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [gc.accent, gc.brass]),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: gc.onEmber),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(subtitle, style: TextStyle(fontSize: 12.5, height: 1.35, color: gc.textSecondary)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: gc.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}
