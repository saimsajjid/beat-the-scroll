import 'package:cloud_firestore/cloud_firestore.dart';

class FocusSession {
  const FocusSession({
    required this.id,
    required this.durationMinutes,
    required this.elapsedSeconds,
    required this.pointsEarned,
    required this.startedAt,
    required this.completedAt,
    required this.deviceId,
    required this.appSwitches,
    this.subjectTag = 'Study',
  });

  final String id;
  final int durationMinutes;
  final int elapsedSeconds;
  final int pointsEarned;
  final DateTime startedAt;
  final DateTime completedAt;
  final String deviceId;
  final int appSwitches;
  final String subjectTag;

  static int calculatePoints(int durationMinutes) {
    if (durationMinutes <= 1) return 10;
    return durationMinutes * 2;
  }

  factory FocusSession.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final startedRaw = data['startedAt'];
    final completedRaw = data['completedAt'];
    return FocusSession(
      id: doc.id,
      durationMinutes: (data['durationMinutes'] as num?)?.toInt() ?? 25,
      elapsedSeconds: (data['elapsedSeconds'] as num?)?.toInt() ?? 1500,
      pointsEarned: (data['pointsEarned'] as num?)?.toInt() ?? 0,
      startedAt: startedRaw is Timestamp ? startedRaw.toDate() : DateTime.now(),
      completedAt:
          completedRaw is Timestamp ? completedRaw.toDate() : DateTime.now(),
      deviceId: (data['deviceId'] as String?) ?? '',
      appSwitches: (data['appSwitches'] as num?)?.toInt() ?? 0,
      subjectTag: (data['subjectTag'] as String?)?.trim().isNotEmpty == true
          ? (data['subjectTag'] as String).trim()
          : 'Study',
    );
  }
}
