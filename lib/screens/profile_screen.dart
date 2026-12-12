import 'package:flutter/material.dart';
import '../core/bottom_padding.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../state/auth_controller.dart';
import '../state/places_controller.dart';
import '../state/progress_controller.dart';
import '../widgets/daily_goal_sheet.dart';
import '../widgets/profile_avatar.dart';
import 'achievements_screen.dart';
import 'leaderboard_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.authController,
    required this.progressController,
    required this.placesController,
    this.onOpenSaved,
  });

  static const String avatarHeroTag = 'bts_profile_avatar_hero';

  final AuthController authController;
  final ProgressController progressController;
  final PlacesController placesController;
  final VoidCallback? onOpenSaved;

  static Future<void> push(
    BuildContext context, {
    required AuthController authController,
    required ProgressController progressController,
    required PlacesController placesController,
    VoidCallback? onOpenSaved,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    AppHaptics.selection();
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => ProfileScreen(
          authController: authController,
          progressController: progressController,
          placesController: placesController,
          onOpenSaved: onOpenSaved,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final fade = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(opacity: fade, child: child);
        },
      ),
    );
  }

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Animation<double>? _routeAnimation;
  late Animation<double> _contentOpacity;
  late Animation<Offset> _contentSlide;

  @override
  void initState() {
    super.initState();
    _contentOpacity = kAlwaysCompleteAnimation;
    _contentSlide = const AlwaysStoppedAnimation<Offset>(Offset.zero);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final routeAnim = ModalRoute.of(context)?.animation;
    if (routeAnim == _routeAnimation) return;
    _routeAnimation = routeAnim;

    if (routeAnim == null || routeAnim.status == AnimationStatus.completed) {
      _contentOpacity = kAlwaysCompleteAnimation;
      _contentSlide = const AlwaysStoppedAnimation<Offset>(Offset.zero);
    } else {
      _contentOpacity = CurvedAnimation(
        parent: routeAnim,
        curve: const Interval(0.25, 1.0, curve: Curves.easeOut),
      );
      _contentSlide = Tween<Offset>(
        begin: const Offset(0, 0.04),
        end: Offset.zero,
      ).animate(
        CurvedAnimation(
          parent: routeAnim,
          curve: const Interval(0.2, 1.0, curve: Curves.easeOutCubic),
        ),
      );
    }
  }

  Future<void> _confirmSignOut() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Your focus sessions, XP, and saved places remain synced to your account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      AppHaptics.light();
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
      await widget.authController.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          widget.progressController,
          widget.placesController,
        ]),
        builder: (context, _) {
          final profile = widget.progressController.profile;
          final rawProfileName = profile?.displayName.trim() ?? '';
          final authName = widget.authController.user?.displayName?.trim() ?? '';
          final name = (rawProfileName.isNotEmpty && rawProfileName != 'Student')
              ? rawProfileName
              : (authName.isNotEmpty
                  ? authName
                  : (rawProfileName.isNotEmpty ? rawProfileName : 'Student'));
          final email = profile?.email.orPlaceholder('') ??
              widget.authController.user?.email.orPlaceholder('') ??
              '';
          final points = widget.progressController.totalPoints;
          final streak = widget.progressController.currentStreak;
          final totalSessions = widget.progressController.sessions.length;
          final savedCount = widget.placesController.favourites.length;
          final goalMinutes = widget.progressController.dailyGoalMinutes;
          final badges = widget.progressController.buildBadges(
            favouritesCount: savedCount,
          );
          final unlockedBadges = badges.where((b) => b.unlocked).length;

          return Scrollbar(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0).copyWith(
                bottom: BottomPadding.of(context, minimum: 24),
              ),
              children: [
                Center(
                  child: Hero(
                    tag: ProfileScreen.avatarHeroTag,
                    flightShuttleBuilder: ProfileAvatar.heroFlightShuttle,
                    createRectTween: (begin, end) =>
                        MaterialRectCenterArcTween(begin: begin, end: end),
                    child: ProfileAvatar(
                      name: name,
                      email: email,
                      size: 84,
                      borderWidth: 2.2,
                      shadowOffset: 3.0,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FadeTransition(
                  opacity: _contentOpacity,
                  child: SlideTransition(
                    position: _contentSlide,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          name,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.displayMedium,
                        ),
                        if (email.isUsable) ...[
                          const SizedBox(height: 4),
                          Text(
                            email,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 20),

                        Row(
                          children: [
                            Expanded(
                              child: _MiniStat(
                                label: 'XP Points',
                                value: points.humanizedCount(),
                                bg: AppColors.orangeSoft,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _MiniStat(
                                label: 'Streak',
                                value: '${streak}d',
                                bg: AppColors.blueSoft,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _MiniStat(
                                label: 'Sessions',
                                value: totalSessions.humanizedCount(),
                                bg: AppColors.greenSoft,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        Text(
                          'PREFERENCES',
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),

                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.lineGrey,
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            children: [
                              _ProfileSettingRow(
                                icon: Icons.flag_outlined,
                                iconBg: AppColors.orangeSoft,
                                iconColor: AppColors.orangeAccent,
                                title: 'Daily study goal',
                                subtitle: '$goalMinutes min per day',
                                onTap: () async {
                                  AppHaptics.selection();
                                  final picked = await DailyGoalSheet.show(
                                    context,
                                    currentMinutes: goalMinutes,
                                  );
                                  if (picked != null) {
                                    await widget.progressController
                                        .updateDailyGoal(picked);
                                  }
                                },
                              ),
                              const Divider(height: 1),
                              _ProfileSettingRow(
                                icon: Icons.workspace_premium_outlined,
                                iconBg: AppColors.amberSoft,
                                iconColor: AppColors.orangeAccent,
                                title: 'Achievements',
                                subtitle:
                                    '$unlockedBadges of ${badges.length} unlocked',
                                onTap: () => AchievementsScreen.push(
                                  context,
                                  progressController: widget.progressController,
                                  placesController: widget.placesController,
                                ),
                              ),
                              const Divider(height: 1),
                              _ProfileSettingRow(
                                icon: Icons.leaderboard_outlined,
                                iconBg: AppColors.greenSoft,
                                iconColor: AppColors.greenSafe,
                                title: 'Study leaderboard',
                                subtitle: 'Live XP and streak rankings',
                                onTap: () => LeaderboardScreen.push(
                                  context,
                                  progressController: widget.progressController,
                                ),
                              ),
                              const Divider(height: 1),
                              _ProfileSettingRow(
                                icon: Icons.bookmark_outline_rounded,
                                iconBg: AppColors.blueSoft,
                                iconColor: AppColors.blueAccent,
                                title: 'Saved study places',
                                subtitle:
                                    '$savedCount ${savedCount == 1 ? 'place' : 'places'} saved',
                                onTap: () {
                                  AppHaptics.selection();
                                  Navigator.of(context).pop();
                                  widget.onOpenSaved?.call();
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        OutlinedButton.icon(
                          onPressed: _confirmSignOut,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            side: const BorderSide(
                              color: AppColors.danger,
                              width: 1.5,
                            ),
                          ),
                          icon: const Icon(Icons.logout_rounded),
                          label: const Text('Sign Out'),
                        ),
                      ],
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

class _ProfileSettingRow extends StatelessWidget {
  const _ProfileSettingRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.ink, width: 1.3),
              ),
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.bg,
  });

  final String label;
  final String value;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.ink, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
