import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme.dart';

class _AvatarPalette {
  const _AvatarPalette({required this.bg, required this.fg});
  final Color bg;
  final Color fg;
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.email = '',
    this.size = 36,
    this.borderWidth = 1.8,
    this.shadowOffset = 2.0,
  });

  final String name;
  final String email;
  final double size;
  final double borderWidth;
  final double shadowOffset;

  static const _palettes = <_AvatarPalette>[
    _AvatarPalette(bg: Color(0xFFFFF3E6), fg: AppColors.ink),
    _AvatarPalette(bg: Color(0xFFE0F2FE), fg: Color(0xFF0369A1)),
    _AvatarPalette(bg: Color(0xFFDCFCE7), fg: Color(0xFF15803D)),
    _AvatarPalette(bg: Color(0xFFF5F3FF), fg: Color(0xFF6D28D9)),
    _AvatarPalette(bg: Color(0xFFFFFBEB), fg: Color(0xFFB45309)),
  ];

  String get _initial {
    final cleanName = name.trim();
    if (cleanName.isNotEmpty) {
      return cleanName.substring(0, 1).toUpperCase();
    }
    final cleanEmail = email.trim();
    if (cleanEmail.isNotEmpty) {
      return cleanEmail.substring(0, 1).toUpperCase();
    }
    return 'S';
  }

  _AvatarPalette get _palette {
    final seed = (name.trim().isNotEmpty ? name.trim() : email.trim())
        .toLowerCase();
    if (seed.isEmpty) return _palettes.first;
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return _palettes[hash % _palettes.length];
  }

  static Widget heroFlightShuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final target = toHeroContext.widget as Hero;
    return Material(
      type: MaterialType.transparency,
      child: FittedBox(
        fit: BoxFit.contain,
        child: target.child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palette;
    final radius = (size * 0.28).clamp(8.0, 26.0);

    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: palette.bg,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: AppColors.ink, width: borderWidth),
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
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _initial,
            style: GoogleFonts.spaceGrotesk(
              fontSize: (size * 0.46).clamp(14.0, 38.0),
              fontWeight: FontWeight.w700,
              color: palette.fg,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}
