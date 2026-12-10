import 'dart:async';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../auth/youcan_auth.dart';
import '../theme/app_colors.dart';
import 'connect_api.dart';
import 'connect_availability.dart';
import 'connect_calls.dart';
import 'connect_contact.dart';
import 'connect_demo_data.dart';
import 'connect_dev.dart';
import 'connect_entry.dart';
import 'connect_image.dart';
import 'connect_push.dart';
import 'connect_schedule.dart';
import 'connect_session.dart';
import 'connect_thread.dart';

class ConnectWorkspace extends StatefulWidget {
  const ConnectWorkspace({
    super.key,
    this.auth,
    this.demoRole,
    this.devIdentity,
    required this.preference,
    required this.onAccountChange,
    this.onExit,
  }) : assert(auth != null || demoRole != null || devIdentity != null,
            'Connect needs a Clerk identity, a demo role or a development identity');
  final ClerkAuthState? auth;

  /// When set, the workspace runs against the isolated in-memory demo service
  /// instead of the production Connect API.
  final DemoRole? demoRole;

  /// Development-only identity for a loopback Connect server (see [devConnectIdentity]).
  final DevConnectIdentity? devIdentity;
  final String preference;
  final ValueChanged<bool> onAccountChange;
  final VoidCallback? onExit;

  /// Landing tab after a first-time profile save.
  ///
  /// Trainer views are Today, Clients, Connect, Schedule, Profile; client views
  /// are My trainer, Connect, Schedule, Profile. A pending trainer applicant is
  /// still a client, so they land on Profile to see their review status.
  @visibleForTesting
  static int tabAfterProfile({required bool trainer, required String preference}) =>
      trainer ? 4 : (preference == 'trainer' ? 3 : 0);

  @override
  State<ConnectWorkspace> createState() => _ConnectWorkspaceState();
}

class _ConnectWorkspaceState extends State<ConnectWorkspace> {
  DemoIdentity? get _demo => widget.demoRole == null ? null : DemoIdentity(widget.demoRole!);

  late final _session = ConnectSession(
    _demo == null
        ? widget.devIdentity != null
            ? ConnectApi(
                () async => widget.devIdentity!.token,
                ConnectStorage('youcan.connect.dev.${widget.devIdentity!.userId}'),
              )
            : ConnectApi(
                () async => (await widget.auth!.sessionToken()).jwt,
                ConnectStorage('youcan.connect.${Uri.encodeComponent(connectBackend)}.${widget.auth!.user!.id}'),
              )
        : DemoConnectApi(_demo!),
  );
  late final _push = ConnectPush(_session.api);
  int _tab = 0;
  bool _showInvitations = false;
  bool _signingOut = false;
  bool _switching = false;
  String? _accountError;

  @override
  void initState() {
    super.initState();
    unawaited(_session.start());
  }

  @override
  void dispose() {
    _push.dispose();
    _session.dispose();
    super.dispose();
  }

