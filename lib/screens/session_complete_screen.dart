import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/bottom_padding.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../state/places_controller.dart';
import '../state/progress_controller.dart';
import '../widgets/focus_mascot.dart';
import '../widgets/tactile_box.dart';
import 'achievements_screen.dart';

class SessionCompleteScreen extends StatefulWidget {
  const SessionCompleteScreen({
    super.key,
    required this.pointsAwarded,
    required this.streak,
    required this.durationMinutes,
    required this.subjectTag,
    required this.beforeTodayMinutes,
    required this.afterTodayMinutes,
    required this.dailyGoalMinutes,
    required this.todaySessionsCount,
    required this.newlyUnlockedBadges,
    required this.nextMilestone,
    required this.unlockedCount,
    required this.totalBadgesCount,
    required this.progressController,
    required this.placesController,
    required this.onViewHome,
  });

  final int pointsAwarded;
  final int streak;
  final int durationMinutes;
  final String subjectTag;
  final int beforeTodayMinutes;
  final int afterTodayMinutes;
  final int dailyGoalMinutes;
  final int todaySessionsCount;
  final List<StudyBadge> newlyUnlockedBadges;
  final StudyBadge? nextMilestone;
  final int unlockedCount;
  final int totalBadgesCount;
  final ProgressController progressController;
  final PlacesController placesController;
  final VoidCallback onViewHome;

