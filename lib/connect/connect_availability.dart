import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import '../theme/app_colors.dart';
import 'connect_api.dart';
import 'connect_entry.dart';
import 'connect_session.dart';

class _Window {
  _Window(this.weekday, this.start, this.end);
  final int weekday;
  int start;
  int end;
}

/// Structured weekly availability for an approved trainer.
class ConnectAvailability extends StatefulWidget {
  const ConnectAvailability({super.key, required this.session});

  final ConnectSession session;

  @override
  State<ConnectAvailability> createState() => _ConnectAvailabilityState();
}

class _ConnectAvailabilityState extends State<ConnectAvailability> {
  final _zone = TextEditingController();
  final _windows = <_Window>[];
  final _blocked = <String>{};
  int _minutes = 45;
  int _buffer = 10;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  static const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _zone.dispose();
    super.dispose();
  }

  String get _deviceZone {
    try {
      return tz.local.name;
    } catch (_) {
      return 'UTC';
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.session.api.request('GET', '/trainer/availability') as Json;
      if (!mounted) return;
      setState(() {
        _zone.text = data['timezone'] as String? ?? 'UTC';
        _minutes = (data['appointment_minutes'] as num?)?.toInt() ?? 45;
        _buffer = (data['appointment_buffer'] as num?)?.toInt() ?? 10;
        _windows
          ..clear()
          ..addAll(jsonRows(data['windows'] ?? []).map((row) => _Window(
            (row['weekday'] as num).toInt(),
            (row['start'] as num).toInt(),
            (row['end'] as num).toInt(),
          )));
        _blocked
          ..clear()
          ..addAll(jsonRows(data['exceptions'] ?? [])
              .where((row) => row['start'] == null)
              .map((row) => row['day'] as String));
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = connectError(error);
          _loading = false;
        });
      }
    }
  }

  String _clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  Future<void> _addWindow(int weekday) async {
    final start = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
    if (!mounted || start == null) return;
    final end = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (start.hour + 2) % 24, minute: start.minute),
    );
    if (!mounted || end == null) return;
    final from = start.hour * 60 + start.minute;
    final to = end.hour * 60 + end.minute;
    if (to <= from) {
      connectNotice(context, 'The end time must be after the start time.');
      return;
    }
    setState(() => _windows.add(_Window(weekday, from, to)));
  }

  Future<void> _blockDate() async {
    final today = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 365)),
    );
    if (!mounted || date == null) return;
    final key = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    setState(() => _blocked.add(key));
  }

  Future<void> _save() async {
    if (_saving) return;
    final zone = _zone.text.trim();
    if (zone.isEmpty) {
      connectNotice(context, 'Enter a time zone.');
      return;
    }
    for (var day = 1; day <= 7; day++) {
      final ranges = _windows.where((window) => window.weekday == day).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      for (var i = 1; i < ranges.length; i++) {
        if (ranges[i].start < ranges[i - 1].end) {
          connectNotice(context, '${_days[day - 1]} has overlapping hours.');
          return;
        }
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.session.api.request('PUT', '/trainer/availability', body: {
        'timezone': zone,
        'appointmentMinutes': _minutes,
        'appointmentBuffer': _buffer,
        'windows': [
          for (final window in _windows)
            {'weekday': window.weekday, 'start': window.start, 'end': window.end},
        ],
        'exceptions': [
          for (final day in _blocked.toList()..sort()) {'day': day},
        ],
      });
      if (mounted) connectNotice(context, 'Availability saved.');
    } catch (error) {
      if (mounted) setState(() => _error = connectError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Scaffold(
      appBar: AppBar(title: const Text('Weekly availability')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _windows.isEmpty && _zone.text.isEmpty
            ? Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!),
                  TextButton(onPressed: _load, child: const Text('Retry')),
                ]),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
                children: [
                  Text(
                    'Clients only see consultation times inside these hours. Times are in your time zone.',
                    style: TextStyle(color: gc.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _zone,
                    decoration: InputDecoration(
                      labelText: 'Time zone',
                      helperText: 'IANA name, for example Asia/Kolkata',
                      suffixIcon: TextButton(
                        onPressed: () => setState(() => _zone.text = _deviceZone),
                        child: const Text('Device'),
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _minutes,
                          decoration: const InputDecoration(labelText: 'Consultation', border: OutlineInputBorder()),
                          items: [
                            for (final value in [15, 30, 45, 60, 90])
                              DropdownMenuItem(value: value, child: Text('$value min')),
                          ],
                          onChanged: (value) => setState(() => _minutes = value ?? _minutes),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _buffer,
                          decoration: const InputDecoration(labelText: 'Buffer', border: OutlineInputBorder()),
                          items: [
                            for (final value in [0, 5, 10, 15, 30])
                              DropdownMenuItem(value: value, child: Text('$value min')),
                          ],
                          onChanged: (value) => setState(() => _buffer = value ?? _buffer),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  for (var day = 1; day <= 7; day++) _daySection(day),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Blocked dates', style: Theme.of(context).textTheme.titleMedium),
                      ),
                      TextButton.icon(
                        onPressed: _blockDate,
                        icon: const Icon(Icons.event_busy_outlined, size: 18),
                        label: const Text('Block'),
                      ),
                    ],
                  ),
                  if (_blocked.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('No blocked dates.', style: TextStyle(color: gc.textTertiary)),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final day in _blocked.toList()..sort())
                          InputChip(
                            label: Text(day),
                            onDeleted: () => setState(() => _blocked.remove(day)),
                          ),
                      ],
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                ],
              ),
      ),
      bottomNavigationBar: _loading
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  child: _saving
                      ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save availability'),
                ),
              ),
            ),
    );
  }

  Widget _daySection(int day) {
    final gc = context.gc;
    final windows = _windows.where((window) => window.weekday == day).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gc.border),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(_days[day - 1], style: TextStyle(fontWeight: FontWeight.w600, color: gc.text)),
                ),
                IconButton(
                  tooltip: 'Add hours',
                  onPressed: () => _addWindow(day),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                ),
              ],
            ),
            if (windows.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 0, 8, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('Day off', style: TextStyle(color: gc.textTertiary)),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 2, 8, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final window in windows)
                      InputChip(
                        label: Text('${_clock(window.start)} – ${_clock(window.end)}'),
                        onDeleted: () => setState(() => _windows.remove(window)),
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
