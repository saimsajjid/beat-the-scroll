import 'package:flutter/material.dart';
import '../core/haptics.dart';
import '../core/theme.dart';

class FloatingNavDestination {
  const FloatingNavDestination({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

class FloatingCapsuleNavBar extends StatelessWidget {
  const FloatingCapsuleNavBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    required this.destinations,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;
  final List<FloatingNavDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final barWidth = (screenWidth - 24).clamp(260.0, 420.0);
    const barHeight = 56.0;
    final count = destinations.length;
    final thumbWidth = (barWidth - 12) / count;
    final alignmentX =
        count <= 1 ? 0.0 : -1.0 + (currentIndex / (count - 1)) * 2.0;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Center(
          heightFactor: 1.0,
          child: Container(
            width: barWidth,
            height: barHeight,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.ink, width: 2.0),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.ink,
                  offset: Offset(3, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedAlign(
                  alignment: Alignment(alignmentX, 0),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Container(
                      width: thumbWidth,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.ink,
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < destinations.length; i++)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (i != currentIndex) {
                              AppHaptics.selection();
                              onSelect(i);
                            }
                          },
                          child: SizedBox(
                            height: barHeight,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  destinations[i].icon,
                                  size: 19,
                                  color: i == currentIndex
                                      ? Colors.white
                                      : AppColors.textMuted,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  destinations[i].label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: i == currentIndex
                                            ? Colors.white
                                            : AppColors.textMuted,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