  Future<void> _logout({bool? switchAccount}) async {
    if (_signingOut) return;
    if (_demo != null || widget.devIdentity != null) {
      await _session.clearPrivateData();
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    if (_accountError == null && _session.outgoing.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('You have unsent messages'),
          content: const Text('Signing out removes these messages from this device.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay signed in')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out anyway')),
          ],
        ),
      );
      if (confirmed != true || !mounted || _signingOut) return;
    }
    setState(() {
      _switching = switchAccount ?? _switching;
      _signingOut = true;
      _accountError = null;
    });
    try {
      await _push.disable();
      await _session.clearPrivateData();
      widget.onAccountChange(_switching);
      await signOutYouCan(widget.auth!);
    } catch (_) {
      if (mounted) {
        setState(() {
          _signingOut = false;
          _accountError =
              'Sign-out could not finish. Your coaching data is locked here; reconnect and try again.';
        });
      }
    }
  }

  Future<void> _open(Json room, {String? message}) async {
    final id = room['id'] as String;
    _session.activeConversation = id;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ConnectThread(session: _session, room: room, initialMessage: message),
        ),
      );
    } finally {
      _session.activeConversation = null;
      unawaited(_session.refresh());
    }
  }

  Future<void> _openContact(Json room) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ConnectContact(session: _session, room: room, open: _open),
      ),
    );
  }

  Future<void> _openWork(Json item) async {
    final room = _session.conversations.where((room) => room['id'] == item['conversation_id']).firstOrNull;
    if (room == null) {
      connectNotice(context, 'This coaching relationship is no longer available.');
      return;
    }
    await _open(room, message: item['message_id'] as String);
  }

  Future<void> _accept() async {
    final values = await connectFields(
      context,
      'Join your trainer',
      [const ConnectField('code', 'Invitation code', max: 22)],
      action: 'Join coaching',
      intro: 'Use a code shared directly by your trainer. Joining opens a private conversation.',
    );
    if (values == null || !mounted) return;
    try {
      final result = await _session.api.request('POST', '/invitations/accept', body: values) as Json;
      await _session.refresh();
      final room = _session.conversations
          .where((item) => item['id'] == result['conversation_id'])
          .firstOrNull;
      if (room != null && mounted) await _openContact(room);
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session,
    builder: (context, _) {
      if (_signingOut || _accountError != null) {
        return Scaffold(
          appBar: AppBar(title: const Text('YouCan Connect')),
          body: Center(
            child: _accountError == null
                ? const CircularProgressIndicator()
                : _ConnectState(
                    title: 'Account locked',
                    detail: _accountError!,
                    action: TextButton(onPressed: _logout, child: const Text('Retry sign-out')),
                  ),
          ),
        );
      }
      final user = _session.user;
      if (user == null || _session.loading) {
        return Scaffold(
          appBar: AppBar(title: const Text('YouCan Connect')),
          body: Center(
            child: _session.loading
                ? const CircularProgressIndicator()
                : _ConnectState(
                    title: 'Connect unavailable',
                    detail: _session.error ?? 'Check your connection.',
                    action: Wrap(
                      children: [
                        TextButton(onPressed: _session.start, child: const Text('Retry')),
                        TextButton(onPressed: _logout, child: const Text('Sign out')),
                      ],
                    ),
                  ),
          ),
        );
      }
      if ((user['name'] as String).isEmpty) {
        return Scaffold(
          appBar: AppBar(
            leading: widget.onExit == null ? null : BackButton(onPressed: widget.onExit),
            title: const Text('Set up your profile'),
          ),
          body: _ProfileEditor(
            session: _session,
            preference: widget.preference,
            onLogout: _logout,
            onSwitch: () => _logout(switchAccount: true),
            onCreated: () => setState(
              () => _tab = ConnectWorkspace.tabAfterProfile(
                trainer: _session.trainer,
                preference: widget.preference,
              ),
            ),
            push: _push,
          ),
        );
      }
      final trainer = _session.trainer;
      final selection = trainer ? _tab : _tab.clamp(0, 3);
      final views = trainer
          ? <Widget>[
              _TrainerToday(
                session: _session,
                visible: selection == 0,
                onClients: (invitations) => setState(() {
                  _showInvitations = invitations;
                  _tab = 1;
                }),
                onConnect: () => setState(() => _tab = 2),
                onSchedule: () => setState(() => _tab = 3),
                onWork: _openWork,
              ),
              _TrainerClients(
                session: _session,
                open: _openContact,
                invitationsSelected: _showInvitations,
                onFilter: (value) => setState(() => _showInvitations = value),
              ),
              _ConnectInbox(session: _session, open: _open, emptyAction: () => setState(() => _tab = 1)),
              ConnectSchedule(session: _session),
              _ProfileEditor(
                session: _session,
                preference: widget.preference,
                onLogout: _logout,
                onSwitch: () => _logout(switchAccount: true),
                push: _push,
              ),
            ]
          : <Widget>[
              _PersonalTrainer(session: _session, open: _openContact, join: _accept),
              _ConnectInbox(session: _session, open: _open, emptyAction: _accept),
              ConnectSchedule(session: _session),
              _ProfileEditor(
                session: _session,
                preference: widget.preference,
                onLogout: _logout,
                onSwitch: () => _logout(switchAccount: true),
                push: _push,
              ),
            ];
      final destinations = [
        if (trainer) ...[
          const NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Today'),
          const NavigationDestination(icon: Icon(Icons.people_outline), label: 'Clients'),
        ] else
          const NavigationDestination(icon: Icon(Icons.fitness_center_outlined), label: 'My trainer'),
        const NavigationDestination(icon: Icon(Icons.forum_outlined), label: 'Connect'),
        const NavigationDestination(icon: Icon(Icons.event_outlined), label: 'Schedule'),
        const NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
      ];
      return Scaffold(
        appBar: AppBar(
          leading: widget.onExit == null ? null : BackButton(onPressed: widget.onExit),
          title: Text('${trainer ? 'Trainer workspace' : 'YouCan Connect'}${_demo != null ? ' · demo' : ''}'),
          actions: [
            if (_demo != null)
              IconButton(
                tooltip: 'Switch demo role',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.swap_horiz),
              ),
            if (!trainer)
              IconButton(
                tooltip: 'Join with invitation',
                onPressed: _accept,
                icon: const Icon(Icons.person_add_alt),
              ),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, bounds) {
            if (trainer && bounds.maxWidth >= 760) {
              return Row(
                children: [
                  NavigationRail(
                    selectedIndex: selection,
                    labelType: NavigationRailLabelType.all,
                    onDestinationSelected: (value) => setState(() => _tab = value),
                    destinations: [
                      for (final d in destinations)
                        NavigationRailDestination(icon: d.icon, label: Text(d.label)),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: IndexedStack(index: selection, children: views),
                  ),
                ],
              );
            }
            return Column(
              children: [
                Expanded(
                  child: IndexedStack(index: selection, children: views),
                ),
                NavigationBar(
                  selectedIndex: selection,
                  height: 64,
                  backgroundColor: context.gc.bgRaised,
                  indicatorColor: context.gc.accentSoft,
                  onDestinationSelected: (value) => setState(() => _tab = value),
                  destinations: destinations,
                ),
              ],
            );
          },
        ),
      );
    },
  );
}

