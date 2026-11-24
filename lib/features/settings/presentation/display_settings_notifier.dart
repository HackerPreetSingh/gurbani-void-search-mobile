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

  Future<void> toggleEnglishMeaning() async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(showEnglishMeaning: !current.showEnglishMeaning);
    await updateSettings(updated);
  }

  Future<void> togglePunjabiMeaning() async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(showPunjabiMeaning: !current.showPunjabiMeaning);
    await updateSettings(updated);
  }

  Future<void> updatePunjabiTeekaSource(PunjabiTeekaSource source) async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(punjabiTeekaSource: source);
    await updateSettings(updated);
  }

  Future<void> updateEnglishTranslationSource(EnglishTranslationSource source) async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(englishTranslationSource: source);
    await updateSettings(updated);
  }

  Future<void> toggleSpanish() async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(showSpanish: !current.showSpanish);
    await updateSettings(updated);
  }

  Future<void> toggleUrduTransliteration() async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(showUrduTransliteration: !current.showUrduTransliteration);
    await updateSettings(updated);
  }

  Future<void> toggleTransliteration() async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(showTransliteration: !current.showTransliteration);
    await updateSettings(updated);
  }

  Future<void> toggleHindiMeaning() async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(showHindiMeaning: !current.showHindiMeaning);
    await updateSettings(updated);
  }

  Future<void> toggleHindi() async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(showHindi: !current.showHindi);
    await updateSettings(updated);
  }

  Future<void> toggleVishrams() async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(showVishrams: !current.showVishrams);
    await updateSettings(updated);
  }

  Future<void> toggleLarivaar() async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(showLarivaar: !current.showLarivaar);
    await updateSettings(updated);
  }

  Future<void> toggleJaapSahibParagraphView() async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(showJaapSahibParagraphView: !current.showJaapSahibParagraphView);
    await updateSettings(updated);
  }

  Future<void> updateFontSizeGurmukhi(double size) async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(fontSizeGurmukhi: size);
    await updateSettings(updated);
  }

  Future<void> updateFontSizeHindi(double size) async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(fontSizeHindi: size);
    await updateSettings(updated);
  }

  Future<void> updateFontSizeEnglish(double size) async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(fontSizeEnglish: size);
    await updateSettings(updated);
  }

  Future<void> updateFontSizeMeaning(double size) async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(fontSizeMeaning: size);
    await updateSettings(updated);
  }

  Future<void> updateFontSizePunjabiMeaning(double size) async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(fontSizePunjabiMeaning: size);
    await updateSettings(updated);
  }

  Future<void> updateFontSizeHindiMeaning(double size) async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(fontSizeHindiMeaning: size);
    await updateSettings(updated);
  }

  Future<void> updateMaryada(BaniMaryada maryada) async {
    final current = state.value ?? DisplaySettings.defaults();
    final updated = current.copyWith(maryada: maryada);
    await updateSettings(updated);
  }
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
