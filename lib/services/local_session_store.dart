import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class SavedTimerSnapshot {
  const SavedTimerSnapshot({
    required this.uid,
    required this.sessionId,
    required this.targetMinutes,
    required this.elapsedSeconds,
    required this.appSwitches,
    required this.startedAt,
    required this.wasRunning,
    this.subjectTag = 'Study',
  });

  final String uid;
  final String sessionId;
  final int targetMinutes;
  final int elapsedSeconds;
  final int appSwitches;
  final DateTime startedAt;
  final bool wasRunning;
  final String subjectTag;

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'sessionId': sessionId,
      'targetMinutes': targetMinutes,
      'elapsedSeconds': elapsedSeconds,
      'appSwitches': appSwitches,
      'startedAt': startedAt.toIso8601String(),
      'wasRunning': wasRunning,
      'subjectTag': subjectTag,
    };
  }

  static SavedTimerSnapshot? fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final uid = map['uid'] as String?;
      final sessionId = map['sessionId'] as String?;
      final startedAt = DateTime.tryParse((map['startedAt'] as String?) ?? '');
      if (uid == null || sessionId == null || startedAt == null) return null;
      return SavedTimerSnapshot(
        uid: uid,
        sessionId: sessionId,
        targetMinutes: (map['targetMinutes'] as num?)?.toInt() ?? 25,
        elapsedSeconds: (map['elapsedSeconds'] as num?)?.toInt() ?? 0,
        appSwitches: (map['appSwitches'] as num?)?.toInt() ?? 0,
        startedAt: startedAt,
        wasRunning: (map['wasRunning'] as bool?) ?? false,
        subjectTag: (map['subjectTag'] as String?) ?? 'Study',
      );
    } catch (_) {
      return null;
    }
  }
}

class LocalSessionStore {
  static const _deviceIdKey = 'bts_device_id';
  static const _timerSnapshotKey = 'bts_active_timer_snapshot';
  static const _defaultMinutesKey = 'bts_default_focus_minutes';
  static const _lastCustomMinutesKey = 'bts_last_custom_minutes';
  static const _keepScreenOnKey = 'bts_keep_screen_on';
  static const _uuid = Uuid();

  Future<int> getDefaultDurationMinutes() async {
    final prefs = await SharedPreferences.getInstance();
    final val = prefs.getInt(_defaultMinutesKey);
    if (val == null || val < 1 || val > 480) return 25;
    return val;
  }

  Future<void> setDefaultDurationMinutes(int minutes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_defaultMinutesKey, minutes.clamp(1, 480));
  }

  Future<int> getLastCustomMinutes() async {
    final prefs = await SharedPreferences.getInstance();
    final val = prefs.getInt(_lastCustomMinutesKey);
    if (val == null || val < 1 || val > 480) return 15;
    return val;
  }

  Future<void> setLastCustomMinutes(int minutes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastCustomMinutesKey, minutes.clamp(1, 480));
  }

  Future<bool> getKeepScreenOn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keepScreenOnKey) ?? false;
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keepScreenOnKey, enabled);
  }

  Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = _uuid.v4();
    await prefs.setString(_deviceIdKey, created);
    return created;
  }

  Future<void> saveTimerSnapshot(SavedTimerSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_timerSnapshotKey, jsonEncode(snapshot.toJson()));
  }

  Future<SavedTimerSnapshot?> loadTimerSnapshot(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final snapshot =
        SavedTimerSnapshot.fromJsonString(prefs.getString(_timerSnapshotKey));
    if (snapshot == null || snapshot.uid != uid) return null;
    return snapshot;
  }

  Future<void> clearTimerSnapshot() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_timerSnapshotKey);
  }
}
