// Skin & Nutrition — Local State
// Separate from FitState: no private fields in normal Sync/ZIP, remote state, Watch, MCP, analytics or raw logs

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/skin_nutrition.dart';
import '../services/local_store.dart';
import '../services/skin_reminder.dart';

class SkinState extends ChangeNotifier {
  SkinState._();
  static final SkinState instance = SkinState._();

  static const _routineKey = 'skin_routine_v1';
  static const _setupKey = 'skin_setup_v1';
  static const _savedKey = 'skin_saved_v1';
  static const _completionsKey = 'skin_completions_v1';
  static const _pausesKey = 'skin_pauses_v1';
  static const _feedbackKey = 'skin_feedback_v1';
  static const _resumeKey = 'skin_resume_v1';
  static const _reminderKey = 'skin_reminder_v1';

  bool _loaded = false;
  Future<void>? _loading;
  Future<void> _writes = Future.value();
  static const _keys = [
    _routineKey,
    _setupKey,
    _savedKey,
    _completionsKey,
    _pausesKey,
    _feedbackKey,
    _resumeKey,
    _reminderKey,
  ];

  // User routine
  UserRoutine? _routine;
  UserRoutine? get routine => _routine;

  // Setup answers
  RoutineSetup _setup = const RoutineSetup();
  RoutineSetup get setup => _setup;

  // Saved lessons (bookmarks)
  final Map<String, SavedLesson> _saved = {};
  Map<String, SavedLesson> get saved => Map.unmodifiable(_saved);

  // Completion tracking: date -> period -> stepId -> status
  final Map<String, Map<String, Map<String, StepStatus>>> _completions = {};
  // Key format: 'YYYY-MM-DD' -> 'AM'/'PM' -> stepId -> StepStatus

  // Paused steps (irritation feedback)
  final Set<String> _pausedStepIds = {};
  Set<String> get pausedStepIds => Set.unmodifiable(_pausedStepIds);

  // Feedback history
  final List<FeedbackRecord> _feedback = [];
  List<FeedbackRecord> get feedback => List.unmodifiable(_feedback);

  // Resume position: lessonId -> SavedLesson
  final Map<String, SavedLesson> _resume = {};

  // Routine reminder preference (local only, never synced)
  bool _reminderEnabled = false;
  int _reminderAmMinute = 8 * 60;
  int _reminderPmMinute = 20 * 60;
  bool get reminderEnabled => _reminderEnabled;
  int get reminderAmMinute => _reminderAmMinute;
  int get reminderPmMinute => _reminderPmMinute;

  // Current lesson being viewed/guided
  String? _activeLessonId;
  int? _activeChapterIndex;
  int? _activePositionMs;
  String? get activeLessonId => _activeLessonId;
  int? get activeChapterIndex => _activeChapterIndex;
  int? get activePositionMs => _activePositionMs;

  bool get isLoaded => _loaded;

  /// Initialize from local store
  Future<void> load() => _loaded ? Future.value() : _loading ??= _load().whenComplete(() => _loading = null);

