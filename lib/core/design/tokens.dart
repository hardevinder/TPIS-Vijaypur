import 'package:flutter/material.dart';

import '../../auth/role_manager.dart';

/// TPIS design tokens, derived from the school crest. See
/// docs/ANDROID_DESIGN_SYSTEM.md.
class Brand {
  Brand._();
  static const midnight = Color(0xFF061A38);
  static const navy = Color(0xFF08254C);
  static const pathseeker = Color(0xFF3346A8);
  static const electric = Color(0xFF4F7BFF);
  static const gold = Color(0xFFD6A735);
  static const goldSoft = Color(0xFFF3D27A);
  static const saffron = Color(0xFFF26B1D);
  static const leaf = Color(0xFF2FA84F);
  static const crimson = Color(0xFFE0393E);
  static const teal = Color(0xFF12A5B4);
  static const violet = Color(0xFF7C5CFF);

  static const logo = 'assets/tpis_logo.png';
  static const school = 'The Pathseekers International School';
  static const poweredBy = 'Powered by EduBridge ERP';
  static const motto = 'Find your path · Create your future';
}

class Space {
  Space._();
  static const xs = 4.0, s = 8.0, m = 12.0, l = 16.0, xl = 20.0, xxl = 28.0;
  static const gutter = 16.0;

  /// Widest comfortable column on tablets.
  static const readable = 760.0;
}

class Corner {
  Corner._();
  static const s = 12.0, m = 16.0, l = 22.0;
}

/// Colours that change with light and dark mode, beyond the Material scheme.
@immutable
class TpisColors extends ThemeExtension<TpisColors> {
  final Color canvas, card, muted, stroke, textSoft;
  final Color success, warning, danger, info;

  const TpisColors({
    required this.canvas,
    required this.card,
    required this.muted,
    required this.stroke,
    required this.textSoft,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
  });

  static const light = TpisColors(
    canvas: Color(0xFFF3F5FB),
    card: Color(0xFFFFFFFF),
    muted: Color(0xFFEEF1F8),
    stroke: Color(0x1A0B1B3A),
    textSoft: Color(0xFF51607D),
    success: Color(0xFF1A7F3E),
    warning: Color(0xFF9A5800),
    danger: Color(0xFFC92A2F),
    info: Color(0xFF1D6FD8),
  );

  static const dark = TpisColors(
    canvas: Color(0xFF070E1C),
    card: Color(0xFF101B31),
    muted: Color(0xFF16233D),
    stroke: Color(0x1FFFFFFF),
    textSoft: Color(0xFFA6B2CC),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    info: Color(0xFF60A5FA),
  );

  @override
  TpisColors copyWith() => this;

  @override
  TpisColors lerp(TpisColors? other, double t) =>
      other == null || t < .5 ? this : other;
}

extension TpisContext on BuildContext {
  TpisColors get tpis =>
      Theme.of(this).extension<TpisColors>() ?? TpisColors.light;
  ColorScheme get scheme => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isWide => MediaQuery.sizeOf(this).width >= 840;
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);
}

/// One restrained two-stop gradient per workspace, used only on hero headers.
/// All stops keep white text at 4.5:1 or better.
LinearGradient roleGradient(String role) {
  final colors = switch (AppRoles.normalize(role)) {
    AppRoles.accounts => const [Color(0xFF053B2E), Color(0xFF0B6B4D)],
    AppRoles.hr => const [Color(0xFF2A1650), Color(0xFF7A358F)],
    AppRoles.examination => const [Color(0xFF3B1212), Color(0xFF9B2C2C)],
    AppRoles.frontoffice => const [Brand.navy, Color(0xFF0B6C86)],
    AppRoles.inventoryAdmin ||
    AppRoles.storeIncharge ||
    AppRoles.labIncharge =>
      const [Brand.midnight, Color(0xFF0F5257)],
    AppRoles.healthStaff => const [Brand.midnight, Color(0xFF0E6480)],
    AppRoles.librarian => const [Color(0xFF2A1A0E), Color(0xFF7A4A1E)],
    AppRoles.transport || AppRoles.driver => const [
        Color(0xFF0A2A3A),
        Color(0xFF0E6480)
      ],
    AppRoles.coordinator || AppRoles.admission => const [
        Brand.navy,
        Color(0xFF5B3FC4)
      ],
    _ => const [Brand.midnight, Brand.pathseeker],
  };
  return LinearGradient(
      colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight);
}
