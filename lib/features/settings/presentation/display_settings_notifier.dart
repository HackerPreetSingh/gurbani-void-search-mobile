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

/// Text weight chosen in About: Normal, Bold or Extra bold.
enum TextBoldness {
  normal('Normal'),
  bold('Bold'),
  extraBold('Extra bold');

  const TextBoldness(this.label);
  final String label;

  bool get isBold => this != normal;

  /// The weight used for "bold" text in this mode: w700 (Bold font file) or w900 (Black).
  /// w800 (ExtraBold) looked almost the same as w700, so Extra bold uses the Black file.
  FontWeight get weight => this == extraBold ? FontWeight.w900 : FontWeight.bold;

  /// For text that is already bold in Normal mode (titles, headings): w800 or w900.
  FontWeight get strongWeight => this == extraBold ? FontWeight.w900 : FontWeight.w800;
}

/// Weight for text that is bold when the Bold / Extra bold setting is on
/// (`isBold ? boldWeight : ...`), Gurbani Tukks included: w700, or w900 in Extra bold.
/// Kept up to date by [TextBoldnessNotifier]. Switching Bold <-> Extra bold changes the app
/// theme, so every widget that uses `Theme.of(context)` rebuilds and picks the new weight up.
FontWeight boldWeight = FontWeight.bold;

/// Weight for titles that are already bold in Normal mode
/// (`isBold ? strongBoldWeight : FontWeight.bold`): w800, or w900 in Extra bold.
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

/// Whether text is bold (Bold or Extra bold). Watching it also rebuilds a widget when the
/// mode changes between Bold and Extra bold (so [boldWeight] is picked up).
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
