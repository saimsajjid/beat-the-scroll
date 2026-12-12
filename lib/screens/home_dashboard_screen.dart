import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/bottom_padding.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../state/auth_controller.dart';
import '../state/places_controller.dart';
import '../state/progress_controller.dart';
import '../widgets/daily_goal_sheet.dart';
import '../widgets/focus_mascot.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/state_views.dart';
import '../widgets/tactile_box.dart';
import 'achievements_screen.dart';
import 'profile_screen.dart';

class HomeDashboardScreen extends StatefulWidget {
  const HomeDashboardScreen({
    super.key,
    required this.authController,
    required this.placesController,
    required this.progressController,
    required this.onOpenSaved,
  });

  final AuthController authController;
  final PlacesController placesController;
  final ProgressController progressController;
  final VoidCallback onOpenSaved;

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  bool _showMonthly = false;

  String _resolveStudentName() {
    final profileName =
        widget.progressController.profile?.displayName.trim() ?? '';
    if (profileName.isNotEmpty && profileName != 'Student') {
      return profileName;
    }
    final authName = widget.authController.user?.displayName?.trim() ?? '';
    if (authName.isNotEmpty) return authName;
    if (profileName.isNotEmpty) return profileName;
    return 'Student';
  }

  String _formatHoursMinutes(int totalMinutes) {
    if (totalMinutes < 60) return '$totalMinutes min';
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  Future<void> _showGoalSheet(BuildContext context) async {
    final selected = await DailyGoalSheet.show(
      context,
      currentMinutes: widget.progressController.dailyGoalMinutes,
    );
    if (selected != null) {
      await widget.progressController.updateDailyGoal(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.authController,
        widget.progressController,
        widget.placesController,
      ]),
      builder: (context, _) {
        final studentName = _resolveStudentName();
        final studentEmail =
            widget.progressController.profile?.email.orPlaceholder('') ??
                widget.authController.user?.email.orPlaceholder('') ??
                '';

        final streak = widget.progressController.currentStreak;
        final points = widget.progressController.totalPoints;
        final todayMin = widget.progressController.todayMinutes;
        final goalMin = widget.progressController.dailyGoalMinutes;
        final todayCount = widget.progressController.todaySessionCount;
        final goalRatio = widget.progressController.dailyGoalProgress;
        final weekDays = widget.progressController.last7DaysStats;
        final weekTotalMin = widget.progressController.last7DaysMinutes;
        final weekActiveDays = weekDays.where((d) => d.minutes > 0).length;
        final monthDays = widget.progressController.last30DaysStats;
        final monthTotalMin = widget.progressController.last30DaysMinutes;
        final monthActiveDays = widget.progressController.last30ActiveDaysCount;
        final challengeDone = widget.progressController.dailyChallengeCompleted;
        final badges = widget.progressController.buildBadges(
          favouritesCount: widget.placesController.favourites.length,
        );
        final sessions = widget.progressController.sessions;

        return SafeArea(
          bottom: false,
          child: Scrollbar(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0).copyWith(
                bottom: BottomPadding.of(context, minimum: 16, extra: 84),
              ),
              children: [
                // Header: Mascot + Wordmark + Greeting + Streak + Profile Hero Avatar
                Row(
                  children: [
                    FocusMascot(
                      size: 38,
                      mood: todayMin > 0
                          ? MascotMood.celebrating
                          : MascotMood.idle,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const BrandWordmark(fontSize: 21),
                          Text(
                            'Hi, $studentName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => ProfileScreen.push(
                        context,
                        authController: widget.authController,
                        progressController: widget.progressController,
                        placesController: widget.placesController,
                        onOpenSaved: widget.onOpenSaved,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Hero(
                          tag: ProfileScreen.avatarHeroTag,
                          flightShuttleBuilder: ProfileAvatar.heroFlightShuttle,
                          createRectTween: (begin, end) =>
                              MaterialRectCenterArcTween(
                            begin: begin,
                            end: end,
                          ),
                          child: ProfileAvatar(
                            name: studentName,
                            email: studentEmail,
                            size: 36,
                            borderWidth: 1.8,
                            shadowOffset: 2.0,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

              // 1. Weekly / Monthly Momentum Hero Card
              TactileBox(
                backgroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _showMonthly ? 'LAST 30 DAYS' : 'LAST 7 DAYS',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_formatHoursMinutes(_showMonthly ? monthTotalMin : weekTotalMin)} focused',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .displayMedium
                                    ?.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              Text(
                                _showMonthly
                                    ? '$monthActiveDays active ${monthActiveDays == 1 ? 'day' : 'days'} this month${streak > 0 ? ' · ${streak}d streak' : ''}'
                                    : '$weekActiveDays active ${weekActiveDays == 1 ? 'day' : 'days'} this week${streak > 0 ? ' · ${streak}d streak' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _PeriodToggle(
                              isMonthly: _showMonthly,
                              onChanged: (monthly) {
                                AppHaptics.selection();
                                setState(() => _showMonthly = monthly);
                              },
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${points.humanizedCount()} XP',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                color: AppColors.blueAccent,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Weekly (7-day) or Monthly (30-day) Bar Chart with directional slide
                    ClipRect(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) {
                          final isIncomingMonth =
                              child.key == const ValueKey('chart_month');
                          final enterFromRight =
                              _showMonthly ? isIncomingMonth : !isIncomingMonth;
                          final beginOffset = Offset(
                            enterFromRight ? 0.18 : -0.18,
                            0,
                          );
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: beginOffset,
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: _showMonthly
                            ? _ThirtyDayChart(
                                key: const ValueKey('chart_month'),
                                days: monthDays,
                              )
                            : _SevenDayChart(
                                key: const ValueKey('chart_week'),
                                days: weekDays,
                              ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 12),

                    // Today's Daily Goal Progress
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Today · $todayCount ${todayCount == 1 ? 'session' : 'sessions'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          '$todayMin / $goalMin min',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _showGoalSheet(context),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Text(
                              'Edit',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: AppColors.blueAccent,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: goalRatio,
                        minHeight: 10,
                        backgroundColor: AppColors.lineGrey,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          goalRatio >= 1.0
                              ? AppColors.greenSafe
                              : AppColors.orangeAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2. Daily Challenge
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: challengeDone
                      ? AppColors.greenSoft
                      : AppColors.surfaceGrey,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color:
                        challengeDone ? AppColors.greenSafe : AppColors.lineGrey,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      challengeDone
                          ? Icons.verified_rounded
                          : Icons.flag_outlined,
                      color: challengeDone
                          ? AppColors.greenSafe
                          : AppColors.orangeAccent,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daily Challenge: 2 Focus Sessions',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            challengeDone
                                ? 'Done today! Keep the streak going.'
                                : '${todayCount.clamp(0, 2)}/2 completed today',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),
              TactileBox(
                backgroundColor: AppColors.amberSoft,
                shadowOffset: 2,
                onTap: () => AchievementsScreen.push(
                  context,
                  progressController: widget.progressController,
                  placesController: widget.placesController,
                ),
                padding: const EdgeInsets.all(14),
                child: Builder(
                  builder: (context) {
                    final unlocked = badges.where((b) => b.unlocked).length;
                    return Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: AppColors.ink,
                              width: 1.5,
                            ),
                          ),
                          child: const Icon(
                            Icons.workspace_premium_rounded,
                            color: AppColors.orangeAccent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Achievements',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                '$unlocked of ${badges.length} milestones unlocked',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.ink,
                        ),
                      ],
                    );
                  },
                ),
              ),

              const SizedBox(height: 18),
              Text(
                'Recent Sessions',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              if (sessions.isEmpty)
                const StateFeedbackCard(
                  icon: Icons.timer_outlined,
                  title: 'No completed sessions yet',
                  message:
                      'Complete your first focus block to light up your 7-day chart and earn XP.',
                )
              else
                Builder(
                  builder: (context) {
                    final recent = sessions.take(5).toList();
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.lineGrey, width: 1.5),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < recent.length; i++) ...[
                            if (i > 0)
                              const Divider(height: 1, indent: 62, endIndent: 14),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: AppColors.greenSoft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.check_rounded,
                                      color: AppColors.greenSafe,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${recent[i].subjectTag} • ${recent[i].durationMinutes} min',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        Text(
                                          '${recent[i].completedAt.formattedDayOrDate()} at ${recent[i].completedAt.formattedTime}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '+${recent[i].pointsEarned} XP',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                      color: AppColors.greenSafe,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PeriodToggle extends StatelessWidget {
  const _PeriodToggle({
    required this.isMonthly,
    required this.onChanged,
  });

  final bool isMonthly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    const double pillWidth = 116;
    const double pillHeight = 32;
    const double thumbWidth = 54;

    return Container(
      width: pillWidth,
      height: pillHeight,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.ink, width: 1.4),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedAlign(
            alignment: isMonthly ? Alignment.centerRight : Alignment.centerLeft,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: Container(
              width: thumbWidth,
              height: pillHeight - 6,
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(7),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _ToggleSegment(
                  label: 'Week',
                  selected: !isMonthly,
                  onTap: () => onChanged(false),
                ),
              ),
              Expanded(
                child: _ToggleSegment(
                  label: 'Month',
                  selected: isMonthly,
                  onTap: () => onChanged(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToggleSegment extends StatelessWidget {
  const _ToggleSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 160),
          style: Theme.of(context).textTheme.labelSmall!.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textMuted,
              ),
          child: Text(label),
        ),
      ),
    );
  }
}

class _ThirtyDayChart extends StatelessWidget {
  const _ThirtyDayChart({super.key, required this.days});

  final List<DailyStudyStat> days;

  @override
  Widget build(BuildContext context) {
    final maxMin = days.fold<int>(30, (m, d) => math.max(m, d.minutes));

    return SizedBox(
      height: 118,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < days.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      height: days[i].minutes == 0
                          ? 6.0
                          : 12.0 + (days[i].minutes / maxMin) * 68.0,
                      decoration: BoxDecoration(
                        color: days[i].minutes == 0
                            ? AppColors.lineGrey
                            : days[i].isToday
                                ? AppColors.orangeAccent
                                : AppColors.ink,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '30d ago',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                    ),
              ),
              Text(
                '15d ago',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                    ),
              ),
              Text(
                'Today',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SevenDayChart extends StatelessWidget {
  const _SevenDayChart({super.key, required this.days});

  final List<DailyStudyStat> days;

  @override
  Widget build(BuildContext context) {
    final maxMin = days.fold<int>(30, (m, d) => math.max(m, d.minutes));

    return SizedBox(
      height: 118,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: days.map((day) {
          final ratio = maxMin == 0 ? 0.0 : (day.minutes / maxMin);
          final barHeight = day.minutes == 0 ? 6.0 : (14.0 + ratio * 48.0);
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  day.minutes > 0 ? '${day.minutes}m' : '',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 9,
                    color: day.isToday
                        ? AppColors.orangeAccent
                        : AppColors.textMuted,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  width: 22,
                  height: barHeight,
                  decoration: BoxDecoration(
                    color: day.minutes == 0
                        ? AppColors.lineGrey
                        : day.isToday
                            ? AppColors.orangeAccent
                            : AppColors.ink,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  day.isToday ? 'Today' : day.dayLetter,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: day.isToday ? 10 : 11,
                        fontWeight:
                            day.isToday ? FontWeight.w700 : FontWeight.w500,
                        color: day.isToday ? AppColors.ink : AppColors.textMuted,
                      ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
