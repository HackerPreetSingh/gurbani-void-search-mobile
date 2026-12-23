import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/sources/settings_data_source.dart';
import '../domain/models/display_settings.dart';

abstract class DisplaySettingsBaseNotifier extends AsyncNotifier<DisplaySettings> {
  String get storageKey;

  @override
  Future<DisplaySettings> build() async {
    return ref.watch(settingsDataSourceProvider).getDisplaySettings(storageKey);
  }

  Future<void> updateSettings(DisplaySettings settings) async {
    state = AsyncData(settings);
    await ref.read(settingsDataSourceProvider).saveDisplaySettings(storageKey, settings);
  }

  /// Applies one change to the current settings and saves them, e.g.
  /// `change((s) => s.copyWith(showVishrams: !s.showVishrams))`.
  Future<void> change(DisplaySettings Function(DisplaySettings current) edit) =>
      updateSettings(edit(state.value ?? DisplaySettings.defaults()));

  /// Gurmukhi text size (settings slider and pinch-to-zoom).
  Future<void> updateFontSizeGurmukhi(double size) => change((s) => s.copyWith(fontSizeGurmukhi: size));
}

class ShabadDisplaySettingsNotifier extends DisplaySettingsBaseNotifier {
  @override
  String get storageKey => SettingsDataSource.shabadKey;
}

class BaniDisplaySettingsNotifier extends DisplaySettingsBaseNotifier {
  @override
  String get storageKey => SettingsDataSource.baniKey;
}

final shabadSettingsProvider = AsyncNotifierProvider<ShabadDisplaySettingsNotifier, DisplaySettings>(() {
  return ShabadDisplaySettingsNotifier();
});

final baniSettingsProvider = AsyncNotifierProvider<BaniDisplaySettingsNotifier, DisplaySettings>(() {
  return BaniDisplaySettingsNotifier();
});

/// Text weight chosen in About (user's choice 2026-12-23: two options only):
/// * Normal = the former "Bold" look: text and Gurbani w700, titles w800.
/// * Bold = the former "Extra bold" look: everything w900 (Black font file).
/// The app's text is always drawn with the heavier styles, so [isBold] is always true
/// (the old light look, w400/w500, is no longer offered).
enum TextBoldness {
  normal('Normal'),
  bold('Bold');

  const TextBoldness(this.label);
  final String label;

  bool get isBold => true;

  /// Weight for text and Gurbani Tukks: w700, or w900 in Bold.
  FontWeight get weight => this == bold ? FontWeight.w900 : FontWeight.w700;

  /// Weight for titles and headings: w800, or w900 in Bold.
  FontWeight get strongWeight => this == bold ? FontWeight.w900 : FontWeight.w800;
}

/// Weight for text and Gurbani Tukks (`isBold ? boldWeight : ...`): w700 Normal, w900 Bold.
/// Kept up to date by [TextBoldnessNotifier]. Switching changes the app theme, so every
/// widget that uses `Theme.of(context)` rebuilds and picks the new weight up.
FontWeight boldWeight = FontWeight.w700;

/// Weight for titles (`isBold ? strongBoldWeight : FontWeight.bold`): w800 Normal, w900 Bold.
FontWeight strongBoldWeight = FontWeight.w800;

class TextBoldnessNotifier extends AsyncNotifier<TextBoldness> {
  @override
  Future<TextBoldness> build() async {
    final level = TextBoldness.values[await ref.watch(settingsDataSourceProvider).getBoldLevel()];
    boldWeight = level.weight;
    strongBoldWeight = level.strongWeight;
    return level;
  }

  Future<void> setLevel(TextBoldness level) async {
    boldWeight = level.weight;
    strongBoldWeight = level.strongWeight;
    state = AsyncData(level);
    await ref.read(settingsDataSourceProvider).saveBoldLevel(level.index);
  }
}

final textBoldnessProvider = AsyncNotifierProvider<TextBoldnessNotifier, TextBoldness>(TextBoldnessNotifier.new);

/// Always true (see [TextBoldness]); kept so widgets use `isBold ? boldWeight : ...`.
/// Watching it also rebuilds a widget when Normal / Bold changes (so [boldWeight] is picked up).
final boldTextSettingsProvider = Provider<AsyncValue<bool>>(
  (ref) => ref.watch(textBoldnessProvider).whenData((l) => l.isBold),
);

class ThemeModeNotifier extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() async {
    return ref.watch(settingsDataSourceProvider).getThemeMode();
  }

  Future<void> toggleThemeMode() async {
    final current = state.value ?? ThemeMode.light;
    final updated = current == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    state = AsyncData(updated);
    await ref.read(settingsDataSourceProvider).saveThemeMode(updated);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = AsyncData(mode);
    await ref.read(settingsDataSourceProvider).saveThemeMode(mode);
  }
}

final themeModeSettingsProvider = AsyncNotifierProvider<ThemeModeNotifier, ThemeMode>(() {
  return ThemeModeNotifier();
});