  Future<void> _load() async {
    await Store.instance.init();
    final prefs = Store.instance.prefs;
    if (kIsWeb || prefs == null) {
      // Remove persisted data from pre-session-only web builds without reading it.
      if (prefs != null) {
        for (final key in _keys) {
          await prefs.remove(key);
        }
      }
      _loaded = true;
      return;
    }

    // Load routine
    String? read(String key) => switch (prefs.get(key)) {
      final String value => value,
      _ => null,
    };

    final routineJson = read(_routineKey);
    if (routineJson != null && routineJson.isNotEmpty) {
      try {
        _routine = UserRoutine.fromJson(jsonDecode(routineJson) as Map<String, dynamic>);
      } catch (_) {}
    }

    // Load setup
    final setupJson = read(_setupKey);
    if (setupJson != null && setupJson.isNotEmpty) {
      try {
        _setup = RoutineSetup.fromJson(jsonDecode(setupJson) as Map<String, dynamic>);
      } catch (_) {}
    }

    // Load saved lessons
    final savedJson = read(_savedKey);
    if (savedJson != null && savedJson.isNotEmpty) {
      try {
        final map = jsonDecode(savedJson) as Map<String, dynamic>;
        _saved.clear();
        _saved.addAll(map.map((k, v) => MapEntry(k, SavedLesson.fromJson(v as Map<String, dynamic>))));
      } catch (_) {}
    }

    // Load completions
    final completionsJson = read(_completionsKey);
    if (completionsJson != null && completionsJson.isNotEmpty) {
      try {
        final map = jsonDecode(completionsJson) as Map<String, dynamic>;
        _completions.clear();
        _completions.addAll(
          map.map(
            (date, periods) => MapEntry(
              date,
              (periods as Map<String, dynamic>).map(
                (period, steps) => MapEntry(
                  period,
                  (steps as Map<String, dynamic>).map(
                    (stepId, status) => MapEntry(stepId, StepStatus.values.byName(status)),
                  ),
                ),
              ),
            ),
          ),
        );
      } catch (_) {}
    }

    // Load paused steps
    final pausesJson = read(_pausesKey);
    if (pausesJson != null && pausesJson.isNotEmpty) {
      try {
        final list = jsonDecode(pausesJson) as List;
        _pausedStepIds.addAll(list.cast<String>());
      } catch (_) {}
    }

    // Load feedback
    final feedbackJson = read(_feedbackKey);
    if (feedbackJson != null && feedbackJson.isNotEmpty) {
      try {
        final list = jsonDecode(feedbackJson) as List;
        _feedback.clear();
        _feedback.addAll(list.map((e) => FeedbackRecord.fromJson(e as Map<String, dynamic>)));
      } catch (_) {}
    }

    // Load resume positions
    final resumeJson = read(_resumeKey);
    if (resumeJson != null && resumeJson.isNotEmpty) {
      try {
        final map = jsonDecode(resumeJson) as Map<String, dynamic>;
        _resume.clear();
        _resume.addAll(map.map((k, v) => MapEntry(k, SavedLesson.fromJson(v as Map<String, dynamic>))));
      } catch (_) {}
    }

    // Load routine reminder preference
    final reminderJson = read(_reminderKey);
    if (reminderJson != null && reminderJson.isNotEmpty) {
      try {
        final map = jsonDecode(reminderJson) as Map<String, dynamic>;
        _reminderEnabled = map['enabled'] as bool? ?? false;
        _reminderAmMinute = (map['amMinute'] as int? ?? 8 * 60).clamp(0, 1439);
        _reminderPmMinute = (map['pmMinute'] as int? ?? 20 * 60).clamp(0, 1439);
      } catch (_) {}
    }

    _loaded = true;
    notifyListeners();
  }

  /// Persist all state
  Future<void> _persist() => _queueWrite(_write);

  Future<void> _queueWrite(Future<void> Function() operation) =>
      _writes = _writes.catchError((Object _) {}).then((_) => operation());

  Future<void> _write() async {
    if (kIsWeb) return;
    final prefs = Store.instance.prefs;
    if (prefs == null) return;

    if (_routine != null) {
      await prefs.setString(_routineKey, jsonEncode(_routine!.toJson()));
    } else {
      await prefs.remove(_routineKey);
    }

    await prefs.setString(_setupKey, jsonEncode(_setup.toJson()));

    await prefs.setString(_savedKey, jsonEncode(_saved.map((k, v) => MapEntry(k, v.toJson()))));

    await prefs.setString(
      _completionsKey,
      jsonEncode(
        _completions.map(
          (date, periods) => MapEntry(
            date,
            periods.map(
              (period, steps) =>
                  MapEntry(period, steps.map((stepId, status) => MapEntry(stepId, status.name))),
            ),
          ),
        ),
      ),
    );

    await prefs.setString(_pausesKey, jsonEncode(_pausedStepIds.toList()));

    await prefs.setString(_feedbackKey, jsonEncode(_feedback.map((e) => e.toJson()).toList()));

    await prefs.setString(_resumeKey, jsonEncode(_resume.map((k, v) => MapEntry(k, v.toJson()))));

    await prefs.setString(
      _reminderKey,
      jsonEncode({'enabled': _reminderEnabled, 'amMinute': _reminderAmMinute, 'pmMinute': _reminderPmMinute}),
    );
  }

  // ========== ROUTINE MANAGEMENT ==========

  /// Save a new routine (replaces existing)
  Future<void> saveRoutine(UserRoutine routine, {RoutineSetup? setup}) async {
    _routine = routine;
    if (setup != null) _setup = setup;
    await _persist();
    notifyListeners();
  }

  /// Clear routine
  Future<void> clearRoutine() async {
    _routine = null;
    _reminderEnabled = false;
    await SkinReminder.instance.cancel();
    await _persist();
    notifyListeners();
  }