class _PersonalTrainer extends StatelessWidget {
  const _PersonalTrainer({required this.session, required this.open, required this.join});
  final ConnectSession session;
  final Future<void> Function(Json) open;
  final VoidCallback join;

  @override
  Widget build(BuildContext context) {
    final trainers = session.conversations.where((room) => room['peer_trainer'] == true);
    return RefreshIndicator(
      onRefresh: session.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(21, 18, 21, 24),
        children: [
          Text('COACHING', style: TextStyle(fontSize: 11, color: context.gc.accent, letterSpacing: 2)),
          const SizedBox(height: 7),
          Text('Personal trainer', style: connectTitle(context, 45)),
          const SizedBox(height: 9),
          Text(
            trainers.isEmpty
                ? 'Connect with a trainer to share goals, receive plans and get feedback.'
                : 'Open your coaching relationship to view plans, reviews and check-ins.',
            style: TextStyle(color: context.gc.textSecondary),
          ),
          const SizedBox(height: 18),
          for (final room in trainers)
            Card(
              margin: const EdgeInsets.only(bottom: 9),
              child: ListTile(
                leading: connectAvatar(
                  context,
                  roomName(room),
                  api: session.api,
                  path: '/conversations/${room['id']}/peer-photo',
                  revision: room['peer_photo_revision'],
                ),
                title: Text(roomName(room)),
                subtitle: const Text('Approved trainer · Active coaching'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => open(room),
              ),
            ),
          if (session.error case final error?) Text(error),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: join,
            icon: const Icon(Icons.person_add_alt_outlined),
            label: const Text('Join with an invitation'),
          ),
        ],
      ),
    );
  }
}

String roomName(Json room) =>
    (room['peer_name'] as String?) ?? (room['peer_trainer'] == true ? 'Trainer' : 'Coaching client');

Widget connectAvatar(
  BuildContext context,
  String name, {
  required ConnectApi api,
  required String path,
  Object? revision,
  double size = 40,
}) => SizedBox.square(
  dimension: size,
  child: CircleAvatar(
    backgroundColor: Theme.of(context).colorScheme.primaryContainer,
    foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
    child: ClipOval(
      child: SizedBox.expand(
        child: revision == null
            ? _initial(name)
            : ConnectImage(key: ValueKey('$path/$revision'), api: api, path: path, fallback: _initial(name)),
      ),
    ),
  ),
);

Widget _initial(String name) => Center(child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase()));

class _ConnectInbox extends StatefulWidget {
  const _ConnectInbox({required this.session, required this.open, required this.emptyAction});
  final ConnectSession session;
  final Future<void> Function(Json) open;
  final VoidCallback emptyAction;

  @override
  State<_ConnectInbox> createState() => _ConnectInboxState();
}

class _ConnectInboxState extends State<_ConnectInbox> {
  String _query = '';
  String _filter = 'Inbox';

