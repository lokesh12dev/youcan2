import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Private member state for the care video library. Kept in its own keyset so
/// the legacy V20 lesson bookmarks and the 420-video care library do not
/// collide, while still being cleared and exported together from the privacy
/// menu.
const careSavedKey = 'care_videos_saved_v1';
const careResumeKey = 'care_videos_resume_v1';
const careRecentKey = 'care_videos_recent_v1';

class CareStore extends ChangeNotifier {
  CareStore._();

  static final CareStore instance = CareStore._();

  Set<String> _saved = {};
  List<String> _recent = const [];
  Map<String, int> _resume = const {};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  Set<String> get saved => _saved;
  List<String> get recent => _recent;
  Map<String, int> get resume => _resume;

  bool isSaved(String id) => _saved.contains(id);
  int resumeMs(String id) => _resume[id] ?? 0;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _saved = (prefs.getStringList(careSavedKey) ?? const []).toSet();
    _recent = prefs.getStringList(careRecentKey) ?? const [];
    try {
      final decoded = jsonDecode(prefs.getString(careResumeKey) ?? '{}');
      _resume = decoded is Map
          ? {
              for (final entry in decoded.entries)
                if (entry.key is String && entry.value is num) entry.key as String: (entry.value as num).toInt(),
            }
          : const {};
    } catch (_) {
      _resume = const {};
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> toggleSaved(String id) async {
    final updated = {..._saved};
    if (!updated.add(id)) updated.remove(id);
    _saved = updated;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(careSavedKey, updated.toList()..sort());
  }

  Future<void> markOpened(String id) async {
    final updated = [id, ..._recent.where((item) => item != id)].take(12).toList(growable: false);
    _recent = updated;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(careRecentKey, updated);
  }

  /// Persists playback position in milliseconds. Position updates are silent
  /// while a lesson plays; callers pass [notify] when the lesson closes so
  /// "Continue watching" reflects the latest position.
  Future<void> saveResume(String id, int milliseconds, {bool notify = false}) async {
    final updated = {..._resume, id: milliseconds < 0 ? 0 : milliseconds};
    _resume = updated;
    if (notify) notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(careResumeKey, jsonEncode(updated));
  }

  Future<void> clearPrivate() async {
    _saved = {};
    _recent = const [];
    _resume = const {};
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(careSavedKey);
    await prefs.remove(careResumeKey);
    await prefs.remove(careRecentKey);
  }

  Map<String, dynamic> exportData() => {
    'saved': _saved.toList()..sort(),
    'recent': _recent,
    'resume': _resume,
  };
}
