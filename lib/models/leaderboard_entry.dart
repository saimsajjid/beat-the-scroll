import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/formatters.dart';

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.uid,
    required this.displayName,
    required this.totalPoints,
    required this.currentStreak,
  });

  final String uid;
  final String displayName;
  final int totalPoints;
  final int currentStreak;

  factory LeaderboardEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return LeaderboardEntry(
      uid: doc.id,
      displayName: (data['displayName'] as String?).orPlaceholder('Student'),
      totalPoints: (data['totalPoints'] as num?)?.toInt() ?? 0,
      currentStreak: (data['currentStreak'] as num?)?.toInt() ?? 0,
    );
  }
}
