import 'package:flutter/material.dart';
import '../core/haptics.dart';
import '../core/theme.dart';

class TactileBox extends StatefulWidget {
  const TactileBox({
    super.key,
    required this.child,
    this.onTap,
    this.backgroundColor = Colors.white,
    this.borderColor = AppColors.ink,
    this.radius = 14.0,
    this.borderWidth = 1.8,
    this.shadowOffset = 2.0,
    this.padding = const EdgeInsets.all(16),
    this.margin,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color backgroundColor;
  final Color borderColor;
  final double radius;
  final double borderWidth;
  final double shadowOffset;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  @override
  State<TactileBox> createState() => _TactileBoxState();
}

class _TactileBoxState extends State<TactileBox> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final effectiveShadow =
        widget.onTap != null && _isPressed ? 0.0 : widget.shadowOffset;
    final translateOffset =
        widget.onTap != null && _isPressed ? widget.shadowOffset : 0.0;

    final box = AnimatedContainer(
      duration: const Duration(milliseconds: 80),
      curve: Curves.easeOutCubic,
      transform: Matrix4.translationValues(translateOffset, translateOffset, 0),
      padding: widget.padding,
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: widget.borderColor,
          width: widget.borderWidth,
        ),
        boxShadow: effectiveShadow > 0
            ? [
                BoxShadow(
                  color: widget.borderColor,
                  offset: Offset(effectiveShadow, effectiveShadow),
                  blurRadius: 0,
                ),
              ]
            : const [],
      ),
      child: widget.child,
    );

    if (widget.onTap == null) {
      return Container(margin: widget.margin, child: box);
    }

    return Container(
      margin: widget.margin,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          AppHaptics.selection();
          setState(() => _isPressed = true);
        },
        onTapUp: (_) {
          setState(() => _isPressed = false);
          widget.onTap?.call();
        },
        onTapCancel: () => setState(() => _isPressed = false),
        child: box,
      ),
    );
  }
}
