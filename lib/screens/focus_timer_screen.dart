import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/bottom_padding.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/focus_session.dart';
import '../state/focus_controller.dart';
import '../widgets/focus_mascot.dart';

class FocusTimerScreen extends StatefulWidget {
  const FocusTimerScreen({
    super.key,
    required this.focusController,
  });

  final FocusController focusController;

  @override
  State<FocusTimerScreen> createState() => _FocusTimerScreenState();
}

class _FocusTimerScreenState extends State<FocusTimerScreen> {
  String? _holdHint;

  MascotMood _resolveMood(FocusStatus status) {
    switch (status) {
      case FocusStatus.running:
        return MascotMood.focusing;
      case FocusStatus.paused:
      case FocusStatus.completedPendingSync:
        return MascotMood.paused;
      case FocusStatus.completed:
        return MascotMood.celebrating;
      case FocusStatus.idle:
        return MascotMood.idle;
    }
  }

  static const _subjectOptions = <({String tag, String subtitle, IconData icon, Color tint})>[
    (
      tag: 'Exam Prep',
      subtitle: 'Past papers and timed practice',
      icon: Icons.school_outlined,
      tint: AppColors.orangeSoft,
    ),
    (
      tag: 'Coding',
      subtitle: 'Labs, projects, and debugging',
      icon: Icons.code_rounded,
      tint: AppColors.blueSoft,
    ),
    (
      tag: 'Reading',
      subtitle: 'Textbooks, slides, and notes',
      icon: Icons.menu_book_rounded,
      tint: AppColors.greenSoft,
    ),
    (
      tag: 'Assignment',
      subtitle: 'Coursework and problem sets',
      icon: Icons.assignment_outlined,
      tint: AppColors.purpleSoft,
    ),
    (
      tag: 'Revision',
      subtitle: 'Quick recall and flashcards',
      icon: Icons.replay_rounded,
      tint: AppColors.amberSoft,
    ),
  ];

