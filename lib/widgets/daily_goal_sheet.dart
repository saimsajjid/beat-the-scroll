import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/bottom_padding.dart';
import '../core/haptics.dart';
import '../core/theme.dart';

class DailyGoalSheet {
  static const List<int> presetMinutes = [30, 60, 90, 120, 180];

  static Future<int?> show(
    BuildContext context, {
    required int currentMinutes,
    bool startInCustom = false,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _DailyGoalSheetBody(
        currentMinutes: currentMinutes,
        startInCustom: startInCustom,
      ),
    );
  }
}

class _DailyGoalSheetBody extends StatefulWidget {
  const _DailyGoalSheetBody({
    required this.currentMinutes,
    required this.startInCustom,
  });

  final int currentMinutes;
  final bool startInCustom;

  @override
  State<_DailyGoalSheetBody> createState() => _DailyGoalSheetBodyState();
}

class _DailyGoalSheetBodyState extends State<_DailyGoalSheetBody> {
  static const _goalOptions = <({
    int minutes,
    String tier,
    String subtitle,
    IconData icon,
    Color tint,
  })>[
    (
      minutes: 30,
      tier: '30 min • Light',
      subtitle: '1 quick focus block a day',
      icon: Icons.bolt_rounded,
      tint: AppColors.greenSoft,
    ),
    (
      minutes: 60,
      tier: '60 min • Steady',
      subtitle: '1 hour of distraction-free study',
      icon: Icons.schedule_rounded,
      tint: AppColors.blueSoft,
    ),
    (
      minutes: 90,
      tier: '90 min • Recommended',
      subtitle: 'Balanced daily study routine',
      icon: Icons.star_outline_rounded,
      tint: AppColors.orangeSoft,
    ),
    (
      minutes: 120,
      tier: '120 min • Deep',
      subtitle: 'Exam crunch or project sprint',
      icon: Icons.local_fire_department_outlined,
      tint: AppColors.amberSoft,
    ),
    (
      minutes: 180,
      tier: '180 min • Marathon',
      subtitle: 'Full-day study target',
      icon: Icons.workspace_premium_outlined,
      tint: AppColors.purpleSoft,
    ),
  ];

  late bool _showCustom;
  late int _customMinutes;
  late final TextEditingController _inputController;

  @override
  void initState() {
    super.initState();
    _showCustom = widget.startInCustom;
    _customMinutes = widget.currentMinutes.clamp(15, 480);
    _inputController = TextEditingController(text: '$_customMinutes');
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _setGoalValue(int val, {bool syncText = true}) {
    final clamped = val.clamp(15, 480);
    setState(() {
      _customMinutes = clamped;
      if (syncText) {
        _inputController.text = '$clamped';
        _inputController.selection = TextSelection.collapsed(
          offset: _inputController.text.length,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;
    final isCustomCurrent =
        !DailyGoalSheet.presetMinutes.contains(widget.currentMinutes);

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        keyboardBottom > 0
            ? keyboardBottom + 16
            : BottomPadding.of(context, minimum: 20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.lineGrey,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (_showCustom)
                IconButton(
                  onPressed: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() => _showCustom = false);
                  },
                  icon: const Icon(Icons.arrow_back_rounded),
                  visualDensity: VisualDensity.compact,
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _showCustom ? 'Custom Daily Goal' : 'Daily Study Goal',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _showCustom
                          ? 'Set any daily target between 15 and 480 minutes'
                          : 'Pick a daily target you can hit consistently',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!_showCustom) ...[
            for (var i = 0; i < _goalOptions.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _GoalOptionRow(
                title: _goalOptions[i].tier,
                subtitle: _goalOptions[i].subtitle,
                icon: _goalOptions[i].icon,
                iconBg: _goalOptions[i].tint,
                selected: _goalOptions[i].minutes == widget.currentMinutes,
                onTap: () {
                  AppHaptics.selection();
                  Navigator.of(context).pop(_goalOptions[i].minutes);
                },
              ),
            ],
            const SizedBox(height: 8),
            _GoalOptionRow(
              title: isCustomCurrent
                  ? '${widget.currentMinutes} min • Custom'
                  : 'Custom target',
              subtitle: 'Set your own daily minutes (15 – 480 min)',
              icon: Icons.tune_rounded,
              iconBg: AppColors.surfaceGrey,
              selected: isCustomCurrent,
              trailingArrow: true,
              onTap: () {
                AppHaptics.selection();
                setState(() => _showCustom = true);
              },
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _customMinutes > 15
                        ? () {
                            AppHaptics.selection();
                            _setGoalValue(_customMinutes - 15);
                          }
                        : null,
                    icon: const Icon(Icons.remove_rounded, size: 18),
                    label: const Text('15m'),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '$_customMinutes min',
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _customMinutes + 15 <= 480
                        ? () {
                            AppHaptics.selection();
                            _setGoalValue(_customMinutes + 15);
                          }
                        : null,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('15m'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _inputController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              decoration: const InputDecoration(
                labelText: 'Daily minutes (15 – 480)',
                suffixText: 'min',
              ),
              onChanged: (val) {
                final parsed = int.tryParse(val);
                if (parsed != null && parsed >= 15 && parsed <= 480) {
                  _setGoalValue(parsed, syncText: false);
                }
              },
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                final typed = int.tryParse(_inputController.text.trim());
                final finalVal =
                    (typed != null && typed >= 15 && typed <= 480)
                        ? typed
                        : _customMinutes;
                AppHaptics.light();
                Navigator.of(context).pop(finalVal);
              },
              child: Text('Set $_customMinutes min goal'),
            ),
          ],
        ],
      ),
    );
  }
}

class _GoalOptionRow extends StatelessWidget {
  const _GoalOptionRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.selected,
    required this.onTap,
    this.trailingArrow = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final bool selected;
  final VoidCallback onTap;
  final bool trailingArrow;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? Colors.white : AppColors.surfaceGrey,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.ink : AppColors.lineGrey,
            width: selected ? 1.8 : 1.4,
          ),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: AppColors.ink,
                    offset: Offset(2, 2),
                    blurRadius: 0,
                  ),
                ]
              : const [],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.ink, width: 1.4),
              ),
              child: Icon(icon, size: 19, color: AppColors.ink),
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
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (trailingArrow)
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: 20,
              )
            else if (selected)
              const Icon(
                Icons.check_circle_rounded,
                color: AppColors.ink,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
