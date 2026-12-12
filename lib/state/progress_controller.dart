import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/formatters.dart';
import '../models/focus_session.dart';
import '../models/leaderboard_entry.dart';
import '../models/user_profile.dart';
import '../services/firestore_service.dart';

class StudyBadge {
  const StudyBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
    required this.unlocked,
    required this.progressLabel,
    required this.progressRatio,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final IconData icon;
  final bool unlocked;
  final String progressLabel;
  final double progressRatio;
}

class DailyStudyStat {
  const DailyStudyStat({
    required this.date,
    required this.dayLetter,
    required this.minutes,
    required this.isToday,
  });

  final DateTime date;
  final String dayLetter;
  final int minutes;
  final bool isToday;
}

class ProgressController extends ChangeNotifier {
  ProgressController({required this._firestoreService});

  final FirestoreService _firestoreService;

  StreamSubscription<UserProfile?>? _profileSub;
  StreamSubscription<List<FocusSession>>? _sessionsSub;

  String? _uid;
  UserProfile? _profile;
  List<FocusSession> _sessions = [];

  String? get currentUid => _uid;
  UserProfile? get profile => _profile;
  List<FocusSession> get sessions => _sessions;

  int get dailyGoalMinutes => _profile?.dailyGoalMinutes ?? 90;
  int get totalPoints => _profile?.totalPoints ?? 0;
  int get currentStreak => _profile?.currentStreak ?? 0;

  List<FocusSession> get todaySessions =>
      _sessions.where((s) => s.completedAt.isToday).toList();

  int get todayMinutes =>
      todaySessions.fold(0, (sum, s) => sum + s.durationMinutes);

  int get todaySessionCount => todaySessions.length;

  double get dailyGoalProgress {
    if (dailyGoalMinutes <= 0) return 0;
    return (todayMinutes / dailyGoalMinutes).clamp(0.0, 1.0);
  }

  bool get dailyChallengeCompleted => todaySessionCount >= 2;

  List<DailyStudyStat> get last7DaysStats => _buildDaysStats(7);

  int get last7DaysMinutes =>
      last7DaysStats.fold(0, (sum, d) => sum + d.minutes);

  List<DailyStudyStat> get last30DaysStats => _buildDaysStats(30);

  int get last30DaysMinutes =>
      last30DaysStats.fold(0, (sum, d) => sum + d.minutes);

  int get last30ActiveDaysCount =>
      last30DaysStats.where((d) => d.minutes > 0).length;

  List<DailyStudyStat> _buildDaysStats(int dayCount) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final totalsByDay = <String, int>{};

    for (final session in _sessions) {
      final d = session.completedAt;
      final key =
          DateFormat('yyyy-MM-dd').format(DateTime(d.year, d.month, d.day));
      totalsByDay[key] = (totalsByDay[key] ?? 0) + session.durationMinutes;
    }

