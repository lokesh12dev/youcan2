import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'connect_api.dart';
import 'connect_calls.dart';
import 'connect_entry.dart';
import 'connect_session.dart';

Future<Json?> chooseConnectAppointment(BuildContext context, ConnectSession session, String room) async {
  final items = jsonRows(await session.api.request('GET', '/appointments', query: {'conversation': room}));
  if (!context.mounted) return null;
  final id = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Share a consultation'),
      children: [
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No consultations in this conversation yet.'),
          ),
        for (final row in items)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, row['id'] as String),
            child: Text(
              '${DateFormat.MMMEd().add_jm().format(DateTime.parse(row['starts_at'] as String).toLocal())} · ${row['status']}',
            ),
          ),
        SimpleDialogOption(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    ),
  );
  return id == null
      ? null
      : {
          'kind': 'appointment_share',
          'payload': {'version': 1, 'appointment': id},
        };
}

class ConnectSchedule extends StatefulWidget {
  const ConnectSchedule({super.key, required this.session, this.room, this.appointment});
  final ConnectSession session;
  final Json? room;
  final String? appointment;

  @override
  State<ConnectSchedule> createState() => _ConnectScheduleState();
}

class _ConnectScheduleState extends State<ConnectSchedule> {
  late Future<dynamic> _items = _load();
  int _change = -1;
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    _change = widget.session.change;
    widget.session.addListener(_sessionChanged);
  }

  void _sessionChanged() {
    if (!mounted || _change == widget.session.change) return;
    _change = widget.session.change;
    _updateTimer?.cancel();
    _updateTimer = Timer(const Duration(milliseconds: 350), _refresh);
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    widget.session.removeListener(_sessionChanged);
    super.dispose();
  }

  Future<dynamic> _load() => widget.session.api.request(
    'GET',
    '/appointments',
    query: widget.room == null ? null : {'conversation': widget.room!['id'] as String},
  );

  Future<void> _refresh() async {
    setState(() {
      _items = _load();
    });
    try {
      await _items;
    } catch (_) {
      /* The schedule displays the request error. */
    }
  }

  Future<Json?> _selectTime({required String room, Json? current}) async {
    try {
      final availability = await widget.session.api.request(
        'GET',
        '/conversations/$room/availability',
        query: {'days': '14'},
      ) as Json;
      final slots = jsonRows(availability['slots'] ?? []);
      if (slots.isNotEmpty) return await _chooseSlot(slots);
      if (availability['structured'] == true) {
        if (mounted) connectNotice(context, 'This trainer has no open consultation times in the next 14 days.');
        return null;
      }
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
      return null;
    }
    if (!mounted) return null;
    final now = DateTime.now();
    final end = DateUtils.dateOnly(now.add(const Duration(days: 89)));
    final proposed = current == null
        ? now.add(const Duration(days: 1))
        : DateTime.parse(current['starts_at'] as String).toLocal();
    final today = DateUtils.dateOnly(now);
    final previous = DateUtils.dateOnly(proposed).isAfter(end)
        ? end
        : proposed.isBefore(now)
        ? now.add(const Duration(days: 1))
        : proposed;
    final date = await showDatePicker(
      context: context,
      initialDate: previous,
      firstDate: today,
      lastDate: end,
    );
    if (!mounted || date == null) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(previous));
    if (!mounted || time == null) return null;
    final local = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (local.hour != time.hour || local.minute != time.minute) {
      connectNotice(context, 'That local time does not exist. Choose another time.');
      return null;
    }
    if (!local.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      connectNotice(context, 'Choose a time at least one minute from now.');
      return null;
    }
    final length = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('${DateFormat.MMMEd().add_jm().format(local)} · ${local.timeZoneName}'),
        children: [
          for (final minutes in [15, 30, 45, 60, 90])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, minutes),
              child: Text('$minutes minutes'),
            ),
        ],
      ),
    );
    if (length == null) return null;
    return {'start': local.toUtc().toIso8601String(), 'minutes': length};
  }

  Future<Json?> _chooseSlot(List<Json> slots) {
    final byDay = <DateTime, List<Json>>{};
    for (final slot in slots) {
      final start = DateTime.parse(slot['start'] as String).toLocal();
      byDay.putIfAbsent(DateUtils.dateOnly(start), () => []).add(slot);
    }
    final days = byDay.keys.toList()..sort();
    return showDialog<Json>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Available times'),
        children: [
          for (final day in days) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 6),
              child: Text(DateFormat.MMMEd().format(day), style: Theme.of(context).textTheme.titleSmall),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final slot in byDay[day]!)
                    ActionChip(
                      label: Text(DateFormat.jm().format(DateTime.parse(slot['start'] as String).toLocal())),
                      onPressed: () => Navigator.pop(context, {'start': slot['start'], 'minutes': slot['minutes']}),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _new() async {
    final rooms = widget.session.conversations;
    if (rooms.isEmpty) {
      connectNotice(context, 'Join a coaching relationship to request a consultation.');
      return;
    }
    final room =
        widget.room?['id'] as String? ??
        await showDialog<String>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Consultation with'),
            children: [
              for (final room in rooms)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, room['id'] as String),
                  child: Text(room['peer_name'] as String? ?? 'Coaching contact'),
                ),
            ],
          ),
        );
    if (room == null || !mounted) return;
    final time = await _selectTime(room: room);
    if (time == null || !mounted) return;
    await _submit('/appointments', {'conversation': room, ...time});
  }

  Future<void> _update(Json item, String action) async {
    final extra = action == 'reschedule'
        ? await _selectTime(room: item['conversation_id'] as String, current: item)
        : <String, dynamic>{};
    if (extra == null || !mounted) return;
    if (action == 'cancel') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Cancel this consultation?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep appointment')),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cancel consultation'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await _submit('/appointments/${item['id']}/$action', {'version': item['version'], ...extra});
  }

  Future<void> _submit(String path, Json body) async {
    try {
      await widget.session.api.request('POST', path, body: body);
      if (mounted) await _refresh();
    } catch (error) {
      if (mounted) connectNotice(context, connectError(error));
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _refresh,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        Text('Consultations', style: connectTitle(context, 43)),
        const SizedBox(height: 8),
        const Text('Request a time with a coaching contact. Times are displayed in your device’s time zone.'),
        const SizedBox(height: 15),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.tonalIcon(
            onPressed: _new,
            icon: const Icon(Icons.add),
            label: const Text('Request a consultation'),
          ),
        ),
        const SizedBox(height: 18),
        FutureBuilder<dynamic>(
          future: _items,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Column(
                children: [
                  Text(connectError(snapshot.error!)),
                  TextButton(onPressed: _refresh, child: const Text('Retry')),
                ],
              );
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final entries = jsonRows(
              snapshot.data,
            ).where((row) => widget.appointment == null || row['id'] == widget.appointment).toList();
            if (entries.isEmpty) {
              return const Padding(
                padding: EdgeInsets.only(top: 20),
                child: Text('No consultation requests to display.'),
              );
            }
            return Column(children: [for (final entry in entries) _entry(entry)]);
          },
        ),
      ],
    ),
  );

  Widget _entry(Json item) {
    final start = DateTime.parse(item['starts_at'] as String).toLocal();
    final end = DateTime.parse(item['ends_at'] as String).toLocal();
    final status = item['status'] as String;
    final mine = item['mine'] as bool;
    final editable = status != 'canceled' && start.isAfter(DateTime.now());
    final canCall =
        connectCallingSupported &&
        status == 'confirmed' &&
        DateTime.now().isAfter(start.subtract(const Duration(minutes: 10))) &&
        DateTime.now().isBefore(end);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(status == 'confirmed' ? Icons.event_available_outlined : Icons.event_outlined),
      title: Text(item['peer_name'] as String? ?? 'Coaching consultation'),
      subtitle: Text(
        '${DateFormat.MMMEd().add_jm().format(start)} · ${end.difference(start).inMinutes} min\n${switch (status) {
          'confirmed' when !end.isAfter(DateTime.now()) => 'Past consultation',
          'confirmed' when !start.isAfter(DateTime.now()) => 'In progress',
          'confirmed' => 'Confirmed',
          'canceled' => 'Canceled',
          _ => mine ? 'Waiting for confirmation' : 'Confirmation requested',
        }}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canCall)
            IconButton(
              tooltip: 'Open consultation call',
              icon: const Icon(Icons.video_call_outlined),
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Consultation call')),
                    body: SafeArea(
                      child: ConnectCallPanel(
                        session: widget.session,
                        path: '/conversations/${item['conversation_id']}',
                        peer: item['peer_name'] as String? ?? 'Coaching contact',
                        appointment: item['id'] as String,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (editable)
            PopupMenuButton<String>(
              tooltip: 'Consultation options',
              onSelected: (action) => _update(item, action),
              itemBuilder: (_) => [
                if (status == 'requested' && !mine)
                  const PopupMenuItem(value: 'confirm', child: Text('Confirm time')),
                const PopupMenuItem(value: 'reschedule', child: Text('Propose a new time')),
                const PopupMenuItem(value: 'cancel', child: Text('Cancel consultation')),
              ],
            ),
        ],
      ),
    );
  }
}
