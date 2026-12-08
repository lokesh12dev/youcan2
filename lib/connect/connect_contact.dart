import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_colors.dart';
import 'connect_api.dart';
import 'connect_coaching.dart';
import 'connect_entry.dart';
import 'connect_media.dart';
import 'connect_nutrition.dart';
import 'connect_schedule.dart';
import 'connect_session.dart';
import 'connect_workspace.dart';

class ConnectContact extends StatefulWidget {
  const ConnectContact({super.key, required this.session, required this.room, required this.open});

  final ConnectSession session;
  final Json room;
  final Future<void> Function(Json room, {String? message}) open;

  @override
  State<ConnectContact> createState() => _ConnectContactState();
}

class _ConnectContactState extends State<ConnectContact> {
  final _sections = const [
    ('overview', 'Overview'),
    ('training', 'Training'),
    ('nutrition', 'Nutrition'),
    ('check_ins', 'Check-ins'),
    ('form', 'Form review'),
  ];
  String _section = 'overview';
  late Future<Json> _details = _load();
  bool _busy = false;

  ConnectSession get _session => widget.session;
  String get _id => widget.room['id'] as String;
  String get _path => '/conversations/$_id/coaching';
  bool get _trainer => widget.room['peer_trainer'] != true;

  Future<Json> _load() async =>
      await _session.api.request('GET', _path, query: _section == 'overview' ? null : {'category': _section})
          as Json;

  Future<void> _refresh() async {
    setState(() => _details = _load());
    try {
      await _details;
    } catch (_) {
      // FutureBuilder presents the error and retry.
    }
  }