  Future<void> _preferences(Json room) async {
    final selection = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (id, set, unset, icon) in [
              ('pinned', 'Pin conversation', 'Unpin conversation', Icons.push_pin_outlined),
              ('muted', 'Mute conversation', 'Unmute conversation', Icons.notifications_off_outlined),
              ('archived', 'Archive', 'Move back to inbox', Icons.archive_outlined),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(room[id] == true ? unset : set),
                onTap: () => Navigator.pop(context, id),
              ),
          ],
        ),
      ),
    );
    if (selection == null) return;
    try {
      await widget.session.api.request(
        'PATCH',
        '/conversations/${room['id']}',
        body: {selection: room[selection] != true},
      );
      await widget.session.refresh();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final rooms = session.conversations.where((room) {
      if ((room['archived'] == true) != (_filter == 'Archived')) return false;
      if (_filter == 'Unread' && room['unread'] == 0) return false;
      return roomName(room).toLowerCase().contains(_query);
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 15, 22, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Conversations', style: connectTitle(context)),
              const SizedBox(height: 7),
              Text(
                session.online ? 'YouCan Direct' : 'Reconnecting · saved messages may be available',
                style: TextStyle(color: context.gc.textSecondary),
              ),
              const SizedBox(height: 20),
              TextField(
                onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Find a conversation',
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final filter in ['Inbox', 'Unread', 'Archived'])
                    ChoiceChip(
                      label: Text(filter),
                      selected: filter == _filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                ],
              ),
              if (session.error case final error?)
                Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: session.refresh,
            child: ListView.separated(
              key: const PageStorageKey('connect-inbox'),
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: rooms.isEmpty ? 1 : rooms.length,
              separatorBuilder: (_, _) => const Divider(indent: 76, endIndent: 20, height: 1),
              itemBuilder: (context, index) {
                if (rooms.isEmpty) {
                  final fresh = _query.isEmpty && _filter == 'Inbox' && session.conversations.isEmpty;
                  return _ConnectState(
                    title: fresh ? 'Start a conversation' : 'Nothing here yet',
                    detail: fresh
                        ? 'Coaching starts with a direct invitation.'
                        : 'Try a different search or filter.',
                    action: fresh
                        ? TextButton(
                            onPressed: widget.emptyAction,
                            child: Text(session.trainer ? 'Manage invitations' : 'Enter an invitation code'),
                          )
                        : null,
                  );
                }
                final room = rooms[index];
                final time = DateTime.tryParse('${room['activity_at']}')?.toLocal();
                final preview = switch ((room['incoming_call'], room['preview_kind'])) {
                  (true, _) when connectCallingSupported => 'Incoming coaching call',
                  (_, 'workout') => 'Workout assignment',
                  (_, 'check_in') => 'Check-in request',
                  (_, 'check_in_response') => 'Check-in response',
                  (_, 'form_review') => 'Form review',
                  (_, 'nutrition_plan') => 'Meal plan',
                  (_, 'library_recipe') => 'YouCan recipe',
                  (_, 'skin_resource') => 'Skin & Nutrition guide',
                  (_, 'attachment') => 'Attachment',
                  (_, 'text') => room['preview'] as String,
                  _ => 'New coaching relationship',
                };
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 21, vertical: 5),
                  leading: connectAvatar(
                    context,
                    roomName(room),
                    api: widget.session.api,
                    path: '/conversations/${room['id']}/peer-photo',
                    revision: room['peer_photo_revision'],
                  ),
                  title: Text(roomName(room), maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (time != null)
                        Text(DateFormat.MMMd().format(time), style: Theme.of(context).textTheme.labelSmall),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (room['pinned'] == true) const Icon(Icons.push_pin_outlined, size: 14),
                          if (room['muted'] == true) const Icon(Icons.notifications_off_outlined, size: 14),
                          if ((room['unread'] as int) > 0) Badge(label: Text('${room['unread']}')),
                        ],
                      ),
                    ],
                  ),
                  onTap: () => widget.open(room),
                  onLongPress: () => _preferences(room),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ConnectState extends StatelessWidget {
  const _ConnectState({required this.title, required this.detail, this.action});
  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 23),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.forum_outlined, color: context.gc.textSecondary, size: 32),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center, style: connectTitle(context, 29)),
        const SizedBox(height: 8),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.gc.textSecondary),
        ),
        ?action,
      ],
    ),
  );
}

