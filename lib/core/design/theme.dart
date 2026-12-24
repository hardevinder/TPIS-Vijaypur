import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tokens.dart';

/// Transparent system bars whose icons stay readable. [header] is the
/// brightness behind the status bar when it differs from the page.
SystemUiOverlayStyle systemBars(Brightness page, {Brightness? header}) {
  Brightness icons(Brightness b) =>
      b == Brightness.dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: header ?? page,
    statusBarIconBrightness: icons(header ?? page),
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons(page),
    systemNavigationBarContrastEnforced: false,
  );
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final c = dark ? TpisColors.dark : TpisColors.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.pathseeker,
    brightness: brightness,
    primary: dark ? const Color(0xFF9DB2FF) : Brand.pathseeker,
    onPrimary: dark ? Brand.midnight : Colors.white,
    surface: c.card,
    onSurface: dark ? const Color(0xFFF2F5FC) : const Color(0xFF0B1630),
    onSurfaceVariant: c.textSoft,
    error: c.danger,
  );
  final base = ThemeData(
      useMaterial3: true, brightness: brightness, colorScheme: scheme);
  final text = base.textTheme.copyWith(
    headlineSmall: base.textTheme.headlineSmall
        ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -.2),
    titleLarge:
        base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    titleMedium:
        base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    labelLarge:
        base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );
  final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Corner.m),
      side: BorderSide(color: c.stroke));
  OutlineInputBorder border(Color color, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(Corner.s),
      borderSide: BorderSide(color: color, width: w));

  return base.copyWith(
    extensions: [c],
    textTheme: text,
    scaffoldBackgroundColor: c.canvas,
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: c.canvas,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 1,
      // Title and status icon colours are left to AppBar, which derives them
      // from each bar's own colours.
    ),
    cardTheme: CardThemeData(
        color: c.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape,
        surfaceTintColor: Colors.transparent),
    dividerTheme: DividerThemeData(color: c.stroke, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.card,
      border: border(c.stroke),
      enabledBorder: border(c.stroke),
      focusedBorder: border(scheme.primary, 2),
      errorBorder: border(c.danger),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: Space.l, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size(64, 48),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Corner.s)))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(64, 48),
            side: BorderSide(color: scheme.outlineVariant),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Corner.s)))),
    chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
        side: BorderSide(color: c.stroke),
        backgroundColor: c.card),
    navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.card,
        elevation: 2,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow),
    navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.card, labelType: NavigationRailLabelType.all),
    bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(Corner.l)))),
    dialogTheme: DialogThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Corner.l))),
    snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Corner.s))),
    listTileTheme: ListTileThemeData(iconColor: scheme.primary),
  );
}

/// Light, dark or system. A device setting, so it survives sign-out.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.system);
  static final instance = ThemeController._();
  static const _key = 'tpis.app.themeMode';

  Future<void> load() async {
    final v = (await SharedPreferences.getInstance()).getString(_key);
    value = ThemeMode.values
        .firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
  }

  Future<void> set(ThemeMode mode) async {
    value = mode;
    await (await SharedPreferences.getInstance()).setString(_key, mode.name);
  }
}
