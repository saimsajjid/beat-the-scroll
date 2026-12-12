import 'package:flutter/material.dart';
import '../core/bottom_padding.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../state/places_controller.dart';
import '../state/progress_controller.dart';
import '../widgets/achievement_dialog.dart';
import '../widgets/focus_mascot.dart';
import '../widgets/state_views.dart';
import '../widgets/tactile_box.dart';
import 'leaderboard_screen.dart';

enum _BadgeFilter {
  all('All'),
  unlocked('Unlocked'),
  locked('Locked');

  const _BadgeFilter(this.label);
  final String label;
}

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({
    super.key,
    required this.progressController,
    required this.placesController,
  });

  final ProgressController progressController;
  final PlacesController placesController;

  static Future<void> push(
    BuildContext context, {
    required ProgressController progressController,
    required PlacesController placesController,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    AppHaptics.selection();
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AchievementsScreen(
          progressController: progressController,
          placesController: placesController,
        ),
      ),
    );
  }

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  _BadgeFilter _filter = _BadgeFilter.all;
  bool _slidingForward = true;

  void _selectFilter(_BadgeFilter next) {
    if (_filter == next) return;
    AppHaptics.selection();
    setState(() {
      _slidingForward = next.index > _filter.index;
      _filter = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Achievements'),
        actions: [
          IconButton(
            tooltip: 'Study Leaderboard',
            onPressed: () => LeaderboardScreen.push(
              context,
              progressController: widget.progressController,
            ),
            icon: const Icon(Icons.leaderboard_outlined),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          widget.progressController,
          widget.placesController,
        ]),
        builder: (context, _) {
          final badges = widget.progressController.buildBadges(
            favouritesCount: widget.placesController.favourites.length,
          );
          final unlockedCount = badges.where((b) => b.unlocked).length;
          final totalCount = badges.length;
          final ratio = totalCount == 0 ? 0.0 : unlockedCount / totalCount;
          final points = widget.progressController.totalPoints;
          final streak = widget.progressController.currentStreak;

          final visible = badges.where((badge) {
            switch (_filter) {
              case _BadgeFilter.all:
                return true;
              case _BadgeFilter.unlocked:
                return badge.unlocked;
              case _BadgeFilter.locked:
                return !badge.unlocked;
            }
          }).toList();

          return Scrollbar(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0).copyWith(
                bottom: BottomPadding.of(context, minimum: 24),
              ),
              children: [
                // Top Showcase Banner
                TactileBox(
                  backgroundColor: AppColors.amberSoft,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          FocusMascot(
                            size: 46,
                            mood: unlockedCount > 0
                                ? MascotMood.celebrating
                                : MascotMood.idle,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$unlockedCount of $totalCount Unlocked',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${points.humanizedCount()} XP • $streak-day streak',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 10,
                          backgroundColor: Colors.white,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.orangeAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Animated Sliding Filter Strip
                _SlidingFilterBar(
                  selectedIndex: _filter.index,
                  labels: [
                    for (final f in _BadgeFilter.values) f.label,
                  ],
                  onSelect: (idx) => _selectFilter(_BadgeFilter.values[idx]),
                ),
                const SizedBox(height: 14),

                ClipRect(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (currentChild, previousChildren) {
                      return Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          ...previousChildren,
                          ?currentChild,
                        ],
                      );
                    },
                    transitionBuilder: (child, animation) {
                      final isIncoming =
                          child.key == ValueKey(_filter.name);
                      final beginX = _slidingForward
                          ? (isIncoming ? 0.14 : -0.14)
                          : (isIncoming ? -0.14 : 0.14);
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: Offset(beginX, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey(_filter.name),
                      child: visible.isEmpty
                          ? StateFeedbackCard(
                              icon: Icons.workspace_premium_outlined,
                              title: _filter == _BadgeFilter.unlocked
                                  ? 'No badges unlocked yet'
                                  : 'Every badge unlocked',
                              message: _filter == _BadgeFilter.unlocked
                                  ? 'Finish a focus session or save a study spot to unlock your first achievement.'
                                  : 'You have unlocked every study milestone in Beat The Scroll.',
                            )
                          : Column(
                              children: [
                                for (final badge in visible)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _AchievementTile(
                                      badge: badge,
                                      onTap: () =>
                                          BadgeDetailDialog.show(context, badge),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SlidingFilterBar extends StatelessWidget {
  const _SlidingFilterBar({
    required this.selectedIndex,
    required this.labels,
    required this.onSelect,
  });

  final int selectedIndex;
  final List<String> labels;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    const padding = 4.0;
    const height = 44.0;

    return Container(
      height: height,
      padding: const EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lineGrey, width: 1.5),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = labels.length;
          final segmentWidth = constraints.maxWidth / count;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: selectedIndex * segmentWidth,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(i),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 160),
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge!
                                .copyWith(
                                  fontSize: 12,
                                  color: i == selectedIndex
                                      ? Colors.white
                                      : AppColors.textMuted,
                                ),
                            child: Text(labels[i]),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({
    required this.badge,
    required this.onTap,
  });

  final StudyBadge badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TactileBox(
      onTap: onTap,
      backgroundColor: badge.unlocked ? Colors.white : AppColors.surfaceGrey,
      borderColor: badge.unlocked ? AppColors.ink : AppColors.lineGrey,
      borderWidth: badge.unlocked ? 1.8 : 1.4,
      shadowOffset: badge.unlocked ? 2.0 : 0.0,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: badge.unlocked ? AppColors.amberSoft : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: badge.unlocked ? AppColors.ink : AppColors.lineGrey,
                width: 1.5,
              ),
            ),
            child: Icon(
              badge.unlocked ? badge.icon : Icons.lock_outline_rounded,
              color:
                  badge.unlocked ? AppColors.orangeAccent : AppColors.textMuted,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        badge.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (badge.unlocked)
                      const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: AppColors.greenSafe,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  badge.description,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: badge.progressRatio,
                          minHeight: 7,
                          backgroundColor: AppColors.lineGrey,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            badge.unlocked
                                ? AppColors.greenSafe
                                : AppColors.orangeAccent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      badge.progressLabel,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
