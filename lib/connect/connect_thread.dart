import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../theme/app_colors.dart';
import 'connect_api.dart';
import 'connect_calls.dart';
import 'connect_coaching.dart';
import 'connect_entry.dart';
import 'connect_media.dart';
import 'connect_nutrition.dart';
import 'connect_schedule.dart';
import 'connect_session.dart';
import 'connect_skin.dart';
import 'connect_workspace.dart';

class ConnectThread extends StatefulWidget {
  const ConnectThread({super.key, required this.session, required this.room, this.initialMessage});
  final ConnectSession session;
  final Json room;
  final String? initialMessage;

  @override
  State<ConnectThread> createState() => _ConnectThreadState();
}

class _ConnectThreadState extends State<ConnectThread> with WidgetsBindingObserver {
  final _composer = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _messages = <String, Json>{};
  final _visibleKeys = <String, GlobalKey>{};
  int _lastChange = -1;
  String? _cursor;
  String? _older;
  String? _pinnedMessage;
  String? _error;
  Json? _reply;
  Json? _editing;
  String? _beforeEdit;
  bool _loading = true;
  bool _busy = false;
  bool _syncAgain = false;
  bool _paging = false;
  bool _unavailable = false;
  bool _submitting = false;
  bool _foreground = true;
  int _unreadBoundary = 0;
  String? _firstUnread;
  Timer? _draftTimer;
  Timer? _viewingTimer;
  Timer? _peerViewing;
  Timer? _peerTyping;
  StreamSubscription<Json>? _activity;
  DateTime? _lastTyping;