  /// Update setup answers
  Future<void> updateSetup(RoutineSetup setup) async {
    _setup = setup;
    await _persist();
    notifyListeners();
  }

  /// Update the local routine reminder preference. Scheduling is done by
  /// SkinReminder, which calls this first and then reschedules.
  Future<void> updateReminder({required bool enabled, required int amMinute, required int pmMinute}) async {
    _reminderEnabled = enabled;
    _reminderAmMinute = amMinute.clamp(0, 1439);
    _reminderPmMinute = pmMinute.clamp(0, 1439);
    await _persist();
    notifyListeners();
  }

  // ========== COMPLETION TRACKING ==========

  /// Get completion status for a step on a specific day/period
  StepStatus getStatus(DateTime day, String period, String stepId) {
    final key = _dayKey(day);
    return _completions[key]?[period]?[stepId] ?? StepStatus.ready;
  }

  /// Mark step as done
  Future<void> markDone(DateTime day, String period, String stepId) async {
    final key = _dayKey(day);
    _completions.putIfAbsent(key, () => {}).putIfAbsent(period, () => {})[stepId] = StepStatus.done;
    await _persist();
    notifyListeners();
  }

  /// Mark step as skipped (today only)
  Future<void> markSkipped(DateTime day, String period, String stepId) async {
    final key = _dayKey(day);
    _completions.putIfAbsent(key, () => {}).putIfAbsent(period, () => {})[stepId] = StepStatus.skipped;
    await _persist();
    notifyListeners();
  }

  /// Undo completion/skip (back to ready)
  Future<void> undoStep(DateTime day, String period, String stepId) async {
    final key = _dayKey(day);
    _completions[key]?[period]?.remove(stepId);
    if (_completions[key]?[period]?.isEmpty == true) {
      _completions[key]?.remove(period);
    }
    if (_completions[key]?.isEmpty == true) {
      _completions.remove(key);
    }
    await _persist();
    notifyListeners();
  }

  /// Get all completions for a day
  Map<String, Map<String, StepStatus>> getDayCompletions(DateTime day) {
    final key = _dayKey(day);
    return Map.unmodifiable(_completions[key] ?? {});
  }

  List<DateTime> get completionDates =>
      _completions.keys.map(DateTime.tryParse).whereType<DateTime>().toList()..sort((a, b) => b.compareTo(a));

  /// Get completion counts for a day/period
  ({int done, int skipped, int total}) getPeriodStats(DateTime day, String period, List<RoutineStep> steps) {
    final dayData = _completions[_dayKey(day)]?[period] ?? {};
    int done = 0, skipped = 0;
    for (final step in steps) {
      final status = dayData[step.id];
      if (status == StepStatus.done) {
        done++;
      } else if (status == StepStatus.skipped) {
        skipped++;
      }
    }
    return (done: done, skipped: skipped, total: steps.length);
  }

  // ========== PAUSED STEPS (IRRITATION) ==========

  /// Pause a step immediately (from irritation feedback)
  Future<void> pauseStep(String stepId) async {
    _pausedStepIds.add(stepId);
    await _persist();
    notifyListeners();
  }

  /// Resume a paused step
  Future<void> resumeStep(String stepId) async {
    _pausedStepIds.remove(stepId);
    await _persist();
    notifyListeners();
  }

  /// Check if step is paused
  bool isPaused(String stepId) => _pausedStepIds.contains(stepId);

  // ========== FEEDBACK ==========

  /// Record feedback
  Future<void> recordFeedback(FeedbackRecord record) async {
    _feedback.insert(0, record);
    if (_feedback.length > 100) _feedback.removeRange(100, _feedback.length);
    await _persist();
    notifyListeners();
  }

  // ========== SAVED LESSONS ==========

  /// Toggle save/unsave a lesson
  Future<void> toggleSaved(String lessonId, {int? chapterIndex, int? positionMs, int? revision}) async {
    if (_saved.containsKey(lessonId)) {
      _saved.remove(lessonId);
    } else {
      _saved[lessonId] = SavedLesson(
        lessonId: lessonId,
        savedAt: DateTime.now(),
        chapterIndex: chapterIndex,
        positionMs: positionMs,
        revision: revision,
      );
    }
    await _persist();
    notifyListeners();
  }

