import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/youcan_app.dart';
import 'services/alarm_store.dart';
import 'services/auto_backup.dart';
import 'services/device_kind.dart';
import 'services/home_widget_bridge.dart';
import 'services/nutrition_widgets.dart';
import 'services/live_workout.dart';
import 'services/local_store.dart';
import 'services/media_store.dart';
import 'services/app_icon.dart';
import 'services/nfc_tags.dart';
import 'services/graphics_mode.dart';
import 'services/rest_alarm.dart';
import 'services/screen_awake.dart';
import 'services/skin_catalog.dart';
import 'services/skin_reminder.dart';
import 'state/skin_state.dart';
import 'state/fit_state.dart';
import 'services/quick_tiles.dart';
import 'services/watch_phone.dart';
import 'wear/wear_app.dart';
import 'wear/wear_surfaces.dart';
import 'wear/wear_sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  ));

  final watchCheck = DeviceKind.isWatch();
  await Future.wait([
    initializeDateFormatting(),
    Store.instance.init(),
    MediaStore.init(),
    AlarmStore.init(),
    RestAlarm.instance.init(),
  ]);
  GraphicsMode.load();
  AppIcon.load();
  fit.loadFromStore();
  NfcTags.load();
  fit.syncPhotoReminder();
  fit.syncMeasureReminder();
  fit.syncTrainReminder();

  final watch = await watchCheck;
  _onWatch = watch;
  fit.addListener(_sessionSideEffects);
  _sessionSideEffects();

  if (watch) {
    WearSurfaces.watch();
    unawaited(WearSync.instance.init());
    runApp(const WearApp());
    GraphicsMode.watchFirstFrame();
    return;
  }

  fit.onWidgetsShouldUpdate = HomeWidgetBridge.update;
  unawaited(_restoreRoutineReminders());
  NutritionWidgets.watch(HomeWidgetBridge.update);
  AutoBackup.instance.init();
  unawaited(WatchPhone.init());
  unawaited(QuickTiles.init());
  runApp(const YouCanApp());

  GraphicsMode.watchFirstFrame();
  WidgetsBinding.instance.addPostFrameCallback((_) => Timer(const Duration(seconds: 4), HomeWidgetBridge.update));
}

Future<void> _restoreRoutineReminders() async {
  try {
    await SkinState.instance.load();
    if (SkinState.instance.reminderEnabled) {
      await SkinCatalog.instance.load();
    }
    await SkinReminder.instance.sync();
  } catch (_) {
    await SkinReminder.instance.cancel();
  }
}

bool _onWatch = false;

void _sessionSideEffects() {
  if (!_onWatch) LiveWorkout.sync();
  final live = fit.isSessionActive && fit.session?.manual == false;
  ScreenAwake.keepOn(fit.keepScreenOn && live);
  if (_onWatch) ScreenAwake.ongoing(live ? (fit.session!.name ?? 'YouCan') : null);
}
