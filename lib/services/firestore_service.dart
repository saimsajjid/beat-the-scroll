import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/formatters.dart';
import '../models/focus_session.dart';
import '../models/leaderboard_entry.dart';
import '../models/place_review.dart';
import '../models/study_place.dart';
import '../models/user_profile.dart';

class SessionConflictException implements Exception {
  const SessionConflictException(this.message);
  final String message;

  @override
  String toString() => message;
}

class SessionCompletionResult {
  const SessionCompletionResult({
    required this.pointsAwarded,
    required this.alreadyRecorded,
    required this.newStreak,
  });

  final int pointsAwarded;
  final bool alreadyRecorded;
  final int newStreak;
}

class FirestoreService {
  FirestoreService({this._db});

  final FirebaseFirestore? _db;
  FirebaseFirestore get _instance => _db ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _instance.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> _leaderboardDoc(String uid) =>
      _instance.collection('leaderboard').doc(uid);

  Future<void> ensureUserProfile({
    required String uid,
    required String email,
    required String displayName,
  }) async {
    final ref = _userDoc(uid);
    final trimmedName = displayName.trim();
    final snapshot = await ref.get();
    var boardName = trimmedName.isEmpty ? 'Student' : trimmedName;
    var boardPoints = 0;
    var boardStreak = 0;

    if (!snapshot.exists) {
      await ref.set({
        'email': email.trim(),
        'displayName': boardName,
        'dailyGoalMinutes': 90,
        'totalPoints': 0,
        'currentStreak': 0,
        'lastStudyDay': null,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      final data = snapshot.data() ?? <String, dynamic>{};
      final existingName = ((data['displayName'] as String?) ?? '').trim();
      if (trimmedName.isNotEmpty &&
          trimmedName != 'Student' &&
          (existingName.isEmpty || existingName == 'Student')) {
        await ref.update({'displayName': trimmedName});
        boardName = trimmedName;
      } else if (existingName.isNotEmpty) {
        boardName = existingName;
      }
      boardPoints = (data['totalPoints'] as num?)?.toInt() ?? 0;
      boardStreak = (data['currentStreak'] as num?)?.toInt() ?? 0;
    }

    await _leaderboardDoc(uid).set(
      {
        'displayName': boardName,
        'totalPoints': boardPoints,
        'currentStreak': boardStreak,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Stream<UserProfile?> watchUserProfile(String uid) {
    return _userDoc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserProfile.fromDoc(doc);
    });
  }

  Future<void> updateDailyGoal({
    required String uid,
    required int minutes,
  }) async {
    await _userDoc(uid).set(
      {'dailyGoalMinutes': minutes.clamp(15, 480)},
      SetOptions(merge: true),
    );
  }

  /// Claims a single active-session lock on the user's profile so another
  /// logged-in device cannot farm concurrent XP sessions at the same time.
  Future<void> claimActiveSession({
    required String uid,
    required String sessionId,
    required String deviceId,
    bool forceTakeover = false,
  }) async {
    final ref = _userDoc(uid);
    await _instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data() ?? <String, dynamic>{};
      final active = data['activeSession'] as Map<String, dynamic>?;
      if (!forceTakeover && active != null) {
        final existingDevice = active['deviceId'] as String?;
        final existingSession = active['sessionId'] as String?;
        final startedRaw = active['startedAt'];
        final isFresh = startedRaw is Timestamp &&
            DateTime.now().difference(startedRaw.toDate()).inHours < 3;
        if (isFresh &&
            existingDevice != null &&
            existingDevice != deviceId &&
            existingSession != sessionId) {
          throw const SessionConflictException(
            'A focus session is already active on another device. End it there or tap "Switch to this device".',
          );
        }
      }

      tx.set(
        ref,
        {
          'activeSession': {
            'sessionId': sessionId,
            'deviceId': deviceId,
            'startedAt': FieldValue.serverTimestamp(),
          },
        },
        SetOptions(merge: true),
      );
    });
  }

  Future<void> releaseActiveSession({
    required String uid,
    required String sessionId,
  }) async {
    final ref = _userDoc(uid);
    await _instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final active = snap.data()?['activeSession'] as Map<String, dynamic>?;
      if (active != null && active['sessionId'] == sessionId) {
        tx.update(ref, {'activeSession': FieldValue.delete()});
      }
    });
  }

  /// Idempotent Firestore transaction:
  /// - Guarantees a sessionId can only earn XP once (no repeated XP exploit).
  /// - Updates totalPoints, currentStreak, and clears activeSession atomically.
  Future<SessionCompletionResult> completeSessionAndAwardPoints({
    required String uid,
    required String sessionId,
    required int durationMinutes,
    required int elapsedSeconds,
    required String deviceId,
    required int appSwitches,
    String subjectTag = 'Study',
  }) async {
    final requiredSeconds = durationMinutes * 60;
    if (elapsedSeconds < requiredSeconds) {
      throw StateError('Focus duration is not complete yet.');
    }

    final userRef = _userDoc(uid);
    final sessionRef = userRef.collection('sessions').doc(sessionId);
    final points = FocusSession.calculatePoints(durationMinutes);
    final todayKey = DateTime.now().formattedForBackend;
    final yesterdayKey =
        DateTime.now().subtract(const Duration(days: 1)).formattedForBackend;

    return _instance.runTransaction((tx) async {
      final existingSession = await tx.get(sessionRef);
      final userSnap = await tx.get(userRef);
      final userData = userSnap.data() ?? <String, dynamic>{};
      final currentStreak = (userData['currentStreak'] as num?)?.toInt() ?? 0;

      if (existingSession.exists) {
        return SessionCompletionResult(
          pointsAwarded: 0,
          alreadyRecorded: true,
          newStreak: currentStreak,
        );
      }

      final active = userData['activeSession'] as Map<String, dynamic>?;
      if (active != null &&
          active['deviceId'] != null &&
          active['deviceId'] != deviceId) {
        throw const SessionConflictException(
          'Session ownership moved to another device. Points were not awarded.',
        );
      }

      final lastDay = userData['lastStudyDay'] as String?;
      final int nextStreak;
      if (lastDay == todayKey) {
        nextStreak = currentStreak == 0 ? 1 : currentStreak;
      } else if (lastDay == yesterdayKey) {
        nextStreak = currentStreak + 1;
      } else {
        nextStreak = 1;
      }

      final currentPoints = (userData['totalPoints'] as num?)?.toInt() ?? 0;
      final newTotalPoints = currentPoints + points;
      final rawName = ((userData['displayName'] as String?) ?? '').trim();
      final resolvedName = rawName.isEmpty ? 'Student' : rawName;

      tx.set(sessionRef, {
        'durationMinutes': durationMinutes,
        'elapsedSeconds': elapsedSeconds,
        'pointsEarned': points,
        'deviceId': deviceId,
        'appSwitches': appSwitches,
        'subjectTag': subjectTag.trim().isEmpty ? 'Study' : subjectTag.trim(),
        'startedAt': Timestamp.fromDate(
          DateTime.now().subtract(Duration(seconds: elapsedSeconds)),
        ),
        'completedAt': FieldValue.serverTimestamp(),
      });

      tx.set(
        userRef,
        {
          'totalPoints': newTotalPoints,
          'currentStreak': nextStreak,
          'lastStudyDay': todayKey,
          'activeSession': FieldValue.delete(),
        },
        SetOptions(merge: true),
      );

      tx.set(
        _leaderboardDoc(uid),
        {
          'displayName': resolvedName,
          'totalPoints': newTotalPoints,
          'currentStreak': nextStreak,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      return SessionCompletionResult(
        pointsAwarded: points,
        alreadyRecorded: false,
        newStreak: nextStreak,
      );
    });
  }

  Stream<List<FocusSession>> watchSessions(String uid) {
    return _userDoc(uid)
        .collection('sessions')
        .orderBy('completedAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map(FocusSession.fromDoc).toList());
  }

  Stream<List<StudyPlace>> watchFavourites(String uid) {
    return _userDoc(uid)
        .collection('favourites')
        .orderBy('savedAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => StudyPlace.fromMap({...doc.data(), 'id': doc.id}))
              .toList(),
        );
  }

  Future<void> addFavourite({
    required String uid,
    required StudyPlace place,
  }) async {
    await _userDoc(uid).collection('favourites').doc(place.id).set({
      ...place.toMap(),
      'savedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeFavourite({
    required String uid,
    required String placeId,
  }) async {
    await _userDoc(uid).collection('favourites').doc(placeId).delete();
  }

  Stream<List<PlaceReview>> watchPlaceReviews(String placeId) {
    return _instance
        .collection('places')
        .doc(placeId)
        .collection('reviews')
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .map((snap) => snap.docs.map(PlaceReview.fromDoc).toList());
  }

  Future<void> submitReview({
    required String placeId,
    required String placeName,
    required String uid,
    required String authorName,
    required int rating,
    required String comment,
  }) async {
    final trimmedComment = comment.trim();
    if (rating < 1 || rating > 5) {
      throw ArgumentError('Select a rating between 1 and 5 stars.');
    }
    if (trimmedComment.length < 3) {
      throw ArgumentError('Write at least 3 characters in your review.');
    }

    await _instance
        .collection('places')
        .doc(placeId)
        .collection('reviews')
        .doc(uid)
        .set({
      'placeId': placeId,
      'placeName': placeName,
      'uid': uid,
      'authorName': authorName.trim().isEmpty ? 'Student' : authorName.trim(),
      'rating': rating,
      'comment': trimmedComment,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<LeaderboardEntry>> watchLeaderboard({int limit = 30}) {
    return _instance
        .collection('leaderboard')
        .orderBy('totalPoints', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(LeaderboardEntry.fromDoc).toList());
  }
}
