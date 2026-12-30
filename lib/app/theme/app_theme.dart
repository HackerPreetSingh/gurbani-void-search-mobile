import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/settings/presentation/display_settings_notifier.dart';

/// "Surmai & Basanti" palette.
///
/// Surmai (Khalsa navy blue) and Basanti (warm yellow-saffron) are the two
/// Nishan Sahib colours affirmed by the Akal Takht (Sikh Rehat Maryada).
/// Day mode sits on a marble-ivory background (Sri Harmandir Sahib); night mode
/// on a deep surmai background with warm cream Gurbani text, like the "Midnight"
/// reading themes of established Gurbani apps.
abstract final class AppPalette {
  // Day
  static const surmai = Color(0xFF1F3A5F);
  static const basanti = Color(0xFFE3A21A);
  static const ivory = Color(0xFFFBF8F1);
  static const ink = Color(0xFF1C1B1F);

  /// Mid surmai blue, readable on both day and night backgrounds (category badges, stats).
  static const surmaiMid = Color(0xFF4A78B5);

  // Night
  static const surmaiNight = Color(0xFF0E1420);
  static const surmaiSoft = Color(0xFF9DB4D6);
  static const basantiBright = Color(0xFFF5C04A);
  static const cream = Color(0xFFF3EEE3);
}