class _ProfileEditor extends StatefulWidget {
  const _ProfileEditor({
    required this.session,
    required this.preference,
    required this.onLogout,
    required this.onSwitch,
    this.onCreated,
    required this.push,
  });
  final ConnectSession session;
  final String preference;
  final Future<void> Function() onLogout;
  final Future<void> Function() onSwitch;
  final VoidCallback? onCreated;
  final ConnectPush push;

  @override
  State<_ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<_ProfileEditor> {
  late final _pushAvailable = widget.push.start();
  bool _changingPush = false;

  Future<void> _setPush(bool enabled) async {
    setState(() => _changingPush = true);
    try {
      if (enabled) {
        await widget.push.enable();
      } else {
        await widget.push.disable();
      }
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    } finally {
      if (mounted) setState(() => _changingPush = false);
    }
  }

  Future<void> _edit() async {
    final creating = widget.session.user?['name'] == '';
    final values = await connectFields(context, 'Your Connect profile', [
      ConnectField(
        'name',
        'Name shared with your coaching contacts',
        initial: widget.session.user?['name'] as String? ?? '',
        max: 120,
      ),
    ], action: 'Save profile');
    if (values == null) return;
    try {
      await widget.session.api.request(
        'PUT',
        '/me',
        body: {...values, 'preference': widget.session.user?['onboarding_preference'] ?? widget.preference},
      );
      await widget.session.refreshProfile();
      if (mounted && creating) widget.onCreated?.call();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  Future<void> _trainer() async {
    try {
      final profile = await widget.session.api.request('GET', '/trainer') as Json;
      if (!mounted) return;
      final values = await connectFields(context, 'Professional profile', [
        for (final (key, label, max) in [
          ('bio', 'Professional bio', 1000),
          ('qualifications', 'Qualifications', 500),
          ('certifications', 'Certifications', 500),
          ('experience', 'Coaching experience', 500),
          ('specialties', 'Specializations', 500),
          ('languages', 'Languages', 250),
          ('availability', 'Availability note (public)', 500),
          ('working_hours', 'Working-hours note (public)', 500),
        ])
          ConnectField(
            key,
            label,
            max: max,
            initial: profile[key] as String? ?? '',
            multiline: key == 'bio',
            requiredValue: false,
          ),
      ], action: 'Save profile');
      if (values == null) return;
      await widget.session.api.request('PUT', '/trainer', body: values);
      if (mounted) connectNotice(context, 'Professional profile saved.');
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  Future<void> _requestTrainerReview() async {
    final values = await connectFields(
      context,
      'Request trainer access',
      [const ConnectField('qualifications', 'Qualifications', max: 500, multiline: true)],
      action: 'Request review',
      intro: 'An administrator reviews your qualifications before granting trainer access.',
    );
    if (values == null || !mounted) return;
    try {
      await widget.session.api.request('POST', '/trainer/application', body: values);
      await widget.session.refreshProfile();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  Future<void> _refreshTrainerReview() async {
    try {
      await widget.session.refreshProfile();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  Future<void> _changePhoto({bool remove = false}) async {
    try {
      if (remove) {
        await widget.session.api.request('DELETE', '/me/photo');
      } else {
        final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 720,
          maxHeight: 720,
          imageQuality: 85,
          requestFullMetadata: false,
        );
        if (!mounted || picked == null) return;
        if (await picked.length() > 2 * 1024 * 1024) {
          throw const ConnectException('Choose an image smaller than 2 MB.');
        }
        await widget.session.api.uploadPhoto(await picked.readAsBytes());
      }
      await widget.session.refreshProfile();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.session.user!;
    final name = user['name'] as String;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(name.isEmpty ? 'Introduce yourself' : 'Your profile', style: connectTitle(context)),
        const SizedBox(height: 12),
        Text(name.isEmpty ? 'Choose the name your coaching contacts will see.' : name),
        if (name.isNotEmpty)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: connectAvatar(
              context,
              name,
              api: widget.session.api,
              path: '/me/photo',
              revision: user['photo_revision'],
            ),
            title: const Text('Profile photo'),
            subtitle: const Text('Visible to your active coaching contacts'),
            trailing: PopupMenuButton<String>(
              tooltip: 'Profile photo options',
              onSelected: (action) => _changePhoto(remove: action == 'remove'),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'choose', child: Text('Choose photo')),
                if (user['photo_revision'] != null)
                  const PopupMenuItem(value: 'remove', child: Text('Remove photo')),
              ],
            ),
          ),
        if (widget.session.trainer)
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.verified_outlined),
            title: Text('Trainer access approved'),
          )
        else if (user['onboarding_preference'] == 'trainer' || user['trainer_review'] != 'none')
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: Text(switch (user['trainer_review']) {
              'pending' => 'Trainer review pending',
              'revoked' => 'Trainer access revoked',
              _ => 'Trainer access requires approval',
            }),
          ),
        const SizedBox(height: 15),
        FilledButton.tonal(onPressed: _edit, child: Text(name.isEmpty ? 'Add my name' : 'Edit profile')),
        if (widget.session.trainer) ...[
          OutlinedButton(onPressed: _trainer, child: const Text('Edit professional details')),
          OutlinedButton(
            onPressed: () => Navigator.of(
              context,
            ).push<void>(MaterialPageRoute(builder: (_) => ConnectAvailability(session: widget.session))),
            child: const Text('Weekly availability'),
          ),
        ],
        if (name.isNotEmpty && user['trainer_review'] == 'none')
          OutlinedButton(onPressed: _requestTrainerReview, child: const Text('Request trainer review')),
        if (user['trainer_review'] == 'pending')
          OutlinedButton(onPressed: _refreshTrainerReview, child: const Text('Refresh trainer status')),
        if (name.isNotEmpty && connectPushConfigured)
          FutureBuilder<bool>(
            future: _pushAvailable,
            builder: (context, snapshot) => snapshot.data != true
                ? const SizedBox.shrink()
                : SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Coaching notifications'),
                    subtitle: const Text('Notifications only say that you have a coaching update.'),
                    value: widget.push.enabled,
                    onChanged: _changingPush ? null : _setPush,
                  ),
          ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: widget.onLogout,
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
        ),
        TextButton(onPressed: widget.onSwitch, child: const Text('Switch account')),
      ],
    );
  }
}

