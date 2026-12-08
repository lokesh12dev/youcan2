// Skin & Nutrition — local routine reminders
// One notification per AM/PM period. No remote scheduling, no account data.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../l10n/l10n.dart';
import '../models/skin_nutrition.dart';
import '../state/skin_state.dart';
import 'notif_sound.dart';
import 'skin_catalog.dart';
import 'train_reminder.dart';

class SkinReminder {
  SkinReminder._();
  static final SkinReminder instance = SkinReminder._();

  static const _amId = 1070;
  static const _pmId = 1071;

  final _plugin = FlutterLocalNotificationsPlugin();
  static const _timeZone = MethodChannel('youcan/time_zone');
  Future<void> _queue = Future.value();

  Future<void> _serial(Future<void> Function() job) =>
      _queue = _queue.catchError((Object _) {}).then((_) => job());

  AndroidNotificationDetails get _android => AndroidNotificationDetails(
    NotifSound.channelOf('skin_reminder', SoundGroup.other),
    t.skinReminderNeutral,
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
    playSound: NotifSound.plays(SoundGroup.other),
    sound: NotifSound.soundOf(SoundGroup.other),
  );

  DarwinNotificationDetails get _darwin => const DarwinNotificationDetails(
    presentAlert: true,
    presentBanner: true,
    presentList: true,
    presentSound: true,
  );

  /// Cancel everything. Safe when notifications are unavailable.
  Future<void> cancel() => _serial(_cancel);

  Future<void> _cancel() async {
    if (kIsWeb) return;
    for (final id in const [_amId, _pmId]) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {}
    }
  }

  /// Rebuild both daily reminders from the current routine and pause state.
  /// Returns false only when the user asked for reminders and the device
  /// refused notification permission.
  Future<bool> sync({bool askPermission = false}) async {
    var granted = true;
    try {
      await _serial(() async {
        if (kIsWeb) {
          granted = false;
          return;
        }
        final state = SkinState.instance;
        final routine = state.routine;
        if (!state.reminderEnabled || routine == null) {
          await _cancel();
          return;
        }
        if (askPermission) {
          granted = await _requestPermission();
          if (!granted) {
            await _cancel();
            return;
          }
        }
        final am = _steps(routine, 'AM');
        final pm = _steps(routine, 'PM');
        await _cancel();
        if (am.isEmpty && pm.isEmpty) return;
        final zone = tz.getLocation((await _timeZone.invokeMethod<String>('local'))!);
        if (am.isNotEmpty) await _schedule(_amId, state.reminderAmMinute, zone);
        if (pm.isNotEmpty) await _schedule(_pmId, state.reminderPmMinute, zone);
      });
    } catch (_) {
      await cancel();
      return false;
    }
    return granted;
  }

  List<RoutineStep> _steps(UserRoutine routine, String period) => routine
      .stepsFor(period)
      .where(
        (s) =>
            !SkinState.instance.isPaused(s.id) &&
            (s.isPersonal || SkinCatalog.instance.allowsStep(s, schedule: true)),
      )
      .toList();

  Future<void> _schedule(int id, int minute, tz.Location zone) async {
    final now = tz.TZDateTime.now(zone);
    var day = tz.TZDateTime(zone, now.year, now.month, now.day, minute ~/ 60, minute % 60);
    if (!day.isAfter(now)) {
      day = tz.TZDateTime(zone, now.year, now.month, now.day + 1, minute ~/ 60, minute % 60);
    }
    await _plugin.zonedSchedule(
      id: id,
      title: t.skinReminderNeutral,
      body: null,
      scheduledDate: day,
      notificationDetails: NotificationDetails(android: _android, iOS: _darwin),
      androidScheduleMode: await reminderMode(_plugin),
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<bool> _requestPermission() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? true;
      }
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(alert: true, sound: true) ?? true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}

/// A wall-clock time in the device's current offset, used for tests.
tz.TZDateTime skinReminderAt(DateTime wallClock) => atLocal(wallClock);
