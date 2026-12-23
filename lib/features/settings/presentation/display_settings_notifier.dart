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

  /// The weight used for "bold" text in this mode.
  FontWeight get weight => this == extraBold ? FontWeight.w800 : FontWeight.bold;
}

/// Weight for text that is bold when the Bold / Extra bold setting is on
/// (`isBold ? boldWeight : ...`): w700, or w800 in Extra bold. Kept up to date by
/// [TextBoldnessNotifier]. Switching Bold <-> Extra bold changes the app theme, so every
/// widget that uses `Theme.of(context)` rebuilds and picks the new weight up.
FontWeight boldWeight = FontWeight.bold;

class TextBoldnessNotifier extends AsyncNotifier<TextBoldness> {
  @override
  Future<TextBoldness> build() async {
    final level = TextBoldness.values[await ref.watch(settingsDataSourceProvider).getBoldLevel()];
    boldWeight = level.weight;
    return level;
  }

  Future<void> setLevel(TextBoldness level) async {
    boldWeight = level.weight;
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