abstract final class AppTheme {
  static ThemeData light({TextBoldness boldness = TextBoldness.normal}) {
    final cs = ColorScheme.fromSeed(seedColor: AppPalette.surmai, brightness: Brightness.light).copyWith(
      primary: AppPalette.surmai,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFD8E3F2),
      onPrimaryContainer: const Color(0xFF0F2440),
      secondary: AppPalette.basanti,
      onSecondary: AppPalette.ink,
      secondaryContainer: const Color(0xFFFBE9C2),
      onSecondaryContainer: const Color(0xFF4A3300),
      tertiary: const Color(0xFF8C5A00),
      onTertiary: Colors.white,
      surface: AppPalette.ivory,
      onSurface: AppPalette.ink,
      onSurfaceVariant: const Color(0xFF4F5B6B),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF6F1E6),
      surfaceContainer: const Color(0xFFF1EBDD),
      surfaceContainerHigh: const Color(0xFFECE4D3),
      surfaceContainerHighest: const Color(0xFFE6DDCA),
      outline: const Color(0xFFB9AE96),
      outlineVariant: const Color(0xFFE2D9C6),
    );
    return _build(cs, boldness);
  }

  static ThemeData dark({TextBoldness boldness = TextBoldness.normal}) {
    final cs = ColorScheme.fromSeed(seedColor: AppPalette.surmai, brightness: Brightness.dark).copyWith(
      primary: AppPalette.surmaiSoft,
      onPrimary: const Color(0xFF0E1F36),
      primaryContainer: const Color(0xFF23395A),
      onPrimaryContainer: const Color(0xFFD8E3F2),
      secondary: AppPalette.basantiBright,
      onSecondary: const Color(0xFF2B1D00),
      secondaryContainer: const Color(0xFF4A3A10),
      onSecondaryContainer: const Color(0xFFFBE3A6),
      tertiary: const Color(0xFFE9B96E),
      onTertiary: const Color(0xFF2B1D00),
      surface: AppPalette.surmaiNight,
      onSurface: AppPalette.cream,
      onSurfaceVariant: const Color(0xFFA9B4C6),
      surfaceContainerLowest: const Color(0xFF0A0F18),
      surfaceContainerLow: const Color(0xFF121A28),
      surfaceContainer: const Color(0xFF172033),
      surfaceContainerHigh: const Color(0xFF1D283D),
      surfaceContainerHighest: const Color(0xFF243048),
      outline: const Color(0xFF3A4760),
      outlineVariant: const Color(0xFF2A3549),
    );
    return _build(cs, boldness);
  }

  static const _gurmukhiFont = 'NotoSansGurmukhi';
  static const _webFallback = ['RobotoLatin'];

  static ThemeData _build(ColorScheme cs, TextBoldness boldness) {
    final isBold = boldness.isBold;
    final bold = boldness.weight; // w700 Normal, w900 Bold
    final isDark = cs.brightness == Brightness.dark;
    var base = (isDark ? ThemeData.dark() : ThemeData.light()).textTheme.apply(
          bodyColor: cs.onSurface,
          displayColor: cs.onSurface,
        );
    // Web: the base styles carry the browser platform's own font (e.g. ".AppleSystemUIFont" on a
    // Mac), which wins over ThemeData.fontFamily; Gurmukhi then came from a downloaded Regular-only
    // font and Normal / Bold looked the same. So the fonts are named on every style there.
    // (Phones: the system fonts have all weights; unchanged.)
    if (kIsWeb) base = base.apply(fontFamily: _gurmukhiFont, fontFamilyFallback: _webFallback);
    TextStyle web(TextStyle s) => kIsWeb ? s.copyWith(fontFamily: _gurmukhiFont, fontFamilyFallback: _webFallback) : s;
    TextStyle? b(TextStyle? s, {double? size, FontWeight? weight}) =>
        s?.copyWith(fontSize: size, fontWeight: weight ?? bold, color: cs.onSurface);

    final textTheme = isBold
        ? base.copyWith(
            displayLarge: b(base.displayLarge, weight: FontWeight.w900),
            displayMedium: b(base.displayMedium, weight: FontWeight.w900),
            displaySmall: b(base.displaySmall, weight: FontWeight.w900),
            headlineLarge: b(base.headlineLarge, weight: FontWeight.w900),
            headlineMedium: b(base.headlineMedium, weight: FontWeight.w900),
            headlineSmall: b(base.headlineSmall, weight: FontWeight.w900),
            titleLarge: b(base.titleLarge, size: 22),
            titleMedium: b(base.titleMedium, size: 18),
            titleSmall: b(base.titleSmall, size: 16),
            bodyLarge: b(base.bodyLarge, size: 18),
            bodyMedium: b(base.bodyMedium, size: 16),
            bodySmall: base.bodySmall?.copyWith(fontSize: 14, fontWeight: bold, color: cs.onSurfaceVariant),
            labelLarge: b(base.labelLarge, size: 15),
            labelMedium: b(base.labelMedium, size: 14),
            labelSmall: b(base.labelSmall, size: 13),
          )
        : base.copyWith(
            titleLarge: base.titleLarge?.copyWith(fontSize: 22),
            titleMedium: base.titleMedium?.copyWith(fontSize: 18),
            bodyLarge: base.bodyLarge?.copyWith(fontSize: 18),
            bodyMedium: base.bodyMedium?.copyWith(fontSize: 16),
            labelLarge: base.labelLarge?.copyWith(fontSize: 15),
          );

    // Tab labels replace the text style (not merged with the text theme), so they name the fonts too.
    final selectedLabel = web(TextStyle(fontSize: 14, fontWeight: isBold ? bold : FontWeight.w600, color: cs.onSurface));
    final unselectedLabel =
        web(TextStyle(fontSize: 14, fontWeight: isBold ? bold : FontWeight.w500, color: cs.onSurfaceVariant));

    return ThemeData(
      useMaterial3: true,
      fontFamily: _gurmukhiFont,
      // Web: Latin text needs its own Bold / Black files (see pubspec.yaml, RobotoLatin);
      // phones use the system font, which has all weights.
      fontFamilyFallback: kIsWeb ? _webFallback : null,
      brightness: cs.brightness,
      colorScheme: cs,
      scaffoldBackgroundColor: cs.surface,
      textTheme: textTheme,
      dividerColor: cs.outlineVariant,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        iconTheme: IconThemeData(color: cs.primary),
        actionsIconTheme: IconThemeData(color: cs.primary),
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: cs.onSurface,
          fontWeight: isBold ? bold : FontWeight.w700,
          fontSize: 22,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isDark ? cs.surfaceContainer : cs.surfaceContainerLowest,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: cs.outlineVariant),
        ),
      ),
      // The dim behind dialogs, bottom sheets and the drawer: material_ui 1.12 changed the default from
      // black 54% to the scrim colour at 32%; kept at 54% so the app looks as before (user's wish).
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        barrierColor: Colors.black54,
      ),
      bottomSheetTheme: const BottomSheetThemeData(modalBarrierColor: Colors.black54),
      drawerTheme: DrawerThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        scrimColor: Colors.black54,
      ),
      listTileTheme: ListTileThemeData(iconColor: cs.primary),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(backgroundColor: cs.primary, foregroundColor: cs.onPrimary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(backgroundColor: cs.primary, foregroundColor: cs.onPrimary),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(foregroundColor: cs.primary, side: BorderSide(color: cs.primary)),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: cs.primary)),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: cs.secondary,
        foregroundColor: cs.onSecondary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? cs.onSecondary : null),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? cs.secondary : null),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? cs.surfaceContainerHighest : AppPalette.surmai,
        contentTextStyle: web(TextStyle(color: isDark ? cs.onSurface : Colors.white, fontSize: 15)),
        behavior: SnackBarBehavior.floating,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: cs.primary),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cs.surfaceContainer,
        indicatorColor: cs.secondaryContainer,
        selectedIconTheme: IconThemeData(color: cs.onSecondaryContainer),
        unselectedIconTheme: IconThemeData(color: cs.onSurfaceVariant),
        selectedLabelTextStyle: selectedLabel,
        unselectedLabelTextStyle: unselectedLabel,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cs.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        indicatorColor: cs.secondaryContainer,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? cs.onSecondaryContainer : cs.onSurfaceVariant),
        ),
        // 5 tabs: a bit smaller so "Hukamnama" fits on narrow phones.
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => (s.contains(WidgetState.selected) ? selectedLabel : unselectedLabel).copyWith(fontSize: 12.5),
        ),
      ),
    );
  }
}