class _TrainerToday extends StatefulWidget {
  const _TrainerToday({
    required this.session,
    required this.visible,
    required this.onClients,
    required this.onConnect,
    required this.onSchedule,
    required this.onWork,
  });
  final ConnectSession session;
  final bool visible;
  final ValueChanged<bool> onClients;
  final VoidCallback onConnect;
  final VoidCallback onSchedule;
  final Future<void> Function(Json) onWork;

  @override
  State<_TrainerToday> createState() => _TrainerTodayState();
}

class _TrainerTodayState extends State<_TrainerToday> {
  late Future<List<dynamic>> _snapshot = _load();

  Future<List<dynamic>> _load() => Future.wait([
    widget.session.api.request('GET', '/trainer'),
    widget.session.api.request('GET', '/trainer/work'),
  ]);

  Future<void> _reload() async {
    setState(() {
      _snapshot = _load();
    });
    try {
      await _snapshot;
    } catch (_) {
      // FutureBuilder presents the error.
    }
  }

  @override
  void didUpdateWidget(covariant _TrainerToday oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) _snapshot = _load();
  }

  Future<void> _showWork(String label, List<Json> work) async {
    final item = await showModalBottomSheet<Json>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(label, style: connectTitle(context, 30))),
            if (work.isEmpty) const ListTile(title: Text('Nothing here right now.')),
            for (final item in work)
              ListTile(
                title: Text(item['title'] as String),
                subtitle: Text(item['peer_name'] as String),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.pop(context, item),
              ),
          ],
        ),
      ),
    );
    if (item != null && mounted) {
      await widget.onWork(item);
      if (mounted) await _reload();
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _reload,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(21, 16, 21, 24),
      children: [
        Text(
          DateFormat.MMMMEEEEd().format(DateTime.now()).toUpperCase(),
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(letterSpacing: 1.6, color: context.gc.accent),
        ),
        const SizedBox(height: 6),
        Text('Today', style: connectTitle(context, 49)),
        const SizedBox(height: 13),
        FutureBuilder<List<dynamic>>(
          future: _snapshot,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _ConnectState(
                title: 'Dashboard unavailable',
                detail: connectError(snapshot.error!),
                action: TextButton(onPressed: _reload, child: const Text('Retry')),
              );
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final data = snapshot.data![0] as Json;
            final work = snapshot.data![1] as Json;
            final rows = jsonRows(work['work']);
            final unread = widget.session.conversations.fold(0, (sum, room) => sum + (room['unread'] as int));
            final toConfirm = work['to_confirm'] as int;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Practice overview', style: Theme.of(context).textTheme.titleMedium),
                _dashboardRow(
                  Icons.people_outline,
                  'Active clients',
                  data['active_clients'] as int,
                  () => widget.onClients(false),
                ),
                _dashboardRow(
                  Icons.mail_outline,
                  'Pending invitations',
                  data['pending_invitations'] as int,
                  () => widget.onClients(true),
                ),
                _dashboardRow(
                  Icons.mark_unread_chat_alt_outlined,
                  'Unread messages',
                  unread,
                  widget.onConnect,
                ),
                _dashboardRow(
                  Icons.event_outlined,
                  'Upcoming consultations',
                  work['upcoming'] as int,
                  widget.onSchedule,
                ),
                const Divider(height: 24),
                Text('Coaching work', style: Theme.of(context).textTheme.titleMedium),
                for (final (category, title, icon) in [
                  ('form', 'Pending form reviews', Icons.video_camera_back_outlined),
                  ('check_ins', 'Awaiting check-ins', Icons.checklist_rounded),
                  ('workouts', 'Assigned workouts', Icons.fitness_center_outlined),
                  ('nutrition', 'Nutrition requests', Icons.restaurant_menu_rounded),
                ])
                  _dashboardRow(
                    icon,
                    title,
                    (rows.where((row) => row['category'] == category).firstOrNull?['total'] as int?) ?? 0,
                    () => _showWork(title, rows.where((row) => row['category'] == category).toList()),
                  ),
                if (toConfirm > 0)
                  _dashboardRow(
                    Icons.pending_actions_outlined,
                    'Consultations to confirm',
                    toConfirm,
                    widget.onSchedule,
                  ),
              ],
            );
          },
        ),
        TextButton.icon(
          onPressed: _reload,
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh dashboard'),
        ),
      ],
    ),
  );

  Widget _dashboardRow(IconData icon, String label, int count, VoidCallback open) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: context.gc.accent, size: 21),
    title: Text(label),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$count', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(width: 8),
        const Icon(Icons.chevron_right_rounded, size: 19),
      ],
    ),
    onTap: open,
  );
}

