import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.dailyGoalMinutes,
    required this.totalPoints,
    required this.currentStreak,
    this.lastStudyDay,
    this.activeSessionId,
    this.activeDeviceId,
    this.activeSessionStartedAt,
  });

  final String uid;
  final String email;
  final String displayName;
  final int dailyGoalMinutes;
  final int totalPoints;
  final int currentStreak;
  final String? lastStudyDay;
  final String? activeSessionId;
  final String? activeDeviceId;
  final DateTime? activeSessionStartedAt;

  factory UserProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final active = data['activeSession'] as Map<String, dynamic>?;
    final startedRaw = active?['startedAt'];
    DateTime? startedAt;
    if (startedRaw is Timestamp) {
      startedAt = startedRaw.toDate();
    }
    return UserProfile(
      uid: doc.id,
      email: (data['email'] as String?) ?? '',
      displayName: (data['displayName'] as String?) ?? 'Student',
      dailyGoalMinutes: (data['dailyGoalMinutes'] as num?)?.toInt() ?? 90,
      totalPoints: (data['totalPoints'] as num?)?.toInt() ?? 0,
      currentStreak: (data['currentStreak'] as num?)?.toInt() ?? 0,
      lastStudyDay: data['lastStudyDay'] as String?,
      activeSessionId: active?['sessionId'] as String?,
      activeDeviceId: active?['deviceId'] as String?,
      activeSessionStartedAt: startedAt,
    );
  }
}
