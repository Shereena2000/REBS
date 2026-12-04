import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color background = Color(0xFF0A1022);
  static const Color backgroundDeep = Color(0xFF060A18);
  static const Color surface = Color(0xFF131C33);
  static const Color surfaceLight = Color(0xFF1C2A4A);
  static const Color primary = Color(0xFF3D7BFF);
  static const Color accent = Color(0xFF7C5CFF);
  static const Color success = Color(0xFF3ECF8E);
  static const Color pending = Color(0xFFF2A93B);
  static const Color error = Color(0xFFE2564B);
  static const Color textPrimary = Color(0xFFF5F7FB);
  static const Color textSecondary = Color(0xFF8C9BBF);
  static const Color divider = Color(0xFF263355);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, accent],
  );

  /// Deep navy used for selected states; easy on the eyes against the dark UI.
  static const LinearGradient navyGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2A4A8F), Color(0xFF1B2F63)],
  );

  static const LinearGradient successGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2FD39A), Color(0xFF1FA97A)],
  );

  static const LinearGradient warningGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFB347), Color(0xFFF2762E)],
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF111A35), background, backgroundDeep],
  );

  /// A soft elevated-card look: subtle surface gradient plus hairline border.
  static BoxDecoration card({double radius = 20, bool shadow = true}) => BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF17213D), surface],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        boxShadow: shadow
            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 8))]
            : null,
      );
}