    return List.generate(dayCount, (index) {
      final date = today.subtract(Duration(days: dayCount - 1 - index));
      final key = DateFormat('yyyy-MM-dd').format(date);
      final dayLetter = DateFormat('E').format(date).substring(0, 1);
      return DailyStudyStat(
        date: date,
        dayLetter: dayLetter,
        minutes: totalsByDay[key] ?? 0,
        isToday: index == dayCount - 1,
      );
    });
  }

  Map<String, int> get subjectBreakdownMinutes {
    final map = <String, int>{};
    for (final session in _sessions) {
      map[session.subjectTag] =
          (map[session.subjectTag] ?? 0) + session.durationMinutes;
    }
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map<String, int>.fromEntries(entries);
  }

  List<StudyBadge> buildBadges({
    required int favouritesCount,
    int extraSessions = 0,
    int extraMinutes = 0,
    int extraPoints = 0,
    int? overrideStreak,
  }) {
    final totalSessions = _sessions.length + extraSessions;
    final totalMinutes =
        _sessions.fold<int>(0, (sum, s) => sum + s.durationMinutes) +
            extraMinutes;
    final points = totalPoints + extraPoints;
    final streak = overrideStreak ?? currentStreak;
    final todayCount = todaySessionCount + extraSessions;

    return [
      StudyBadge(
        id: 'first_focus',
        title: 'First Focus',
        description: 'Complete your first focus session',
        category: 'Focus',
        icon: Icons.play_circle_outline_rounded,
        unlocked: totalSessions >= 1,
        progressLabel: '${totalSessions.clamp(0, 1)} / 1 session',
        progressRatio: (totalSessions / 1).clamp(0.0, 1.0),
      ),
      StudyBadge(
        id: 'daily_double',
        title: 'Daily Double',
        description: 'Complete 2 focus sessions in a single day',
        category: 'Focus',
        icon: Icons.flag_outlined,
        unlocked: todayCount >= 2,
        progressLabel: '${todayCount.clamp(0, 2)} / 2 today',
        progressRatio: (todayCount / 2).clamp(0.0, 1.0),
      ),
      StudyBadge(
        id: 'hour_hero',
        title: 'Deep Worker',
        description: 'Log 60 total minutes of focused study',
        category: 'Focus',
        icon: Icons.schedule_rounded,
        unlocked: totalMinutes >= 60,
        progressLabel: '${totalMinutes.clamp(0, 60)} / 60 min',
        progressRatio: (totalMinutes / 60).clamp(0.0, 1.0),
      ),
      StudyBadge(
        id: 'focus_veteran',
        title: 'Focus Veteran',
        description: 'Complete 5 focus sessions overall',
        category: 'Focus',
        icon: Icons.military_tech_outlined,
        unlocked: totalSessions >= 5,
        progressLabel: '${totalSessions.clamp(0, 5)} / 5 sessions',
        progressRatio: (totalSessions / 5).clamp(0.0, 1.0),
      ),
      StudyBadge(
        id: 'streak_3',
        title: '3-Day Streak',
        description: 'Study 3 days in a row',
        category: 'Consistency',
        icon: Icons.local_fire_department_rounded,
        unlocked: streak >= 3,
        progressLabel: '${streak.clamp(0, 3)} / 3 days',
        progressRatio: (streak / 3).clamp(0.0, 1.0),
      ),
      StudyBadge(
        id: 'streak_7',
        title: 'Week Warrior',
        description: 'Keep a 7-day study streak',
        category: 'Consistency',
        icon: Icons.workspace_premium_outlined,
        unlocked: streak >= 7,
        progressLabel: '${streak.clamp(0, 7)} / 7 days',
        progressRatio: (streak / 7).clamp(0.0, 1.0),
      ),
      StudyBadge(
        id: 'xp_200',
        title: 'Century Club',
        description: 'Earn 200 total XP points',
        category: 'Rewards',
        icon: Icons.bolt_rounded,
        unlocked: points >= 200,
        progressLabel: '${points.clamp(0, 200)} / 200 XP',
        progressRatio: (points / 200).clamp(0.0, 1.0),
      ),
      StudyBadge(
        id: 'explorer',
        title: 'Spot Finder',
        description: 'Save at least 1 favourite study place',
        category: 'Explorer',
        icon: Icons.bookmark_outline_rounded,
        unlocked: favouritesCount >= 1,
        progressLabel: '${favouritesCount.clamp(0, 1)} / 1 place',
        progressRatio: (favouritesCount / 1).clamp(0.0, 1.0),
      ),
    ];
  }

  void bindUser(String? uid) {
    if (_uid == uid) return;
    _uid = uid;
    _profileSub?.cancel();
    _sessionsSub?.cancel();
    _profile = null;
    _sessions = [];

    if (uid != null) {
      _profileSub = _firestoreService.watchUserProfile(uid).listen((p) {
        _profile = p;
        notifyListeners();
      });
      _sessionsSub = _firestoreService.watchSessions(uid).listen((items) {
        _sessions = items;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  Future<void> updateDailyGoal(int minutes) async {
    final uid = _uid;
    if (uid == null) return;
    await _firestoreService.updateDailyGoal(uid: uid, minutes: minutes);
  }

  Stream<List<LeaderboardEntry>> watchLeaderboard({int limit = 30}) {
    return _firestoreService.watchLeaderboard(limit: limit);
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    _sessionsSub?.cancel();
    super.dispose();
  }
}
