import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoTextThemeData, NoDefaultCupertinoThemeData;
import 'package:material_ui/material_ui.dart';

import 'platform.dart';

/// Ranglar webdagi DESIGN.md ("Klinika") dan. Vidjetlarda faqat shular ishlatiladi.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.card,
    required this.border,
    required this.shadow,
    required this.ink,
    required this.inkMuted,
    required this.hairline,
    required this.tile,
    required this.link,
    required this.danger,
    required this.orbs,
  });

  static const accent = Color(0xFF2EE6A6);
  static const onAccent = Color(0xFF0B4F5C);

  final Color bg, card, border, shadow, ink, inkMuted, hairline, tile, link;
  final Color danger;
  final List<Color> orbs;

  static const light = AppColors(
    bg: Color(0xFFF5FAFB),
    card: Color(0x94FFFFFF),
    border: Color(0xBFFFFFFF),
    shadow: Color(0x1F0B4F5C),
    ink: Color(0xFF0B4F5C),
    // Webda .58, lekin mayda matnda kontrast 4.5:1 dan past chiqadi
    inkMuted: Color(0xBF0B4F5C),
    hairline: Color(0x1F0B4F5C),
    tile: Color(0x120B4F5C),
    link: Color(0xFF0B7A8C),
    danger: Color(0xFFD7263D),
    orbs: [Color(0x572EE6A6), Color(0x380B7A8C), Color(0x1F0B4F5C)],
  );

  static const dark = AppColors(
    bg: Color(0xFF071E24),
    card: Color(0x73143C46),
    border: Color(0x29FFFFFF),
    shadow: Color(0x61000000),
    ink: Color(0xFFF2F7F8),
    inkMuted: Color(0x99F2F7F8),
    hairline: Color(0x24FFFFFF),
    tile: Color(0x14FFFFFF),
    link: accent,
    danger: Color(0xFFFF6B7A),
    orbs: [Color(0x332EE6A6), Color(0x590B7A8C), Color(0x142EE6A6)],
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) =>
      other == null || t < .5 ? this : other;
}

extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}

ThemeData appTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? AppColors.light : AppColors.dark;

  TextStyle style(
    double size,
    FontWeight weight,
    double height, [
    double em = 0,
  ]) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: size * em,
    color: c.ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide(color: color, width: width),
      );

  return ThemeData(
    brightness: brightness,
    fontFamily: 'Inter',
    // Shisha ko'rinishda to'lqin yo'q: bosilgan joy shunchaki to'qlashadi
    splashFactory: liquidGlass ? NoSplash.splashFactory : null,
    highlightColor: liquidGlass ? c.ink.withValues(alpha: .08) : null,
    // Shisha dialog va panel yozuvlari ham ilova shriftida
    cupertinoOverrideTheme: liquidGlass
        ? NoDefaultCupertinoThemeData(
            textTheme: CupertinoTextThemeData(
              textStyle: style(
                17,
                FontWeight.w400,
                1.3,
              ).copyWith(fontFamily: 'Inter'),
            ),
          )
        : null,
    scaffoldBackgroundColor: c.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      brightness: brightness,
      primary: AppColors.accent,
      onPrimary: AppColors.onAccent,
      surface: c.bg,
      onSurface: c.ink,
      error: c.danger,
    ),
    extensions: [c],
    dialogTheme: DialogThemeData(
      backgroundColor: brightness == Brightness.light
          ? Colors.white
          : const Color(0xFF0E2E36),
      titleTextStyle: style(
        21,
        FontWeight.w600,
        1.19,
      ).copyWith(fontFamily: 'Inter'),
      contentTextStyle: style(
        15,
        FontWeight.w400,
        1.33,
      ).copyWith(fontFamily: 'Inter'),
    ),
    textTheme: TextTheme(
      displayLarge: style(40, FontWeight.w600, 1, -.0125), // halqadagi son
      headlineLarge: style(34, FontWeight.w700, 1.12, -.02), // ekran sarlavhasi
      titleLarge: style(21, FontWeight.w600, 1.19, -.01),
      titleMedium: style(17, FontWeight.w600, 1.24),
      bodyLarge: style(17, FontWeight.w400, 1.47),
      bodyMedium: style(15, FontWeight.w400, 1.33),
      bodySmall: style(14, FontWeight.w400, 1.43),
      labelSmall: style(12, FontWeight.w400, 1.3),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.tile,
      selectedColor: AppColors.accent,
      side: BorderSide(color: c.border),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      labelStyle: style(15, FontWeight.w400, 1.2).copyWith(fontFamily: 'Inter'),
      secondaryLabelStyle: style(
        15,
        FontWeight.w600,
        1.2,
      ).copyWith(fontFamily: 'Inter', color: AppColors.onAccent),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: brightness == Brightness.light
          ? const Color(0xFFF7FBFC)
          : const Color(0xFF0E2E36),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: liquidGlass
          ? const RoundedSuperellipseBorder(
              borderRadius: BorderRadius.all(Radius.circular(22)),
            )
          : null,
      backgroundColor: brightness == Brightness.light
          ? const Color(0xFF0B4F5C)
          : const Color(0xFF17424C),
      contentTextStyle: style(
        15,
        FontWeight.w400,
        1.33,
      ).copyWith(fontFamily: 'Inter', color: Colors.white),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        disabledBackgroundColor: AppColors.accent.withValues(alpha: .45),
        disabledForegroundColor: AppColors.onAccent,
        minimumSize: const Size.fromHeight(48),
        shape: const StadiumBorder(),
        textStyle: style(
          17,
          FontWeight.w600,
          1.24,
        ).copyWith(fontFamily: 'Inter'),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: c.tile,
        foregroundColor: c.ink,
        disabledForegroundColor: c.inkMuted,
        side: BorderSide(color: c.border),
        minimumSize: const Size.fromHeight(48),
        shape: const StadiumBorder(),
        textStyle: style(
          17,
          FontWeight.w400,
          1.24,
        ).copyWith(fontFamily: 'Inter'),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.link,
        minimumSize: const Size(44, 44),
        textStyle: style(
          15,
          FontWeight.w400,
          1.33,
        ).copyWith(fontFamily: 'Inter'),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.tile,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      errorMaxLines: 3,
      enabledBorder: border(c.border),
      disabledBorder: border(c.border),
      focusedBorder: border(AppColors.accent, 2),
      errorBorder: border(c.danger),
      focusedErrorBorder: border(c.danger, 2),
    ),
  );
}