  /// Check if lesson is saved
  bool isSaved(String lessonId) => _saved.containsKey(lessonId);

  /// Update resume position for a lesson
  Future<void> updateResume(String lessonId, {int? chapterIndex, int? positionMs, int? revision}) async {
    _resume[lessonId] = SavedLesson(
      lessonId: lessonId,
      savedAt: DateTime.now(),
      chapterIndex: chapterIndex,
      positionMs: positionMs,
      revision: revision,
    );
    await _persist();
    // Don't notify for resume updates (high frequency)
  }

  /// Get resume position
  SavedLesson? getResume(String lessonId) => _resume[lessonId];

  /// Get all resume positions (for display in saved/resume section)
  Map<String, SavedLesson> get resumePositions => Map.unmodifiable(_resume);

  // ========== ACTIVE LESSON TRACKING ==========

  void setActiveLesson(String? lessonId, {int? chapterIndex, int? positionMs}) {
    _activeLessonId = lessonId;
    _activeChapterIndex = chapterIndex;
    _activePositionMs = positionMs;
    notifyListeners();
  }

  void clearActiveLesson() {
    _activeLessonId = null;
    _activeChapterIndex = null;
    _activePositionMs = null;
    notifyListeners();
  }

  // ========== HELPERS ==========

  String _dayKey(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  /// Full wipe — for privacy/export compliance
  Future<void> wipeAll() async {
    await load();
    await _queueWrite(() async {
      _reminderEnabled = false;
      _reminderAmMinute = 480;
      _reminderPmMinute = 1200;
      _routine = null;
      _setup = const RoutineSetup();
      _saved.clear();
      _completions.clear();
      _pausedStepIds.clear();
      _feedback.clear();
      _resume.clear();
      _activeLessonId = null;
      _activeChapterIndex = null;
      _activePositionMs = null;
      final prefs = Store.instance.prefs;
      try {
        for (final key in _keys) {
          await prefs?.remove(key);
        }
      } finally {
        await SkinReminder.instance.cancel();
      }
    });
    notifyListeners();
  }

  /// Export for deliberate user export (not in normal sync)
  Map<String, dynamic> exportData() => {
    'schema': 1,
    'reminder': {'enabled': _reminderEnabled, 'amMinute': _reminderAmMinute, 'pmMinute': _reminderPmMinute},
    'routine': _routine?.toJson(),
    'setup': _setup.toJson(),
    'saved': _saved.map((k, v) => MapEntry(k, v.toJson())),
    'completions': _completions.map(
      (date, periods) => MapEntry(
        date,
        periods.map(
          (period, steps) => MapEntry(period, steps.map((stepId, status) => MapEntry(stepId, status.name))),
        ),
      ),
    ),
    'pausedSteps': _pausedStepIds.toList(),
    'feedback': _feedback.map((e) => e.toJson()).toList(),
    'resume': _resume.map((k, v) => MapEntry(k, v.toJson())),
  };
}

/// Feedback record
@immutable
class FeedbackRecord {
  const FeedbackRecord({required this.stepId, required this.kind, required this.at, this.note});

  final String stepId;
  final FeedbackKind kind;
  final DateTime at;
  final String? note;

  Map<String, dynamic> toJson() => {
    'stepId': stepId,
    'kind': kind.name,
    'at': at.toIso8601String(),
    if (note != null) 'note': note,
  };

  factory FeedbackRecord.fromJson(Map<String, dynamic> j) => FeedbackRecord(
    stepId: j['stepId'] as String,
    kind: FeedbackKind.values.byName(j['kind'] as String),
    at: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
    note: j['note'] as String?,
  );
}

// Extension for UserRoutine serialization
extension RoutineSetupX on RoutineSetup {
  Map<String, dynamic> toJson() => {
    'skinType': skinType,
    'sensitivity': sensitivity,
    'ageRange': ageRange,
    'amTimeMinutes': amTimeMinutes,
    'pmTimeMinutes': pmTimeMinutes,
    'dietaryRestrictions': dietaryRestrictions,
    'allergies': allergies,
    'medicationNotes': medicationNotes,
    'completedAt': completedAt?.toIso8601String(),
  };
}

extension SavedLessonX on SavedLesson {
  Map<String, dynamic> toJson() => {
    'lessonId': lessonId,
    'savedAt': savedAt.toIso8601String(),
    'chapterIndex': chapterIndex,
    'positionMs': positionMs,
    'revision': revision,
  };
}