class _TrainerClients extends StatefulWidget {
  const _TrainerClients({
    required this.session,
    required this.open,
    required this.invitationsSelected,
    required this.onFilter,
  });
  final ConnectSession session;
  final Future<void> Function(Json) open;
  final bool invitationsSelected;
  final ValueChanged<bool> onFilter;

  @override
  State<_TrainerClients> createState() => _TrainerClientsState();
}

class _TrainerClientsState extends State<_TrainerClients> {
  late Future<List<dynamic>> _data = _load();
  String _search = '';
  bool _inactive = false;
  bool _creating = false;

  Future<List<dynamic>> _load() => Future.wait([
    widget.session.api.request('GET', '/relationships'),
    widget.session.api.request('GET', '/invitations'),
  ]);

  void _reload() {
    setState(() {
      _data = _load();
    });
  }

  Future<void> _invite() async {
    setState(() => _creating = true);
    try {
      final data = await widget.session.api.request('POST', '/invitations') as Json;
      if (!mounted) return;
      _reload();
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Single-use invitation'),
          content: SelectableText('${data['code']}\n\nShare with one client. This code expires in 48 hours.'),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: data['code'] as String));
                Navigator.pop(context);
              },
              child: const Text('Copy code'),
            ),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
          ],
        ),
      );
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async {
      _reload();
      try {
        await _data;
      } catch (_) {
        /* FutureBuilder shows this error. */
      }
    },
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        Text('Clients', style: connectTitle(context)),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Relationships')),
            ButtonSegment(value: true, label: Text('Invitations')),
          ],
          selected: {widget.invitationsSelected},
          onSelectionChanged: (values) => widget.onFilter(values.single),
        ),
        const SizedBox(height: 12),
        if (!widget.invitationsSelected) ...[
          TextField(
            decoration: const InputDecoration(hintText: 'Search clients', prefixIcon: Icon(Icons.search)),
            onChanged: (value) => setState(() => _search = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: 10,
          children: [
            if (!widget.invitationsSelected)
              FilterChip(
                label: const Text('Show ended relationships'),
                selected: _inactive,
                onSelected: (value) => setState(() => _inactive = value),
              ),
            FilledButton.tonalIcon(
              onPressed: _creating ? null : _invite,
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Invite client'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FutureBuilder<List<dynamic>>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _ConnectState(
                title: 'Couldn’t load clients',
                detail: connectError(snapshot.error!),
                action: TextButton(onPressed: _reload, child: const Text('Retry')),
              );
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final clients = jsonRows(snapshot.data![0])
                .where(
                  (row) =>
                      (_inactive || row['ended_at'] == null) && roomName(row).toLowerCase().contains(_search),
                )
                .toList();
            final invitations = jsonRows(snapshot.data![1]);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.invitationsSelected && clients.isEmpty)
                  const _ConnectState(
                    title: 'No matching clients',
                    detail: 'Accepted coaching invitations will appear here.',
                  ),
                if (!widget.invitationsSelected)
                  for (final client in clients)
                    ListTile(
                      leading: connectAvatar(
                        context,
                        roomName(client),
                        api: widget.session.api,
                        path: '/conversations/${client['conversation_id']}/peer-photo',
                        revision: client['peer_photo_revision'],
                      ),
                      title: Text(roomName(client)),
                      subtitle: Text(client['ended_at'] == null ? 'Active coaching' : 'Relationship ended'),
                      trailing: client['ended_at'] == null ? const Icon(Icons.chevron_right) : null,
                      onTap: client['ended_at'] != null
                          ? null
                          : () async {
                              await widget.session.refresh();
                              final room = widget.session.conversations
                                  .where((room) => room['id'] == client['conversation_id'])
                                  .firstOrNull;
                              if (room != null && mounted) await widget.open(room);
                              if (mounted) _reload();
                            },
                    ),
                if (widget.invitationsSelected) ...[
                  const Divider(),
                  Text('Pending invitations', style: connectTitle(context, 27)),
                  if (invitations.isEmpty) const ListTile(title: Text('No pending invitations')),
                  for (final invite in invitations)
                    ListTile(
                      leading: const Icon(Icons.hourglass_empty),
                      title: const Text('Awaiting acceptance'),
                      subtitle: Text(
                        'Expires ${DateFormat.MMMd().add_jm().format(DateTime.parse(invite['expires_at'] as String).toLocal())}',
                      ),
                      trailing: TextButton(
                        child: const Text('Revoke'),
                        onPressed: () async {
                          try {
                            await widget.session.api.request('DELETE', '/invitations/${invite['id']}');
                            if (mounted) _reload();
                          } catch (error) {
                            if (context.mounted) connectNotice(context, connectError(error));
                          }
                        },
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ],
    ),
  );
}

class ConnectField {
  const ConnectField(
    this.key,
    this.label, {
    this.initial = '',
    this.max = 500,
    this.multiline = false,
    this.requiredValue = true,
    this.promptAbove = false,
  });
  final String key;
  final String label;
  final String initial;
  final int max;
  final bool multiline;
  final bool requiredValue;
  final bool promptAbove;
}

Future<Map<String, String>?> connectFields(
  BuildContext context,
  String title,
  List<ConnectField> fields, {
  required String action,
  String? intro,
}) => showDialog<Map<String, String>>(
  context: context,
  builder: (_) => _ConnectForm(title: title, fields: fields, action: action, intro: intro),
);

class _ConnectForm extends StatefulWidget {
  const _ConnectForm({required this.title, required this.fields, required this.action, this.intro});
  final String title;
  final List<ConnectField> fields;
  final String action;
  final String? intro;

  @override
  State<_ConnectForm> createState() => _ConnectFormState();
}

class _ConnectFormState extends State<_ConnectForm> {
  final _form = GlobalKey<FormState>();
  final _values = <String, String>{};

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title, style: connectTitle(context, 32)),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.intro != null)
            Padding(padding: const EdgeInsets.only(bottom: 15), child: Text(widget.intro!)),
          for (final field in widget.fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (field.promptAbove) Text(field.label),
                  Semantics(
                    label: field.promptAbove ? field.label : null,
                    child: TextFormField(
                      key: ValueKey('connect-field-${field.key}'),
                      initialValue: field.initial,
                      maxLength: field.max,
                      minLines: field.multiline ? 2 : 1,
                      maxLines: field.multiline ? 5 : 1,
                      decoration: InputDecoration(
                        labelText: field.promptAbove ? null : field.label,
                        counterText: '',
                      ),
                      validator: (value) => field.requiredValue && (value ?? '').trim().isEmpty
                          ? 'This field is required'
                          : null,
                      onSaved: (value) => _values[field.key] = (value ?? '').trim(),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          _form.currentState!.save();
          Navigator.pop(context, _values);
        },
        child: Text(widget.action),
      ),
    ],
  );
}
