import 'package:flutter/material.dart';
import '../core/bottom_padding.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/leaderboard_entry.dart';
import '../state/progress_controller.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/state_views.dart';
import '../widgets/tactile_box.dart';

class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({
    super.key,
    required this.progressController,
  });

  final ProgressController progressController;

  static Future<void> push(
    BuildContext context, {
    required ProgressController progressController,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    AppHaptics.selection();
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => LeaderboardScreen(
          progressController: progressController,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = progressController.currentUid;
    final myName =
        progressController.profile?.displayName.orPlaceholder('Student') ??
            'Student';
    final myEmail = progressController.profile?.email ?? '';
    final myPoints = progressController.totalPoints;
    final myStreak = progressController.currentStreak;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Study Leaderboard'),
      ),
      body: StreamBuilder<List<LeaderboardEntry>>(
        stream: progressController.watchLeaderboard(limit: 30),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: const Center(
                child: StateFeedbackCard(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not load leaderboard',
                  message:
                      'Connect to Wi-Fi or mobile data to view live student rankings.',
                  isError: true,
                ),
              ),
            );
          }

          final entries = snapshot.data ?? const <LeaderboardEntry>[];
          final myIndex = entries.indexWhere((e) => e.uid == currentUid);
          final rankLabel = myIndex >= 0 ? '#${myIndex + 1}' : '—';

          return Scrollbar(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0).copyWith(
                bottom: BottomPadding.of(context, minimum: 24),
              ),
              children: [
                // Top Your Standing Card
                TactileBox(
                  backgroundColor: AppColors.blueSoft,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      ProfileAvatar(
                        name: myName,
                        email: myEmail,
                        size: 46,
                        borderWidth: 1.8,
                        shadowOffset: 2,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              myName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${myPoints.humanizedCount()} XP · $myStreak-day streak',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            rankLabel,
                            style: Theme.of(context)
                                .textTheme
                                .displayMedium
                                ?.copyWith(
                              color: AppColors.blueAccent,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            'Your rank',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                if (entries.isEmpty)
                  const StateFeedbackCard(
                    icon: Icons.leaderboard_outlined,
                    title: 'No rankings yet',
                    message:
                        'Finish a focus session to post your XP on the live leaderboard.',
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.lineGrey, width: 1.5),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < entries.length; i++) ...[
                          if (i > 0)
                            const Divider(height: 1, indent: 60, endIndent: 14),
                          _LeaderboardRow(
                            rank: i + 1,
                            entry: entries[i],
                            isMe: entries[i].uid == currentUid,
                          ),
                        ],
                      ],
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

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({
    required this.rank,
    required this.entry,
    required this.isMe,
  });

  final int rank;
  final LeaderboardEntry entry;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final Color rankColor;
    if (rank == 1) {
      rankColor = AppColors.orangeAccent;
    } else if (rank == 2) {
      rankColor = AppColors.blueAccent;
    } else if (rank == 3) {
      rankColor = AppColors.greenSafe;
    } else {
      rankColor = AppColors.textMuted;
    }

    return Container(
      color: isMe ? AppColors.orangeSoft.withValues(alpha: 0.7) : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              '#$rank',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: rankColor,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 8),
          ProfileAvatar(
            name: entry.displayName,
            email: entry.uid,
            size: 36,
            borderWidth: 1.5,
            shadowOffset: 0,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '${entry.displayName} (You)' : entry.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '${entry.currentStreak}-day streak',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(
            '${entry.totalPoints.humanizedCount()} XP',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: isMe ? AppColors.orangeAccent : AppColors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