  Future<void> _showSubjectPicker(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final current = widget.focusController.selectedSubjectTag;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            BottomPadding.of(ctx, minimum: 20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
              Text(
                'Study Focus',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 2),
              Text(
                'Tag what you are working on for your session log',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < _subjectOptions.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _SheetOptionRow(
                  title: _subjectOptions[i].tag,
                  subtitle: _subjectOptions[i].subtitle,
                  icon: _subjectOptions[i].icon,
                  iconBg: _subjectOptions[i].tint,
                  selected: _subjectOptions[i].tag == current,
                  onTap: () {
                    AppHaptics.selection();
                    Navigator.of(ctx).pop(_subjectOptions[i].tag);
                  },
                ),
              ],
            ],
          ),
        );
      },
    );

    if (picked != null) {
      widget.focusController.selectSubjectTag(picked);
    }
  }

  String _shortDurationLabel(int minutes) {
    if (minutes < 60) return '$minutes min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  Future<void> _showCustomDurationSheet(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final controller = widget.focusController;
    final initialMinutes = controller.isCustomSelected
        ? controller.selectedMinutes
        : controller.lastCustomMinutes;
    final initialSaveAsDefault = controller.defaultMinutes == initialMinutes;

    final result = await showModalBottomSheet<({int minutes, bool saveDefault})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CustomDurationSheetBody(
        initialMinutes: initialMinutes,
        initialSaveAsDefault: initialSaveAsDefault,
        formatLabel: _shortDurationLabel,
      ),
    );

    if (result != null) {
      await controller.applyCustomDuration(
        result.minutes,
        saveAsDefault: result.saveDefault,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.focusController,
      builder: (context, _) {
        final focusController = widget.focusController;
        final status = focusController.status;
        final timerLocked = status == FocusStatus.running ||
            status == FocusStatus.paused ||
            status == FocusStatus.completedPendingSync;
        final subjectLocked = status == FocusStatus.running ||
            status == FocusStatus.completedPendingSync;

        return SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              BottomPadding.of(context, minimum: 16, extra: 96),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Balanced Top Bar: Focus Timer + Subject Pill (>=48dp tap area)
                Row(
                  children: [
                    Text(
                      'Focus Timer',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Spacer(),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (subjectLocked) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Pause the timer first to switch subject.',
                              ),
                            ),
                          );
                          return;
                        }
                        _showSubjectPicker(context);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceGrey,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: subjectLocked
                                  ? AppColors.lineGrey
                                  : AppColors.ink,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.menu_book_rounded,
                                size: 15,
                                color: AppColors.ink,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                focusController.selectedSubjectTag,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontSize: 13),
                              ),
                              if (!subjectLocked) ...[
                                const SizedBox(width: 2),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 17,
                                  color: AppColors.textMuted,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Centered Hero Focus Ring + Top-Right Keep-Screen-On Toggle
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: 286,
                        height: 262,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 262,
                              height: 262,
                              child: CustomPaint(
                          painter: _FocusRingPainter(
                            progress: focusController.progress,
                            isRunning: status == FocusStatus.running,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FocusMascot(
                                  size: 46,
                                  mood: _resolveMood(status),
                                  studyProps: true,
                                ),
                                const SizedBox(height: 12),
                                Builder(
                                  builder: (context) {
                                    final clock = formatClockSeconds(
                                      focusController.remainingSeconds,
                                    );
                                    return Text(
                                      clock,
                                      style: Theme.of(context)
                                          .textTheme
                                          .displayLarge
                                          ?.copyWith(
                                            fontSize:
                                                clock.length > 5 ? 38 : 50,
                                            height: 1.0,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppColors.ink,
                                      width: 1.4,
                                    ),
                                  ),
                                  child: Text(
                                    '+${FocusSession.calculatePoints(focusController.selectedMinutes)} XP',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                      color: AppColors.orangeAccent,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              child: Tooltip(
                                message: focusController.keepScreenOn
                                    ? 'Screen stays awake while timer runs'
                                    : 'Keep screen awake',
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () async {
                                    AppHaptics.selection();
                                    final enabled = await focusController
                                        .toggleKeepScreenOn();
                                    if (!context.mounted) return;
                                    final messenger =
                                        ScaffoldMessenger.of(context);
                                    messenger.hideCurrentSnackBar();
                                    messenger.showSnackBar(
                                      SnackBar(
                                        duration: const Duration(seconds: 2),
                                        content: Text(
                                          enabled
                                              ? 'Screen will stay awake while timer runs.'
                                              : 'Normal screen sleep restored.',
                                        ),
                                      ),
                                    );
                                  },
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Center(
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 160),
                                        curve: Curves.easeOutCubic,
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: focusController.keepScreenOn
                                              ? AppColors.orangeSoft
                                              : AppColors.surfaceGrey,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: focusController.keepScreenOn
                                                ? AppColors.orangeAccent
                                                : AppColors.lineGrey,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Icon(
                                          focusController.keepScreenOn
                                              ? Icons.wb_sunny_rounded
                                              : Icons.wb_sunny_outlined,
                                          size: 18,
                                          color: focusController.keepScreenOn
                                              ? AppColors.orangeAccent
                                              : AppColors.textMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Bottom Control Zone
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: timerLocked ? 0.45 : 1.0,
                  child: Row(
                    children: [
                      for (var i = 0;
                          i < FocusController.durationPresetsMinutes.length;
                          i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _DurationPill(
                            label:
                                '${FocusController.durationPresetsMinutes[i]} min',
                            selected: focusController.selectedMinutes ==
                                FocusController.durationPresetsMinutes[i],
                            disabled: timerLocked,
                            onTap: () {
                              AppHaptics.selection();
                              focusController.selectDuration(
                                FocusController.durationPresetsMinutes[i],
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DurationPill(
                          label: focusController.isCustomSelected
                              ? _shortDurationLabel(
                                  focusController.selectedMinutes,
                                )
                              : 'Custom',
                          icon: Icons.tune_rounded,
                          selected: focusController.isCustomSelected,
                          disabled: timerLocked,
                          onTap: () {
                            AppHaptics.selection();
                            _showCustomDurationSheet(context);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                SizedBox(
                  height: 54,
                  child: _buildPrimaryControls(context, status),
                ),
                const SizedBox(height: 12),

                SizedBox(
                  height: 22,
                  child: Center(
                    child: _buildFooterHint(context, status),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFooterHint(BuildContext context, FocusStatus status) {
    final focusController = widget.focusController;
    if (focusController.conflictMessage != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => focusController.startSession(forceTakeover: true),
        child: Text(
          'Active on another device • Tap to switch here',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
        ),
      );
    }

    String? message = _holdHint ?? focusController.statusNote;
    if (message == null &&
        status == FocusStatus.paused &&
        focusController.appSwitches > 0) {
      message = 'Paused when you left the app';
    }
    if (message == null) return const SizedBox.shrink();

    return Text(
      message,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: status == FocusStatus.paused &&
                    focusController.appSwitches > 0
                ? AppColors.amberWarning
                : AppColors.textMuted,
          ),
    );
  }

  Widget _buildPrimaryControls(BuildContext context, FocusStatus status) {
    final focusController = widget.focusController;

    switch (status) {
      case FocusStatus.idle:
        return FilledButton.icon(
          onPressed: () {
            setState(() => _holdHint = null);
            AppHaptics.light();
            focusController.startSession();
          },
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start Focus Session'),
        );

      case FocusStatus.running:
      case FocusStatus.paused:
        final isRunning = status == FocusStatus.running;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _TactileCircleButton(
              size: 54,
              backgroundColor:
                  isRunning ? AppColors.ink : AppColors.orangeAccent,
              icon: isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
              tooltip: isRunning ? 'Pause session' : 'Resume session',
              onTap: () {
                setState(() => _holdHint = null);
                AppHaptics.light();
                if (isRunning) {
                  focusController.pauseSession();
                } else {
                  focusController.resumeSession();
                }
              },
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _HoldToEndButton(
                label: isRunning ? 'Hold to end' : 'Hold to discard',
                onCompleted: () {
                  setState(() => _holdHint = null);
                  focusController.cancelSession();
                },
                onReleasedEarly: () {
                  setState(() {
                    _holdHint = 'Keep holding for 1.2s to discard session';
                  });
                },
              ),
            ),
          ],
        );

      case FocusStatus.completedPendingSync:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: focusController.isSyncing
                    ? null
                    : () {
                        AppHaptics.light();
                        focusController.completeSession();
                      },
                icon: const Icon(Icons.cloud_upload_outlined),
                label: Text(
                  focusController.isSyncing ? 'Saving...' : 'Claim XP',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _HoldToEndButton(
                label: 'Hold to discard',
                onCompleted: () {
                  setState(() => _holdHint = null);
                  focusController.cancelSession();
                },
              ),
            ),
          ],
        );

      case FocusStatus.completed:
        return FilledButton.icon(
          onPressed: () {
            setState(() => _holdHint = null);
            AppHaptics.light();
            focusController.resetAfterCompletion();
          },
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Start Another Session'),
        );
    }
  }
}

class _TactileCircleButton extends StatefulWidget {
  const _TactileCircleButton({
    required this.size,
    required this.backgroundColor,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final double size;
  final Color backgroundColor;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_TactileCircleButton> createState() => _TactileCircleButtonState();
}

class _TactileCircleButtonState extends State<_TactileCircleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final shadowOffset = _pressed ? 0.0 : 2.0;
    final shift = _pressed ? 2.0 : 0.0;

    return Tooltip(
      message: widget.tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          width: widget.size,
          height: widget.size,
          transform: Matrix4.translationValues(shift, shift, 0),
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.ink, width: 2),
            boxShadow: shadowOffset > 0
                ? [
                    BoxShadow(
                      color: AppColors.ink,
                      offset: Offset(shadowOffset, shadowOffset),
                      blurRadius: 0,
                    ),
                  ]
                : const [],
          ),
          alignment: Alignment.center,
          child: Icon(widget.icon, color: Colors.white, size: 28),
        ),
      ),
    );
  }
}

class _HoldToEndButton extends StatefulWidget {
  const _HoldToEndButton({
    required this.label,
    required this.onCompleted,
    this.onReleasedEarly,
  });

  final String label;
  final VoidCallback onCompleted;
  final VoidCallback? onReleasedEarly;

  @override
  State<_HoldToEndButton> createState() => _HoldToEndButtonState();
}

class _HoldToEndButtonState extends State<_HoldToEndButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _holding = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _holding && !_completed) {
          _completed = true;
          AppHaptics.medium();
          widget.onCompleted();
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _startHold() {
    _completed = false;
    _holding = true;
    AppHaptics.selection();
    _controller.forward(from: 0.0);
    setState(() {});
  }

  void _cancelHold() {
    if (!_holding) return;
    _holding = false;
    if (!_completed) {
      if (_controller.value > 0.05 && _controller.value < 1.0) {
        widget.onReleasedEarly?.call();
      }
      _controller.reverse();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _startHold(),
      onTapUp: (_) => _cancelHold(),
      onTapCancel: _cancelHold,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final progress = _controller.value;
          final active = _holding || progress > 0;
          return Container(
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.dangerSoft,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: AppColors.danger,
                width: 1.8,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (progress > 0)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: progress.clamp(0.0, 1.0),
                        heightFactor: 1.0,
                        child: Container(
                          color: AppColors.danger.withValues(alpha: 0.24),
                        ),
                      ),
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.stop_circle_outlined,
                        size: 18,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        active && progress > 0.1
                            ? 'Keep holding...'
                            : widget.label,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontSize: 14,
                              color: AppColors.danger,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CustomDurationSheetBody extends StatefulWidget {
  const _CustomDurationSheetBody({
    required this.initialMinutes,
    required this.initialSaveAsDefault,
    required this.formatLabel,
  });

  final int initialMinutes;
  final bool initialSaveAsDefault;
  final String Function(int) formatLabel;

  @override
  State<_CustomDurationSheetBody> createState() =>
      _CustomDurationSheetBodyState();
}

class _CustomDurationSheetBodyState extends State<_CustomDurationSheetBody> {
  late int _tempMinutes;
  late bool _saveAsDefault;
  late final TextEditingController _minutesInput;

  @override
  void initState() {
    super.initState();
    _tempMinutes = widget.initialMinutes.clamp(1, 480);
    _saveAsDefault = widget.initialSaveAsDefault;
    _minutesInput = TextEditingController(text: '$_tempMinutes');
  }

  @override
  void dispose() {
    _minutesInput.dispose();
    super.dispose();
  }

  void _setMinutes(int nextMinutes, {bool syncText = true}) {
    final clamped = nextMinutes.clamp(1, 480);
    setState(() {
      _tempMinutes = clamped;
      if (syncText) {
        _minutesInput.text = '$clamped';
        _minutesInput.selection = TextSelection.collapsed(
          offset: _minutesInput.text.length,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hours = _tempMinutes ~/ 60;
    final mins = _tempMinutes % 60;
    final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;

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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Custom Duration',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.orangeSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.ink),
                ),
                child: Text(
                  '+${FocusSession.calculatePoints(_tempMinutes)} XP',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.orangeAccent,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _UnitStepper(
                  label: 'HOURS',
                  value: hours,
                  onDecrement:
                      hours > 0 ? () => _setMinutes(_tempMinutes - 60) : null,
                  onIncrement: _tempMinutes + 60 <= 480
                      ? () => _setMinutes(_tempMinutes + 60)
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _UnitStepper(
                  label: 'MINUTES',
                  value: mins,
                  onDecrement: _tempMinutes > 1
                      ? () => _setMinutes(_tempMinutes - 1)
                      : null,
                  onIncrement: _tempMinutes < 480
                      ? () => _setMinutes(_tempMinutes + 1)
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _minutesInput,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: const InputDecoration(
              labelText: 'Or type exact minutes (1 – 480)',
              suffixText: 'min',
            ),
            onChanged: (val) {
              final parsed = int.tryParse(val);
              if (parsed != null && parsed >= 1 && parsed <= 480) {
                _setMinutes(parsed, syncText: false);
              }
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [1, 15, 30, 90, 120, 180, 240].map((preset) {
              final active = _tempMinutes == preset;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  AppHaptics.selection();
                  _setMinutes(preset);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: active ? AppColors.ink : AppColors.surfaceGrey,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: active ? AppColors.ink : AppColors.lineGrey,
                      width: 1.4,
                    ),
                  ),
                  child: Text(
                    widget.formatLabel(preset),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontSize: 12,
                          color: active ? Colors.white : AppColors.ink,
                        ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Material(
            color: AppColors.surfaceGrey,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.lineGrey),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 4,
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Save as default duration',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text(
                  'Open Focus Timer at ${widget.formatLabel(_tempMinutes)} next time',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                value: _saveAsDefault,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.ink,
                onChanged: (val) {
                  AppHaptics.selection();
                  setState(() => _saveAsDefault = val);
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              final typed = int.tryParse(_minutesInput.text.trim());
              final finalMinutes = (typed != null && typed >= 1 && typed <= 480)
                  ? typed
                  : _tempMinutes;
              AppHaptics.light();
              Navigator.of(context).pop(
                (minutes: finalMinutes, saveDefault: _saveAsDefault),
              );
            },
            child: Text('Set ${widget.formatLabel(_tempMinutes)}'),
          ),
        ],
      ),
    );
  }
}

class _UnitStepper extends StatelessWidget {
  const _UnitStepper({
    required this.label,
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String label;
  final int value;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                  padding: EdgeInsets.zero,
                  onPressed: onDecrement == null
                      ? null
                      : () {
                          AppHaptics.selection();
                          onDecrement!();
                        },
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    value.toString().padLeft(2, '0'),
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                IconButton(
                  constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                  padding: EdgeInsets.zero,
                  onPressed: onIncrement == null
                      ? null
                      : () {
                          AppHaptics.selection();
                          onIncrement!();
                        },
                  icon: const Icon(Icons.add_circle_outline_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetOptionRow extends StatelessWidget {
  const _SheetOptionRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final bool selected;
  final VoidCallback onTap;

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
            if (selected)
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

class _DurationPill extends StatelessWidget {
  const _DurationPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? Colors.white
        : disabled
            ? AppColors.textMuted
            : AppColors.ink;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: disabled ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.ink : AppColors.surfaceGrey,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.ink : AppColors.lineGrey,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: fg),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 12,
                color: fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FocusRingPainter extends CustomPainter {
  const _FocusRingPainter({
    required this.progress,
    required this.isRunning,
  });

  final double progress;
  final bool isRunning;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 14.0;
    final radius = (size.shortestSide - strokeWidth) / 2;

    final bgPaint = Paint()
      ..color = AppColors.orangeSoft
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, bgPaint);

    final trackPaint = Paint()
      ..color = AppColors.lineGrey
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final borderPaint = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.drawCircle(center, radius + strokeWidth / 2, borderPaint);

    if (progress > 0) {
      final arcPaint = Paint()
        ..color = isRunning ? AppColors.orangeAccent : AppColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FocusRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isRunning != isRunning;
  }
}
