import 'package:flutter/widgets.dart';

class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key, this.extra = 0});

  final double extra;

  static double of(
    BuildContext context, {
    double minimum = 16,
    double extra = 0,
  }) {
    final double viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    final double base = viewPadding > minimum ? viewPadding : minimum;
    return base + extra;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: of(context, extra: extra));
  }
}