  ConnectSession get session => widget.session;
  String get id => widget.room['id'] as String;
  String get path => '/conversations/$id';
  String get peer => roomName(widget.room);
  bool get _nearLatest => !_scroll.hasClients || _scroll.offset < 120;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    session.addListener(_sessionChanged);
    _activity = session.activity.stream.where((event) => event['room'] == id).listen(_peerActivity);
    _viewingTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _publishActivity('viewing');
      unawaited(_acknowledge());
    });
    _scroll.addListener(_scrollChanged);
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final cached = await session.api.storage.read('history.$id');
      final draft = await session.api.storage.read('draft.$id');
      if (!mounted) return;
      if (cached != null) {
        setState(() {
          _apply(jsonRows(jsonDecode(cached)));
          _loading = false;
        });
      }
      if (draft != null && _composer.text.isEmpty) _composer.text = draft;
    } catch (_) {
      // The authorized server history remains available if local storage fails.
    }
    await _sync();
    if (widget.initialMessage case final target? when mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_jumpTo(target));
      });
    }
  }

  void _sessionChanged() {
    if (!mounted) return;
    if (session.user == null) {
      unawaited(_revoke());
      return;
    }
    setState(() {});
    if (session.change == _lastChange) return;
    _lastChange = session.change;
    unawaited(_sync());
  }

  void _apply(List<Json> rows) {
    for (final row in rows) {
      final id = row['id'] as String;
      if (row['hidden'] == true) {
        _messages.remove(id);
        _visibleKeys.remove(id);
      } else {
        _messages[id] = row;
      }
    }
  }

  List<Json> get _ordered =>
      _messages.values.toList()..sort((a, b) => sequence(b['sequence']).compareTo(sequence(a['sequence'])));

  Future<void> _sync() async {
    if (!mounted || _unavailable) return;
    if (_busy) {
      _syncAgain = true;
      return;
    }
    _busy = true;
    try {
      if (_cursor == null) {
        final page = await session.api.request('GET', '$path/messages') as Json;
        if (!mounted) return;
        _cursor = page['cursor'] as String;
        _older = page['older'] as String?;
        _pinnedMessage = page['pinned_message_id'] as String?;
        _unreadBoundary = sequence(page['read_through']);
        _messages.clear();
        _apply(jsonRows(page['messages']));
        _firstUnread =
            _ordered.reversed
                    .where(
                      (row) =>
                          row['sender_id'] != session.actor &&
                          sequence(row['sequence']) > _unreadBoundary &&
                          row['deleted_at'] == null,
                    )
                    .firstOrNull?['id']
                as String?;
      } else {
        bool more;
        do {
          final page = await session.api.request('GET', '$path/events', query: {'after': _cursor!}) as Json;
          if (!mounted) return;
          _cursor = page['cursor'] as String;
          _pinnedMessage = page['pinned_message_id'] as String?;
          more = page['more'] == true;
          _apply(jsonRows(page['messages']));
          final peerState = page['peer'] as Json;
          for (final row in _messages.values.where(
            (row) => row['sender_id'] == session.actor && row['deleted_at'] == null,
          )) {
            final pos = sequence(row['sequence']);
            row['status'] = sequence(peerState['read_through']) >= pos
                ? 'read'
                : sequence(peerState['delivered_through']) >= pos
                ? 'delivered'
                : 'sent';
          }
        } while (more);
      }
      if (!mounted) return;
      setState(() {
        _error = null;
        _loading = false;
      });
      await session.api.storage.write('history.$id', jsonEncode(_ordered.take(50).toList()));
      if (_lastChange < 0) _publishActivity('viewing');
      await _acknowledge();
    } catch (error) {
      if (!mounted) return;
      if (error is ConnectException && error.status == 404) {
        await _revoke();
        return;
      }
      setState(() {
        _loading = false;
        _error = connectError(error);
      });
    } finally {
      _busy = false;
      if (_syncAgain) {
        _syncAgain = false;
        unawaited(_sync());
      }
    }
  }

  int _acknowledged = 0;
  int _read = 0;
  bool _ackInFlight = false;

  Future<void> _acknowledge() async {
    if (!mounted || _unavailable || _cursor == null || _ackInFlight) return;
    final latest = _ordered.where((row) => row['sender_id'] != session.actor).firstOrNull;
    if (latest == null) return;
    final through = sequence(latest['sequence']);
    final reading = _foreground && _nearLatest && ModalRoute.isCurrentOf(context) == true;
    if (reading ? through <= _read : through <= _acknowledged) return;
    _ackInFlight = true;
    try {
      await session.api.request(
        'POST',
        '$path/receipts',
        body: {'kind': reading ? 'read' : 'delivered', 'through': '$through'},
      );
      if (reading) _read = through;
      _acknowledged = max(through, _acknowledged);
    } catch (_) {
      // Receipts reconcile the next time history is fetched.
    } finally {
      _ackInFlight = false;
    }
  }

  Future<void> _revoke() async {
    if (!mounted || _unavailable) return;
    _draftTimer?.cancel();
    _composer.clear();
    setState(() {
      _messages.clear();
      _visibleKeys.clear();
      _unavailable = true;
      _loading = false;
    });
    await session.api.storage.delete('history.$id');
    await session.api.storage.delete('draft.$id');
  }

  void _scrollChanged() {
    if (!mounted) return;
    if (!_paging && _older != null && _scroll.position.extentAfter < 240) unawaited(_loadOlder());
    if (_nearLatest) unawaited(_acknowledge());
  }

  Future<void> _loadOlder() async {
    if (_paging || _older == null || _unavailable) return;
    setState(() => _paging = true);
    try {
      final result = await session.api.request('GET', '$path/messages', query: {'before': _older!}) as Json;
      if (!mounted) return;
      setState(() {
        _older = result['older'] as String?;
        for (final row in jsonRows(result['messages'])) {
          _messages.putIfAbsent(row['id'] as String, () => row);
        }
      });
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    } finally {
      if (mounted) setState(() => _paging = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      unawaited(_sync());
    } else {
      _saveDraft();
    }
  }

  void _draftChanged(String _) {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 250), _saveDraft);
    final now = DateTime.now();
    final lastTyping = _lastTyping;
    if (_editing == null &&
        _composer.text.trim().isNotEmpty &&
        (lastTyping == null || now.difference(lastTyping) >= const Duration(seconds: 2))) {
      _lastTyping = now;
      _publishActivity('typing');
    }
    setState(() {});
  }

  void _publishActivity(String state) {
    if (mounted && _foreground && !_unavailable && ModalRoute.isCurrentOf(context) == true) {
      session.sendActivity(id, state);
    }
  }

  void _peerActivity(Json event) {
    if (!mounted || _unavailable) return;
    setState(() {
      _peerViewing?.cancel();
      _peerViewing = Timer(const Duration(seconds: 13), () => setState(() => _peerViewing = null));
      if (event['state'] == 'typing') {
        _peerTyping?.cancel();
        _peerTyping = Timer(const Duration(seconds: 4), () => setState(() => _peerTyping = null));
      }
    });
  }

  void _saveDraft() {
    if (_editing != null || _unavailable) return;
    final str = _composer.text;
    final storage = session.api.storage;
    unawaited(
      (str.isEmpty ? storage.delete('draft.$id') : storage.write('draft.$id', str)).catchError((Object _) {}),
    );
  }

  Future<void> _send() async {
    final body = _composer.text.trim();
    if (body.isEmpty || _submitting) return;
    final edit = _editing;
    setState(() => _submitting = true);
    try {
      if (edit != null) {
        await session.api.request('POST', '$path/messages/${edit['id']}/edit', body: {'body': body});
      } else {
        await session.queue(id, {'kind': 'text', 'body': body, if (_reply != null) 'replyTo': _reply!['id']});
      }
      if (!mounted) return;
      setState(() {
        _composer.text = _beforeEdit ?? '';
        _reply = null;
        _editing = null;
        _beforeEdit = null;
      });
      _saveDraft();
      _latest();
      unawaited(_sync());
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _latest() {
    if (_scroll.hasClients) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(0);
      } else {
        unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 240), curve: Curves.easeOut));
      }
    }
  }

  Future<void> _queue(Json input) async {
    try {
      await session.queue(id, input);
      if (mounted) _latest();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  Future<void> _messageAction(Json row, String action, [Json? body]) async {
    try {
      await session.api.request('POST', '$path/messages/${row['id']}/$action', body: body);
      await _sync();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  Future<void> _menu(Json message) async {
    final pending = message['queued_at'] != null;
    final own = message['sender_id'] == session.actor;
    final kind = message['kind'];
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (!pending && message['deleted_at'] == null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  children: [
                    for (final emoji in ['👍', '❤️', '💪', '🙏', '🔥', '🙌'])
                      TextButton(
                        onPressed: () => Navigator.pop(context, emoji),
                        child: Text(emoji, style: const TextStyle(fontSize: 23)),
                      ),
                  ],
                ),
              ),
            for (final (action, label, icon) in [
              if (pending) ...[
                ('retry', 'Retry sending', Icons.refresh),
                ('cancel', 'Remove from outbox', Icons.close),
              ] else ...[
                if (message['deleted_at'] == null) ...[
                  ('reply', 'Reply', Icons.reply),
                  if (_pinnedMessage == message['id'])
                    ('unpin', 'Unpin message', Icons.push_pin_outlined)
                  else
                    ('pin', 'Pin for both participants', Icons.push_pin_outlined),
                  if (kind == 'text') ('copy', 'Copy text', Icons.copy),
                  if (kind == 'text' && own) ('edit', 'Edit', Icons.edit_outlined),
                  if (own) ('delete', 'Delete for everyone', Icons.delete_outline),
                  if (!own &&
                      widget.room['peer_trainer'] != true &&
                      session.trainer &&
                      ((message['attachment'] as Json?)?['mime'] as String? ?? '').startsWith('video/'))
                    ('review', 'Review exercise video', Icons.slow_motion_video),
                ],
                ('hide', 'Remove from my history', Icons.visibility_off_outlined),
              ],
            ])
              ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(context, action)),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    switch (selected) {
      case 'retry':
        await session.retry(message['clientId'] as String);
      case 'cancel':
        await session.remove(message['clientId'] as String);
      case 'reply':
        setState(() {
          _restoreDraft();
          _reply = message;
          _editing = null;
        });
        _focus.requestFocus();
      case 'copy':
        await Clipboard.setData(ClipboardData(text: message['body'] as String));
      case 'pin':
      case 'unpin':
        await _messageAction(message, selected);
      case 'edit':
        _saveDraft();
        setState(() {
          _beforeEdit ??= _composer.text;
          _editing = message;
          _reply = null;
          _composer.text = message['body'] as String;
        });
        _focus.requestFocus();
      case 'review':
        final response = await composeFormReview(context, session.api, id, message['attachment'] as Json);
        if (response != null) await _queue({...response, 'replyTo': message['id']});
      case 'delete':
      case 'hide':
        if (await _confirm(
          selected == 'delete' ? 'Delete this message for everyone?' : 'Hide this message from your history?',
        )) {
          await _messageAction(message, selected);
        }
      default:
        final reactions = jsonRows(message['reactions']);
        final mine = reactions.where((reaction) => reaction['user_id'] == session.actor).firstOrNull;
        await _messageAction(message, 'react', {'emoji': mine?['emoji'] == selected ? null : selected});
    }
  }

  void _restoreDraft() {
    if (_beforeEdit case final text?) _composer.text = text;
    _beforeEdit = null;
  }

  Future<void> _jumpTo(String message) async {
    if (_unavailable) return;
    if (_visibleKeys[message]?.currentContext case final visible?) {
      await Scrollable.ensureVisible(visible, alignment: .45, duration: const Duration(milliseconds: 220));
      if (_messages[message] case final row? when widget.initialMessage == message && mounted) {
        await _openMessage(row);
      }
      return;
    }
    try {
      final row = await session.api.request('GET', '$path/messages/$message');
      if (mounted) await _openMessage(row as Json);
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  Future<void> _openMessage(Json row) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          Text('Message in conversation', style: connectTitle(context, 28)),
          _bubble(
            row,
            row['sender_id'] == session.actor,
            DateTime.tryParse('${row['created_at']}')?.toLocal(),
          ),
          if (session.trainer && widget.room['peer_trainer'] != true) ...[
            if (row['kind'] == 'attachment' &&
                row['sender_id'] != session.actor &&
                ((row['attachment'] as Json?)?['mime'] as String? ?? '').startsWith('video/'))
              TextButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  final response = await composeFormReview(
                    this.context,
                    session.api,
                    id,
                    row['attachment'] as Json,
                  );
                  if (response != null && mounted) await _queue({...response, 'replyTo': row['id']});
                },
                icon: const Icon(Icons.slow_motion_video_rounded),
                label: const Text('Review exercise video'),
              ),
            if (row['kind'] == 'nutrition_request')
              TextButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  final response = await composeNutrition(this.context, 'nutrition_plan');
                  if (response != null && mounted) await _queue({...response, 'replyTo': row['id']});
                },
                icon: const Icon(Icons.restaurant_menu_rounded),
                label: const Text('Respond with a meal plan'),
              ),
          ],
        ],
      ),
    ),
  );

  Future<void> _emoji() async {
    final emoji = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final emoji in ['👍', '❤️', '💪', '🙏', '🔥', '🙌', '👏', '🎯', '✅', '😊', '👋', '💬'])
                TextButton(
                  onPressed: () => Navigator.pop(context, emoji),
                  child: Text(emoji, style: const TextStyle(fontSize: 24)),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || emoji == null) return;
    final selection = _composer.selection;
    final current = _composer.text;
    final start = selection.isValid ? selection.start : current.length;
    final end = selection.isValid ? selection.end : current.length;
    final updated = current.replaceRange(start, end, emoji);
    if (updated.characters.length > 6000) return;
    _composer.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
    _draftChanged(updated);
    _focus.requestFocus();
  }

  Future<bool> _confirm(String title) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
          ],
        ),
      ) ??
      false;

  Future<void> _info() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: connectAvatar(
                context,
                peer,
                api: session.api,
                path: '$path/peer-photo',
                revision: _unavailable ? null : widget.room['peer_photo_revision'],
              ),
              title: Text(peer),
              subtitle: const Text('YouCan Direct · Private coaching'),
            ),
            for (final (action, title, icon) in [
              ('report', 'Report relationship', Icons.flag_outlined),
              ('block', 'Block coaching contact', Icons.block),
              ('end', 'End coaching relationship', Icons.person_remove_outlined),
            ])
              ListTile(leading: Icon(icon), title: Text(title), onTap: () => Navigator.pop(context, action)),
          ],
        ),
      ),
    );
    if (!mounted ||
        action == null ||
        !await _confirm(switch (action) {
          'end' => 'End access to this coaching conversation?',
          'block' => 'Block this contact and end access to your conversation?',
          _ => 'Send a report about this coaching relationship?',
        })) {
      return;
    }
    try {
      await session.api.request('POST', '/relationships/${widget.room['relationship_id']}/$action');
      if (!mounted) return;
      if (action == 'report') {
        connectNotice(context, 'Report submitted.');
      } else {
        await _revoke();
      }
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  Future<void> _search() async {
    final form = await connectFields(context, 'Search conversation', [
      const ConnectField('query', 'Words to find', max: 100),
    ], action: 'Search');
    if (form == null || !mounted) return;
    final query = form['query']!;
    if (query.length < 2) {
      connectNotice(context, 'Enter at least two characters.');
      return;
    }
    try {
      final result = await session.api.request('GET', '$path/messages', query: {'search': query}) as Json;
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) {
          final rows = jsonRows(result['messages']);
          return SafeArea(
            child: ListView(
              children: [
                ListTile(
                  title: Text('Results for “$query”'),
                  subtitle: Text(rows.isEmpty ? 'No matches' : '${rows.length} most recent matches'),
                ),
                for (final row in rows)
                  ListTile(
                    title: Text(row['body'] as String),
                    subtitle: Text(
                      DateFormat.yMMMd().format(DateTime.parse(row['created_at'] as String).toLocal()),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.pop(context);
                      unawaited(_jumpTo(row['id'] as String));
                    },
                  ),
              ],
            ),
          );
        },
      );
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  Future<void> _attachments() async {
    final choice = await showConnectAttachments(
      context,
      trainer: session.trainer && widget.room['peer_trainer'] != true,
    );
    if (choice == null || !mounted) return;
    if (['workout', 'check_in', 'exercise_reference', 'progress_update'].contains(choice)) {
      final structured = await composeCoaching(context, choice);
      if (structured != null) await _queue(structured);
      return;
    }
    try {
      if (choice == 'appointment_share') {
        final appointment = await chooseConnectAppointment(context, session, id);
        if (appointment != null) await _queue(appointment);
        return;
      }
      if (choice == 'skin_resource') {
        final resource = await chooseSkinResource(context);
        if (resource != null) await _queue(resource);
        return;
      }
      if (choice == 'nutrition_plan' || choice == 'library_recipe') {
        final structured = await composeNutrition(context, choice);
        if (structured != null) await _queue(structured);
        return;
      }
      final files = await pickConnectMedia(context, choice);
      if (!mounted) return;
      for (final file in files) {
        if (!mounted) break;
        final upload = await sendConnectMedia(context, session.api, id, file);
        if (upload != null) await _queue(upload);
      }
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _viewingTimer?.cancel();
    _peerViewing?.cancel();
    _peerTyping?.cancel();
    unawaited(_activity?.cancel());
    _saveDraft();
    WidgetsBinding.instance.removeObserver(this);
    session.removeListener(_sessionChanged);
    _composer.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _ordered;
    final confirmed = rows.map((row) => row['client_id']).toSet();
    final pending = session.outgoing.reversed
        .where((row) => row['conversation'] == id && !confirmed.contains(row['clientId']))
        .toList();
    final count = pending.length + rows.length;
    final pinned = _pinnedMessage;
    final pinnedRow = _messages[pinned];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            connectAvatar(
              context,
              peer,
              api: session.api,
              path: '$path/peer-photo',
              revision: _unavailable ? null : widget.room['peer_photo_revision'],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    peer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    !_unavailable && session.online && _peerTyping != null
                        ? 'Typing…'
                        : !_unavailable && session.online && _peerViewing != null
                        ? 'Viewing conversation'
                        : widget.room['peer_trainer'] == true
                        ? 'Approved trainer'
                        : 'YouCan Direct',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (!_unavailable)
            IconButton(tooltip: 'Search messages', onPressed: _search, icon: const Icon(Icons.search)),
          IconButton(
            tooltip: 'Conversation information',
            onPressed: _info,
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _unavailable
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('This coaching conversation is no longer available.'),
                ),
              )
            : Column(
                children: [
                  if (connectCallingSupported) ConnectCallPanel(session: session, path: path, peer: peer),
                  if (pinned != null)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.push_pin_outlined),
                      title: const Text('Pinned message'),
                      subtitle: Text(
                        pinnedRow == null ? 'Open pinned message' : _preview(pinnedRow),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => _jumpTo(pinned),
                    ),
                  if (!session.online || _error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _error ?? 'Reconnecting · messages can be queued',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          TextButton(onPressed: _sync, child: const Text('Retry')),
                        ],
                      ),
                    ),
                  Expanded(
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : count == 0
                        ? Center(child: Text('Start the conversation.', style: connectTitle(context, 29)))
                        : Stack(
                            children: [
                              ListView.builder(
                                controller: _scroll,
                                reverse: true,
                                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                                itemCount: count + (_older == null ? 0 : 1),
                                itemBuilder: (context, index) {
                                  if (index >= count) {
                                    return Center(
                                      child: _paging
                                          ? const Padding(
                                              padding: EdgeInsets.all(12),
                                              child: CircularProgressIndicator(),
                                            )
                                          : TextButton(
                                              onPressed: _loadOlder,
                                              child: const Text('Load earlier messages'),
                                            ),
                                    );
                                  }
                                  final row = index < pending.length
                                      ? pending[index]
                                      : rows[index - pending.length];
                                  final own =
                                      index < pending.length || row['sender_id'] == session.user?['id'];
                                  final local = DateTime.tryParse(
                                    '${row['created_at'] ?? row['queued_at']}',
                                  )?.toLocal();
                                  final following = index + 1 < count
                                      ? (index + 1 < pending.length
                                            ? pending[index + 1]
                                            : rows[index + 1 - pending.length])
                                      : null;
                                  final nextDate = following == null
                                      ? null
                                      : DateTime.tryParse(
                                          '${following['created_at'] ?? following['queued_at']}',
                                        )?.toLocal();
                                  return Column(
                                    key: _visibleKeys.putIfAbsent(
                                      '${row['id'] ?? row['clientId']}',
                                      GlobalKey.new,
                                    ),
                                    children: [
                                      if (local != null &&
                                          (nextDate == null || !DateUtils.isSameDay(nextDate, local)))
                                        Padding(
                                          padding: const EdgeInsets.all(8),
                                          child: Text(
                                            DateFormat.MMMEd().format(local),
                                            style: Theme.of(context).textTheme.labelSmall,
                                          ),
                                        ),
                                      if (row['id'] != null && row['id'] == _firstUnread)
                                        const Padding(
                                          padding: EdgeInsets.all(8),
                                          child: Text('Unread messages'),
                                        ),
                                      _bubble(row, own, local),
                                    ],
                                  );
                                },
                              ),
                              PositionedDirectional(
                                end: 12,
                                bottom: 10,
                                child: AnimatedBuilder(
                                  animation: _scroll,
                                  builder: (context, _) => _nearLatest
                                      ? const SizedBox.shrink()
                                      : FloatingActionButton.small(
                                          heroTag: null,
                                          tooltip: 'Jump to latest',
                                          onPressed: _latest,
                                          child: const Icon(Icons.keyboard_arrow_down),
                                        ),
                                ),
                              ),
                            ],
                          ),
                  ),
                  if (_reply != null || _editing != null)
                    ListTile(
                      dense: true,
                      leading: Icon(_editing != null ? Icons.edit : Icons.reply),
                      title: Text(_editing != null ? 'Editing message' : 'Replying'),
                      subtitle: Text(
                        _preview(_editing ?? _reply!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        tooltip: 'Cancel',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          _restoreDraft();
                          _editing = null;
                          _reply = null;
                        }),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(7, 5, 9, 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        IconButton(
                          tooltip: 'Attach media or coaching',
                          onPressed: _attachments,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                        Expanded(
                          child: TextField(
                            key: const ValueKey('connect-composer'),
                            controller: _composer,
                            focusNode: _focus,
                            onChanged: _draftChanged,
                            maxLength: 6000,
                            minLines: 1,
                            maxLines: 5,
                            keyboardType: TextInputType.multiline,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              hintText: 'Write a message',
                              counterText: '',
                              isDense: true,
                              filled: true,
                              fillColor: context.gc.bgRaised,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(22),
                                borderSide: BorderSide.none,
                              ),
                              suffixIcon: IconButton(
                                tooltip: 'Insert emoji',
                                onPressed: _emoji,
                                icon: const Icon(Icons.sentiment_satisfied_alt_outlined, size: 21),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.filled(
                          tooltip: _editing != null ? 'Save edit' : 'Send message',
                          onPressed: _composer.text.trim().isEmpty || _submitting ? null : _send,
                          icon: Icon(_editing != null ? Icons.check : Icons.arrow_upward),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _bubble(Json row, bool own, DateTime? time) {
    final theme = Theme.of(context);
    final deleted = row['deleted_at'] != null;
    final pending = row['queued_at'] != null;
    final colors = theme.colorScheme;
    final outgoing = colors.primary.withValues(alpha: theme.brightness == Brightness.dark ? .19 : .16);
    final reactions = (row['reactions'] as List?)?.cast<Json>() ?? [];
    final status = pending
        ? (row['failure'] == null ? 'Queued' : 'Failed')
        : switch (row['status']) {
            'read' => 'Read',
            'delivered' => 'Delivered',
            'sent' => 'Sent',
            _ => '',
          };
    final body = row['body'] as String? ?? '';
    return Align(
      alignment: own ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: min(438, MediaQuery.sizeOf(context).width * .82)),
        child: GestureDetector(
          onLongPress: () => _menu(row),
          onSecondaryTap: () => _menu(row),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.fromLTRB(13, 9, 13, 7),
            decoration: BoxDecoration(
              color: own ? outgoing : colors.surfaceContainerHigh,
              borderRadius: BorderRadiusDirectional.only(
                topStart: const Radius.circular(19),
                topEnd: const Radius.circular(19),
                bottomStart: Radius.circular(own ? 19 : 5),
                bottomEnd: Radius.circular(own ? 5 : 19),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if ((row['reply_to'] ?? row['replyTo']) case final String parent when !deleted)
                  InkWell(
                    onTap: () => _jumpTo(parent),
                    child: Container(
                      decoration: BoxDecoration(
                        border: BorderDirectional(start: BorderSide(color: colors.primary, width: 2)),
                      ),
                      padding: const EdgeInsetsDirectional.only(start: 8, top: 4, bottom: 4),
                      child: Text(
                        (row['reply_preview'] as String?)?.isNotEmpty == true
                            ? row['reply_preview'] as String
                            : 'Reply to earlier message',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                if (deleted)
                  Text(
                    'Message deleted',
                    style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
                  )
                else if (row['kind'] == 'text')
                  ConnectMessageText(body)
                else if (row['kind'] == 'attachment') ...[
                  if ((row['payload'] as Json?)?['purpose'] == 'form_review')
                    Text('EXERCISE VIDEO FOR REVIEW', style: theme.textTheme.labelSmall),
                  if (row['attachment'] case final Json attachment)
                    ConnectMediaTile(
                      api: session.api,
                      conversation: id,
                      attachment: attachment,
                      metadata: row['payload'] as Json?,
                    )
                  else
                    const Text('Attachment'),
                  if (body.isNotEmpty) ConnectMessageText(body),
                ] else
                  ConnectCoachingCard(
                    row: row,
                    own: own,
                    pending: pending,
                    session: session,
                    conversation: id,
                    onSend: _queue,
                    onDecision: (decision) => _messageAction(row, 'decision', {'decision': decision}),
                    findMessage: (target) => _messages[target],
                  ),
                if (reactions.isNotEmpty)
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final emoji in reactions.map((reaction) => reaction['emoji'] as String).toSet())
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              child: Text(
                                reactions.where((reaction) => reaction['emoji'] == emoji).length > 1
                                    ? '$emoji ${reactions.where((reaction) => reaction['emoji'] == emoji).length}'
                                    : emoji,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                if (row['failure'] case final String failure)
                  Text(failure, style: TextStyle(color: colors.error, fontSize: 11)),
                const SizedBox(height: 3),
                Text(
                  [
                    if (time != null) DateFormat.jm().format(time),
                    if (row['edited_at'] != null && !deleted) 'Edited',
                    if (own && status.isNotEmpty && !deleted) status,
                  ].join(' · '),
                  style: theme.textTheme.labelSmall?.copyWith(color: context.gc.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _preview(Json row) {
  final text = row['body'] as String?;
  if (text != null && text.isNotEmpty) return text;
  return switch (row['kind']) {
    'workout' => 'Workout assignment',
    'check_in' => 'Check-in',
    'nutrition_plan' => 'Meal plan',
    'nutrition_request' => 'Nutrition guidance request',
    'exercise_reference' => 'Exercise reference',
    'progress_update' => 'Progress update',
    'appointment_share' => 'Shared consultation',
    'library_recipe' => 'YouCan recipe',
    'skin_resource' => 'Skin & Nutrition guide',
    'attachment' => 'Attachment',
    _ => 'Coaching message',
  };
}
