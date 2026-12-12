import 'dart:async';
import 'package:flutter/material.dart';
import '../core/formatters.dart';
import '../state/auth_controller.dart';
import '../state/focus_controller.dart';
import '../state/places_controller.dart';
import '../state/progress_controller.dart';
import '../widgets/floating_nav_bar.dart';
import 'favourites_screen.dart';
import 'focus_timer_screen.dart';
import 'home_dashboard_screen.dart';
import 'nearby_places_screen.dart';
import 'session_complete_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.authController,
    required this.focusController,
    required this.placesController,
    required this.progressController,
  });

  final AuthController authController;
  final FocusController focusController;
  final PlacesController placesController;
  final ProgressController progressController;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tabIndex = 0;
  int _lastCelebrationTick = 0;
  bool _exitArmed = false;
  Timer? _exitResetTimer;

  static const _destinations = <FloatingNavDestination>[
    FloatingNavDestination(label: 'Home', icon: Icons.home_rounded),
    FloatingNavDestination(label: 'Focus', icon: Icons.timer_rounded),
    FloatingNavDestination(label: 'Nearby', icon: Icons.place_rounded),
    FloatingNavDestination(label: 'Saved', icon: Icons.bookmark_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _lastCelebrationTick = widget.focusController.celebrationTick;
    widget.focusController.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _exitResetTimer?.cancel();
    widget.focusController.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _onFocusChanged() {
    final tick = widget.focusController.celebrationTick;
    final result = widget.focusController.lastCompletionResult;
    if (tick == _lastCelebrationTick || result == null || !mounted) return;
    _lastCelebrationTick = tick;

    final completedId = widget.focusController.lastCompletedSessionId;
    final alreadyInStream = completedId != null &&
        widget.progressController.sessions.any((s) => s.id == completedId);
    final extraSessions = alreadyInStream ? 0 : 1;
    final extraMinutes =
        alreadyInStream ? 0 : widget.focusController.lastCompletedMinutes;

    final totalMinutes = widget.focusController.lastCompletedMinutes;
    final favCount = widget.placesController.favourites.length;

    final todayKey = DateTime.now().formattedForBackend;
    final yesterdayKey =
        DateTime.now().subtract(const Duration(days: 1)).formattedForBackend;
    final lastDay = widget.progressController.profile?.lastStudyDay;
    final baseStreak = widget.progressController.currentStreak;
    final int expectedStreak;
    if (lastDay == todayKey) {
      expectedStreak = baseStreak == 0 ? 1 : baseStreak;
    } else if (lastDay == yesterdayKey) {
      expectedStreak = baseStreak + 1;
    } else {
      expectedStreak = 1;
    }
    final resolvedStreak =
        expectedStreak > result.newStreak ? expectedStreak : result.newStreak;

    final afterTodaySessions =
        widget.progressController.todaySessionCount + extraSessions;
    final afterTodayMinutes =
        widget.progressController.todayMinutes + extraMinutes;
    final beforeTodayMinutes =
        (afterTodayMinutes - totalMinutes).clamp(0, afterTodayMinutes);

    final beforeStreak = (resolvedStreak > 0 && afterTodaySessions <= 1)
        ? (resolvedStreak - 1).clamp(0, resolvedStreak)
        : resolvedStreak;

    final beforeBadges = widget.progressController.buildBadges(
      favouritesCount: favCount,
      extraSessions: alreadyInStream ? -1 : 0,
      extraMinutes: alreadyInStream ? -totalMinutes : 0,
      extraPoints: alreadyInStream ? -result.pointsAwarded : 0,
      overrideStreak: beforeStreak,
    );
    final beforeUnlockedIds = {
      for (final b in beforeBadges)
        if (b.unlocked) b.id,
    };

    final afterBadges = widget.progressController.buildBadges(
      favouritesCount: favCount,
      extraSessions: extraSessions,
      extraMinutes: extraMinutes,
      extraPoints: alreadyInStream ? 0 : result.pointsAwarded,
      overrideStreak: resolvedStreak,
    );

    final newlyUnlocked = afterBadges
        .where((b) => b.unlocked && !beforeUnlockedIds.contains(b.id))
        .toList();

    final locked = afterBadges.where((b) => !b.unlocked).toList()
      ..sort((a, b) => b.progressRatio.compareTo(a.progressRatio));
    final nextMilestone = locked.isEmpty ? null : locked.first;
    final unlockedCount = afterBadges.where((b) => b.unlocked).length;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SessionCompleteScreen.push(
        context,
        pointsAwarded: result.pointsAwarded,
        streak: resolvedStreak,
        durationMinutes: totalMinutes,
        subjectTag: widget.focusController.lastCompletedSubject,
        beforeTodayMinutes: beforeTodayMinutes,
        afterTodayMinutes: afterTodayMinutes,
        dailyGoalMinutes: widget.progressController.dailyGoalMinutes,
        todaySessionsCount: afterTodaySessions,
        newlyUnlockedBadges: newlyUnlocked,
        nextMilestone: nextMilestone,
        unlockedCount: unlockedCount,
        totalBadgesCount: afterBadges.length,
        progressController: widget.progressController,
        placesController: widget.placesController,
        onViewHome: () {
          if (mounted) _selectTab(0);
        },
      );
    });
  }

  void _selectTab(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tabIndex = index);
    if (index == 2 &&
        !widget.placesController.hasLoadedOnce &&
        !widget.placesController.isLoading) {
      widget.placesController.loadNearbyPlaces();
    }
  }

  void _handleBackAttempt() {
    if (_tabIndex != 0) {
      _selectTab(0);
      return;
    }

    setState(() => _exitArmed = true);
    _exitResetTimer?.cancel();
    _exitResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _exitArmed = false);
    });

    final activeTimer = widget.focusController.isRunning ||
        widget.focusController.isPaused;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          activeTimer
              ? 'Focus session active. Swipe back again to exit.'
              : 'Swipe back again to exit.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tabIndex == 0 && _exitArmed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackAttempt();
        }
      },
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: _tabIndex,
          children: [
            HomeDashboardScreen(
              authController: widget.authController,
              placesController: widget.placesController,
              progressController: widget.progressController,
              onOpenSaved: () => _selectTab(3),
            ),
            FocusTimerScreen(
              focusController: widget.focusController,
            ),
            NearbyPlacesScreen(
              placesController: widget.placesController,
              progressController: widget.progressController,
            ),
            FavouritesScreen(
              placesController: widget.placesController,
              progressController: widget.progressController,
              onExploreNearby: () => _selectTab(2),
            ),
          ],
        ),
        bottomNavigationBar: FloatingCapsuleNavBar(
          currentIndex: _tabIndex,
          onSelect: _selectTab,
          destinations: _destinations,
        ),
      ),
    );
  }
}
