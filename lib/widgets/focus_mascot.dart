import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/haptics.dart';
import '../core/theme.dart';

enum MascotMood {
  idle,
  focusing,
  paused,
  celebrating,
}

class FocusMascot extends StatefulWidget {
  const FocusMascot({
    super.key,
    this.size = 36,
    this.mood = MascotMood.idle,
    this.studyProps = false,
    this.onTap,
  });

  final double size;
  final MascotMood mood;
  final bool studyProps;
  final VoidCallback? onTap;

  @override
  State<FocusMascot> createState() => _FocusMascotState();
}

class _FocusMascotState extends State<FocusMascot>
    with TickerProviderStateMixin {
  bool _isBlinking = false;
  Timer? _blinkTimer;
  late final AnimationController _jumpController;
  late final Animation<double> _jumpAnimation;
  late final AnimationController _ambientController;

  @override
  void initState() {
    super.initState();
    _jumpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _jumpAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: -8.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: -8.0, end: 0.0)
            .chain(CurveTween(curve: Curves.bounceOut)),
        weight: 55,
      ),
    ]).animate(_jumpController);

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _syncAmbientAnimation();
    _scheduleBlink();
  }

  void _syncAmbientAnimation() {
    final shouldAnimate = widget.studyProps &&
        (widget.mood == MascotMood.focusing || widget.mood == MascotMood.paused);
    if (shouldAnimate) {
      if (!_ambientController.isAnimating) {
        _ambientController.repeat();
      }
    } else {
      if (_ambientController.isAnimating) {
        _ambientController.stop();
        _ambientController.value = 0;
      }
    }
  }

  @override
  void didUpdateWidget(covariant FocusMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood &&
        widget.mood == MascotMood.celebrating) {
      _jumpController.forward(from: 0.0);
    }
    if (oldWidget.mood != widget.mood ||
        oldWidget.studyProps != widget.studyProps) {
      _syncAmbientAnimation();
    }
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    final delay = 2200 + Random().nextInt(2600);
    _blinkTimer = Timer(Duration(milliseconds: delay), _triggerBlink);
  }

  void _triggerBlink() {
    if (!mounted) return;
    setState(() => _isBlinking = true);
    Timer(const Duration(milliseconds: 110), () {
      if (!mounted) return;
      setState(() => _isBlinking = false);
      if (Random().nextDouble() < 0.25) {
        Timer(const Duration(milliseconds: 90), () {
          if (!mounted) return;
          setState(() => _isBlinking = true);
          Timer(const Duration(milliseconds: 100), () {
            if (!mounted) return;
            setState(() => _isBlinking = false);
            _scheduleBlink();
          });
        });
      } else {
        _scheduleBlink();
      }
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _jumpController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final legHeight = s * 0.22;
    final legWidth = max(2.0, s * 0.06);
    final legGap = s * 0.16;
    final eyeSize = s * 0.17;
    final showHeadphones =
        widget.studyProps && widget.mood == MascotMood.focusing;
    final showSleepZ = widget.studyProps && widget.mood == MascotMood.paused;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        AppHaptics.medium();
        _jumpController.forward(from: 0.0);
        widget.onTap?.call();
      },
      child: AnimatedBuilder(
        animation: Listenable.merge([_jumpAnimation, _ambientController]),
        builder: (context, child) {
          final bob = showHeadphones
              ? sin(_ambientController.value * 2 * pi) * 2.0
              : 0.0;
          return Transform.translate(
            offset: Offset(0, _jumpAnimation.value + bob),
            child: child,
          );
        },
        child: SizedBox(
          width: s,
          height: s + legHeight,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                top: s - 1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: legWidth,
                      height: legHeight,
                      decoration: BoxDecoration(
                        color: AppColors.ink,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                    SizedBox(width: legGap),
                    Container(
                      width: legWidth,
                      height: legHeight,
                      decoration: BoxDecoration(
                        color: AppColors.ink,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ],
                ),
              ),
              // Squircle body always stays authentic Slate ink (#141414)
              Container(
                width: s,
                height: s,
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: BorderRadius.circular(s * 0.34),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildEye(eyeSize),
                    SizedBox(width: s * 0.16),
                    _buildEye(eyeSize),
                  ],
                ),
              ),
              if (showHeadphones)
                Positioned(
                  left: -s * 0.13,
                  right: -s * 0.13,
                  top: -s * 0.16,
                  bottom: legHeight,
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _HeadphonesPainter(),
                    ),
                  ),
                ),
              if (showSleepZ)
                Positioned(
                  right: -s * 0.24,
                  top: -s * 0.18,
                  child: AnimatedBuilder(
                    animation: _ambientController,
                    builder: (context, _) {
                      final t = _ambientController.value;
                      final drift = -t * 5.0;
                      final fade = (1.0 - (t - 0.5).abs() * 1.4).clamp(0.35, 1.0);
                      return Transform.translate(
                        offset: Offset(0, drift),
                        child: Opacity(
                          opacity: fade,
                          child: Text(
                            'z',
                            style: GoogleFonts.shantellSans(
                              fontSize: max(12.0, s * 0.34),
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                              height: 1.0,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (!widget.studyProps && widget.mood == MascotMood.focusing)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: max(8.0, s * 0.24),
                    height: max(8.0, s * 0.24),
                    decoration: BoxDecoration(
                      color: AppColors.greenLive,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.ink, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEye(double eyeSize) {
    final closed = _isBlinking || widget.mood == MascotMood.paused;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      width: eyeSize,
      height: closed ? max(2.0, eyeSize * 0.25) : eyeSize,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(eyeSize),
      ),
    );
  }
}

class _HeadphonesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bandPaint = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2.4, w * 0.06)
      ..strokeCap = StrokeCap.round;

    final arcRect = Rect.fromLTRB(
      w * 0.09,
      h * 0.02,
      w * 0.91,
      h * 0.96,
    );
    canvas.drawArc(arcRect, pi, pi, false, bandPaint);

    final cupWidth = w * 0.14;
    final cupHeight = h * 0.34;
    final cupTop = h * 0.44;

    final fillPaint = Paint()
      ..color = AppColors.orangeAccent
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, w * 0.032);

    final leftCup = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.01, cupTop, cupWidth, cupHeight),
      Radius.circular(cupWidth / 2),
    );
    final rightCup = RRect.fromRectAndRadius(
      Rect.fromLTWH(w - w * 0.01 - cupWidth, cupTop, cupWidth, cupHeight),
      Radius.circular(cupWidth / 2),
    );

    canvas.drawRRect(leftCup, fillPaint);
    canvas.drawRRect(leftCup, strokePaint);
    canvas.drawRRect(rightCup, fillPaint);
    canvas.drawRRect(rightCup, strokePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BrandWordmark extends StatelessWidget {
  const BrandWordmark({
    super.key,
    this.fontSize = 20,
    this.text = 'beat the scroll',
  });

  final double fontSize;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.shantellSans(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
        letterSpacing: -fontSize * 0.03,
        height: 1.0,
      ),
    );
  }
}
