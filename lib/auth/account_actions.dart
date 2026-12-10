import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../connect/connect_api.dart';
import '../connect/connect_push.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'youcan_auth.dart';

/// Account actions shared by the settings account card.
Future<void> showAccountActions(BuildContext context, ClerkAuthState auth) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final gc = context.gc;
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Sign out'),
              onTap: () => Navigator.pop(context, 'signout'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: gc.danger),
              title: Text('Delete account', style: TextStyle(color: gc.danger)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
  if (!context.mounted) return;
  if (action == 'signout') {
    final confirmed = await _confirm(
      context,
      title: 'Sign out?',
      body:
          'You will return to the welcome screen. Your local workout and nutrition records stay on this device.',
      confirm: 'Sign out',
    );
    if (!confirmed || !context.mounted) return;
    await detachPushForAccount(auth);
    await signOutYouCan(auth);
  } else if (action == 'delete') {
    await _deleteAccount(context, auth);
  }
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(confirm)),
        ],
      ),
    ) ==
    true;

Future<void> _deleteAccount(BuildContext context, ClerkAuthState auth) async {
  final user = auth.user;
  if (user == null) return;
  final confirmed = await _confirmDeletion(context);
  if (!confirmed || !context.mounted) return;

  final storage = ConnectStorage('youcan.connect.${Uri.encodeComponent(connectBackend)}.${user.id}');
  final api = ConnectApi(() async => (await auth.sessionToken()).jwt, storage);
  try {
    if (connectBackend.isEmpty) {
      throw const ConnectException('Account deletion needs YouCan Connect to be configured.');
    }
    await api.request('DELETE', '/me', body: {'confirm': 'DELETE'});
  } catch (error) {
    api.close();
    if (context.mounted) {
      await _notice(
        context,
        'Your account was not deleted',
        'Nothing was removed from the server or this device.\n\n${connectError(error)}',
      );
    }
    return;
  }
  api.close();

  var identityDeleted = false;
  try {
    await auth.deleteUser();
    identityDeleted = true;
  } catch (_) {
    // The Clerk account may require a recent sign-in; the coaching data is
    // already gone, so sign out rather than leaving a half-deleted session.
  }
  await storage.clear();
  fit.resetAllData();
  if (identityDeleted) {
    try {
      await signOutYouCan(auth);
    } catch (_) {}
    return;
  }
  if (!context.mounted) return;
  await _notice(
    context,
    'Coaching data deleted',
    'Your YouCan coaching data and local records were deleted, but the sign-in account could not be removed. '
        'Sign in again to retry deleting the identity.',
  );
  try {
    await signOutYouCan(auth);
  } catch (_) {}
}

Future<bool> _confirmDeletion(BuildContext context) async {
  final controller = TextEditingController();
  var typed = false;
  final gc = context.gc;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Delete your YouCan account?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This permanently deletes your YouCan identity and personal coaching content: '
                'your profile, photo, messages you sent, attachments, check-in responses and active coaching relationships.\n\n'
                'Records the other participant needs to keep are anonymized, as described in the retention policy. '
                'Local workouts, nutrition history and settings on this device are erased.\n\n'
                'This cannot be undone.',
                style: AppTheme.f(14, height: 1.45, color: gc.textSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('delete-account-confirmation'),
                controller: controller,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Type DELETE to confirm',
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) {
                  final next = value.trim() == 'DELETE';
                  if (next != typed) setState(() => typed = next);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep my account')),
          FilledButton(
            key: const ValueKey('delete-account-confirm'),
            style: FilledButton.styleFrom(backgroundColor: gc.danger, foregroundColor: Colors.white),
            onPressed: typed ? () => Navigator.pop(context, true) : null,
            child: const Text('Delete account'),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  return result == true;
}

Future<void> _notice(BuildContext context, String title, String body) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: Text(body),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
  ),
);