  static Future<void> push(
    BuildContext context, {
    required int pointsAwarded,
    required int streak,
    required int durationMinutes,
    required String subjectTag,
    required int beforeTodayMinutes,
    required int afterTodayMinutes,
    required int dailyGoalMinutes,
    required int todaySessionsCount,
    required List<StudyBadge> newlyUnlockedBadges,
    required StudyBadge? nextMilestone,
    required int unlockedCount,
    required int totalBadgesCount,
    required ProgressController progressController,
    required PlacesController placesController,
    required VoidCallback onViewHome,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    AppHaptics.medium();
    return Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => SessionCompleteScreen(
          pointsAwarded: pointsAwarded,
          streak: streak,
          durationMinutes: durationMinutes,
          subjectTag: subjectTag,
          beforeTodayMinutes: beforeTodayMinutes,
          afterTodayMinutes: afterTodayMinutes,
          dailyGoalMinutes: dailyGoalMinutes,
          todaySessionsCount: todaySessionsCount,
          newlyUnlockedBadges: newlyUnlockedBadges,
          nextMilestone: nextMilestone,
          unlockedCount: unlockedCount,
          totalBadgesCount: totalBadgesCount,
          progressController: progressController,
          placesController: placesController,
          onViewHome: onViewHome,
        ),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.06),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  State<SessionCompleteScreen> createState() => _SessionCompleteScreenState();
}

class _SessionCompleteScreenState extends State<SessionCompleteScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _confettiController;
  late final List<_ConfettiPiece> _pieces;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(42);
    const colors = [
      AppColors.orangeAccent,
      AppColors.blueAccent,
      AppColors.greenLive,
      AppColors.amberWarning,
      AppColors.ink,
    ];
    _pieces = List.generate(42, (i) {
      final angle = (i / 42) * 2 * math.pi + (rng.nextDouble() - 0.5) * 0.35;
      final speed = 110.0 + rng.nextDouble() * 170.0;
      return _ConfettiPiece(
        angle: angle,
        speed: speed,
        size: 5.0 + rng.nextDouble() * 5.5,
        color: colors[i % colors.length],
        isCircle: i % 3 == 0,
      );
    });

    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..forward();
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.dailyGoalMinutes <= 0 ? 60 : widget.dailyGoalMinutes;
    final beforeRatio = (widget.beforeTodayMinutes / goal).clamp(0.0, 1.0);
    final afterRatio = (widget.afterTodayMinutes / goal).clamp(0.0, 1.0);
    final goalReached = widget.afterTodayMinutes >= goal;
    final remainingMinutes = (goal - widget.afterTodayMinutes).clamp(0, goal);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _confettiController,
                builder: (_, _) => CustomPaint(
                  painter: _ConfettiPainter(
                    progress: _confettiController.value,
                    pieces: _pieces,
                  ),
                ),
              ),
            ),
          ),
          Column(
            children: [
              Expanded(
                child: SafeArea(
                  bottom: false,
                  child: Scrollbar(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Session Complete',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              IconButton(
                                tooltip: 'Close',
                                onPressed: () {
                                  AppHaptics.light();
                                  Navigator.of(context).pop();
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const FocusMascot(
                            size: 74,
                            mood: MascotMood.celebrating,
                          ),
                          const SizedBox(height: 14),
                          TweenAnimationBuilder<int>(
                            tween: IntTween(begin: 0, end: widget.pointsAwarded),
                            duration: const Duration(milliseconds: 650),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, _) {
                              return Text(
                                '+$value XP',
                                style: Theme.of(context)
                                    .textTheme
                                    .displayLarge
                                    ?.copyWith(
                                  fontSize: 42,
                                  color: AppColors.orangeAccent,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${widget.durationMinutes} min · ${widget.subjectTag}',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 22),

                          // Daily Goal Progress Card
                          TactileBox(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Daily study goal',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    Text(
                                      '${widget.afterTodayMinutes} / $goal min',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                        color: goalReached
                                            ? AppColors.greenSafe
                                            : AppColors.ink,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                TweenAnimationBuilder<double>(
                                  tween: Tween<double>(
                                    begin: beforeRatio,
                                    end: afterRatio,
                                  ),
                                  duration: const Duration(milliseconds: 700),
                                  curve: Curves.easeOutCubic,
                                  builder: (_, value, _) {
                                    return ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: value,
                                        minHeight: 10,
                                        backgroundColor: AppColors.surfaceGrey,
                                        color: goalReached
                                            ? AppColors.greenLive
                                            : AppColors.orangeAccent,
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  goalReached
                                      ? 'Daily target complete.'
                                      : '$remainingMinutes min left to reach today’s goal.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: goalReached
                                            ? AppColors.greenSafe
                                            : AppColors.textMuted,
                                        fontWeight: goalReached
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Streak & Sessions Today Row
                          Row(
                            children: [
                              Expanded(
                                child: TactileBox(
                                  shadowOffset: 0,
                                  borderWidth: 1.5,
                                  borderColor: AppColors.lineGrey,
                                  backgroundColor: AppColors.surfaceGrey,
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.local_fire_department_rounded,
                                        color: AppColors.orangeAccent,
                                        size: 22,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${widget.streak} day${widget.streak == 1 ? '' : 's'}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              'Study streak',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TactileBox(
                                  shadowOffset: 0,
                                  borderWidth: 1.5,
                                  borderColor: AppColors.lineGrey,
                                  backgroundColor: AppColors.surfaceGrey,
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.check_circle_outline_rounded,
                                        color: AppColors.blueAccent,
                                        size: 22,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${widget.todaySessionsCount}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              widget.todaySessionsCount == 1
                                                  ? 'Session today'
                                                  : 'Sessions today',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Newly Unlocked Badges OR Closest Next Milestone
                          if (widget.newlyUnlockedBadges.isNotEmpty)
                            TactileBox(
                              backgroundColor: AppColors.amberSoft,
                              shadowOffset: 2,
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.newlyUnlockedBadges.length == 1
                                        ? 'New milestone unlocked'
                                        : '${widget.newlyUnlockedBadges.length} new milestones unlocked',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(color: AppColors.ink),
                                  ),
                                  const SizedBox(height: 8),
                                  for (var i = 0;
                                      i < widget.newlyUnlockedBadges.length;
                                      i++) ...[
                                    if (i > 0) const SizedBox(height: 8),
                                    _BadgeHighlightRow(
                                      badge: widget.newlyUnlockedBadges[i],
                                      unlocked: true,
                                    ),
                                  ],
                                ],
                              ),
                            )
                          else if (widget.nextMilestone != null)
                            TactileBox(
                              backgroundColor: Colors.white,
                              shadowOffset: 0,
                              borderWidth: 1.5,
                              borderColor: AppColors.lineGrey,
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Next milestone',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(color: AppColors.ink),
                                      ),
                                      Text(
                                        widget.nextMilestone!.progressLabel,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                          color: AppColors.textMuted,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  _BadgeHighlightRow(
                                    badge: widget.nextMilestone!,
                                    unlocked: false,
                                  ),
                                  const SizedBox(height: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: widget.nextMilestone!.progressRatio,
                                      minHeight: 7,
                                      backgroundColor: AppColors.surfaceGrey,
                                      color: AppColors.blueAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 12),

                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                AppHaptics.selection();
                                AchievementsScreen.push(
                                  context,
                                  progressController: widget.progressController,
                                  placesController: widget.placesController,
                                );
                              },
                              icon: const Icon(
                                Icons.workspace_premium_outlined,
                                size: 19,
                              ),
                              label: Text(
                                'View All Achievements (${widget.unlockedCount}/${widget.totalBadgesCount})',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Sticky bottom actions
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  BottomPadding.of(context, minimum: 16),
                ),
                decoration: const BoxDecoration(
                  color: AppColors.canvas,
                  border: Border(
                    top: BorderSide(color: AppColors.lineGrey),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          AppHaptics.light();
                          Navigator.of(context).pop();
                        },
                        child: const Text('Done'),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () {
                        AppHaptics.selection();
                        Navigator.of(context).pop();
                        widget.onViewHome();
                      },
                      child: const Text('View Home Progress'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BadgeHighlightRow extends StatelessWidget {
  const _BadgeHighlightRow({
    required this.badge,
    required this.unlocked,
  });

  final StudyBadge badge;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: unlocked ? Colors.white : AppColors.surfaceGrey,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: unlocked ? AppColors.ink : AppColors.lineGrey,
              width: 1.5,
            ),
          ),
          child: Icon(
            badge.icon,
            size: 20,
            color: unlocked ? AppColors.orangeAccent : AppColors.textMuted,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                badge.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                badge.description,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConfettiPiece {
  const _ConfettiPiece({
    required this.angle,
    required this.speed,
    required this.size,
    required this.color,
    required this.isCircle,
  });

  final double angle;
  final double speed;
  final double size;
  final Color color;
  final bool isCircle;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.progress,
    required this.pieces,
  });

  final double progress;
  final List<_ConfettiPiece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final origin = Offset(size.width / 2, size.height * 0.22);
    final eased = Curves.easeOutCubic.transform(progress);
    final opacity = (1.0 - progress).clamp(0.0, 1.0);

    for (final p in pieces) {
      final distance = p.speed * eased * 1.45;
      final dx = origin.dx + math.cos(p.angle) * distance;
      final dy = origin.dy +
          math.sin(p.angle) * distance +
          (progress * progress * 85);
      final paint = Paint()
        ..color = p.color.withValues(alpha: opacity)
        ..style = PaintingStyle.fill;

      if (p.isCircle) {
        canvas.drawCircle(Offset(dx, dy), p.size / 2, paint);
      } else {
        canvas.save();
        canvas.translate(dx, dy);
        canvas.rotate(progress * 6 + p.angle);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
