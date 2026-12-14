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

class BoldTextSettingsNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    return ref.watch(settingsDataSourceProvider).getBoldTextSettings();
  }

  Future<void> toggleBoldText() async {
    final current = state.value ?? false;
    final updated = !current;
    state = AsyncData(updated);
    await ref.read(settingsDataSourceProvider).saveBoldTextSettings(updated);
  }

  Future<void> setBoldText(bool val) async {
    state = AsyncData(val);
    await ref.read(settingsDataSourceProvider).saveBoldTextSettings(val);
  }
}

final boldTextSettingsProvider = AsyncNotifierProvider<BoldTextSettingsNotifier, bool>(() {
  return BoldTextSettingsNotifier();
});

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
