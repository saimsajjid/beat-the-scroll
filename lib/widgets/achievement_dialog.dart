import 'package:flutter/material.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../state/progress_controller.dart';
import 'focus_mascot.dart';
import 'tactile_box.dart';

class BadgeDetailDialog extends StatelessWidget {
  const BadgeDetailDialog({super.key, required this.badge});

  final StudyBadge badge;

  static Future<void> show(BuildContext context, StudyBadge badge) {
    FocusManager.instance.primaryFocus?.unfocus();
    AppHaptics.selection();
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: badge.title,
      barrierColor: AppColors.ink.withValues(alpha: 0.48),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, _, _) => BadgeDetailDialog(badge: badge),
      transitionBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Material(
          color: Colors.transparent,
          child: TactileBox(
            backgroundColor: Colors.white,
            radius: 18,
            shadowOffset: 3,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FocusMascot(
                  size: 48,
                  mood: badge.unlocked
                      ? MascotMood.celebrating
                      : MascotMood.idle,
                ),
                const SizedBox(height: 16),
                Icon(
                  badge.unlocked ? badge.icon : Icons.lock_outline_rounded,
                  size: 42,
                  color: badge.unlocked
                      ? AppColors.orangeAccent
                      : AppColors.textMuted,
                ),
                const SizedBox(height: 10),
                Text(
                  badge.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  badge.description,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Text(
                  badge.progressLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: badge.progressRatio,
                    minHeight: 7,
                    backgroundColor: AppColors.surfaceGrey,
                    color: badge.unlocked
                        ? AppColors.greenLive
                        : AppColors.orangeAccent,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