  Future<void> _edit(String field, String label, String current, String intro) async {
    final response = await connectFields(
      context,
      label,
      [
        ConnectField(
          'value',
          label,
          initial: current,
          requiredValue: false,
          multiline: true,
          max: field == 'trainer_notes' ? 4000 : 2000,
        ),
      ],
      intro: intro,
      action: 'Save',
    );
    if (!mounted || response == null) return;
    try {
      await _session.api.request('PATCH', _path, body: {'field': field, 'value': response['value']});
      if (mounted) await _refresh();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  Future<void> _compose(String kind) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final Json? message;
      switch (kind) {
        case 'nutrition_request':
          final request = await connectFields(
            context,
            'Request nutrition guidance',
            [const ConnectField('notes', 'What would you like help with?', multiline: true, max: 2000)],
            intro: 'Share only the dietary preferences or constraints you want your trainer to see.',
            action: 'Send request',
          );
          message = request == null
              ? null
              : {
                  'kind': kind,
                  'payload': {'version': 1, 'notes': request['notes']},
                };
        case 'exercise_video':
          message = await _exerciseVideo();
        case 'nutrition_plan':
          message = await composeNutrition(context, kind);
        default:
          message = await composeCoaching(context, kind);
      }
      if (!mounted || message == null) return;
      await _session.queue(_id, message);
      if (mounted) await widget.open(widget.room);
      if (mounted) await _refresh();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Json?> _exerciseVideo() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Send an exercise video for review')),
            ListTile(
              leading: const Icon(Icons.video_library_outlined),
              title: const Text('Choose a video'),
              onTap: () => Navigator.pop(context, 'video'),
            ),
            if (!kIsWeb && [TargetPlatform.iOS, TargetPlatform.android].contains(defaultTargetPlatform))
              ListTile(
                leading: const Icon(Icons.videocam_outlined),
                title: const Text('Record a video'),
                onTap: () => Navigator.pop(context, 'capture'),
              ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return null;
    final files = await pickConnectMedia(context, source);
    if (files.isEmpty || !mounted) return null;
    final attachment = await sendConnectMedia(context, _session.api, _id, files.single);
    return attachment == null
        ? null
        : {
            ...attachment,
            'payload': {'purpose': 'form_review'},
          };
  }

  Future<void> _end() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End this coaching relationship?'),
        content: const Text('Both participants will lose access to this conversation and its attachments.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep coaching')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('End relationship')),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await _session.api.request('POST', '/relationships/${widget.room['relationship_id']}/end');
      await _session.api.storage.delete('history.$_id');
      await _session.api.storage.delete('draft.$_id');
      await _session.refresh();
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_trainer ? 'Client workspace' : 'Personal trainer')),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          children: [
            Row(
              children: [
                connectAvatar(
                  context,
                  roomName(widget.room),
                  api: _session.api,
                  path: '/conversations/$_id/peer-photo',
                  revision: widget.room['peer_photo_revision'],
                  size: 56,
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _trainer ? 'ACTIVE COACHING' : 'APPROVED TRAINER',
                        style: TextStyle(color: context.gc.accent, fontSize: 11, letterSpacing: 1.7),
                      ),
                      const SizedBox(height: 3),
                      Text(roomName(widget.room), style: connectTitle(context, 35)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FutureBuilder<Json>(
              future: _details,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                if (snapshot.hasError) {
                  return ListTile(
                    title: Text(connectError(snapshot.error!)),
                    trailing: TextButton(onPressed: _refresh, child: const Text('Retry')),
                  );
                }
                final data = snapshot.requireData;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: _busy ? null : () => widget.open(widget.room),
                          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                          label: const Text('Message'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => Scaffold(
                                appBar: AppBar(title: Text(roomName(widget.room))),
                                body: ConnectSchedule(session: _session, room: widget.room),
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.event_outlined, size: 18),
                          label: const Text('Appointments'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 7,
                      children: [
                        for (final (value, label) in _sections)
                          ChoiceChip(
                            label: Text(label),
                            selected: value == _section,
                            onSelected: (_) {
                              if (value == _section) return;
                              setState(() => _section = value);
                              _refresh();
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (_section == 'overview') ..._overview(data) else ..._history(data),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );

  List<Widget> _overview(Json data) {
    final profile = data['professional'] as Json?;
    final goals = data['client_goals'] as String;
    final notes = data['trainer_notes'] as String?;
    return [
      if (profile != null) ...[
        Text('Professional profile', style: connectTitle(context, 31)),
        for (final (field, label) in [
          ('bio', 'About'),
          ('qualifications', 'Qualifications'),
          ('certifications', 'Certifications'),
          ('experience', 'Experience'),
          ('specialties', 'Specializations'),
          ('languages', 'Languages'),
          ('availability', 'Availability'),
          ('working_hours', 'Working hours'),
        ])
          if (profile[field] case final String value when value.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$label\n',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(text: value),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 10),
        const Divider(),
      ],
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.flag_outlined),
        title: const Text('Shared coaching goals'),
        subtitle: Text(goals.isEmpty ? 'No goals shared yet.' : goals),
        trailing: _trainer ? null : const Icon(Icons.edit_outlined),
        onTap: _trainer
            ? null
            : () => _edit(
                'client_goals',
                'Coaching goals',
                goals,
                'Save shares these goals with this trainer. Clear and save the field to remove them.',
              ),
      ),
      if (notes != null)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.notes_rounded),
          title: const Text('Private trainer notes'),
          subtitle: Text(notes.isEmpty ? 'Add notes for your own reference.' : notes),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _edit('trainer_notes', 'Trainer notes', notes, 'Only you can see these notes.'),
        )
      else
        const ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.lock_outline),
          title: Text('Sharing with your trainer'),
          subtitle: Text(
            'Only goals, messages and files you choose to share are visible in this relationship.',
          ),
        ),
      const Divider(),
      TextButton(onPressed: _busy ? null : _end, child: const Text('End coaching relationship')),
    ];
  }

  List<Widget> _history(Json data) {
    final history = jsonRows(data['history']);
    final action = switch ((_section, _trainer)) {
      ('training', true) => ('Assign a workout', 'workout'),
      ('nutrition', true) => ('Build a meal plan', 'nutrition_plan'),
      ('nutrition', false) => ('Request nutrition guidance', 'nutrition_request'),
      ('check_ins', true) => ('Request a check-in', 'check_in'),
      ('form', false) => ('Send exercise video for review', 'exercise_video'),
      _ => null,
    };
    return [
      if (action != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _compose(action.$2),
            icon: const Icon(Icons.add_rounded),
            label: Text(action.$1),
          ),
        ),
      const SizedBox(height: 12),
      Text('Coaching history', style: connectTitle(context, 29)),
      if (history.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('Nothing has been shared here yet.')),
      for (final row in history)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            (row['payload'] as Json)['title'] as String? ??
                switch (row['kind']) {
                  'attachment' => 'Exercise video submission',
                  'form_review' => 'Timestamped form feedback',
                  'check_in_response' => 'Check-in response',
                  'nutrition_request' => 'Nutrition guidance request',
                  'library_recipe' => 'YouCan recipe',
                  'skin_resource' => 'Skin & Nutrition guide',
                  _ => 'Coaching update',
                },
          ),
          subtitle: Text(
            '${DateFormat.MMMd().format(DateTime.parse(row['created_at'] as String).toLocal())}'
            '${row['decision'] == null ? '' : ' · ${('${row['decision']}').replaceAll('_', ' ')}'}',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => widget.open(widget.room, message: row['id'] as String),
        ),
    ];
  }
}
