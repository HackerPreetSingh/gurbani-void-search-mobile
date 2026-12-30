import 'package:material_ui/material_ui.dart';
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

/// Weight for app text (`isBold ? boldWeight : ...`): w700 Normal, w900 Bold.
/// Kept up to date by [TextBoldnessNotifier]. Not used for Gurbani on reading screens
/// (that is [DisplaySettings.gurbaniWeight]).
FontWeight boldWeight = FontWeight.w700;

/// Weight for app titles (`isBold ? strongBoldWeight : FontWeight.bold`): w800 Normal, w900 Bold.
FontWeight strongBoldWeight = FontWeight.w800;

bool _appBold = false;

/// App text that has its own weight (a heading, a label): that weight in Normal, w900 in Bold.
FontWeight appWeight(FontWeight normal) => _appBold ? FontWeight.w900 : normal;

class TextBoldnessNotifier extends AsyncNotifier<TextBoldness> {
  @override
  Future<TextBoldness> build() async {
    final level = TextBoldness.values[await ref.watch(settingsDataSourceProvider).getBoldLevel()];
    _apply(level);
    return level;
  }

  Future<void> setLevel(TextBoldness level) async {
    _apply(level);
    state = AsyncData(level);
    _redrawEverything();
    await ref.read(settingsDataSourceProvider).saveBoldLevel(level.index);
  }

  static void _apply(TextBoldness level) {
    boldWeight = level.weight;
    strongBoldWeight = level.strongWeight;
    _appBold = level == TextBoldness.bold;
  }

  /// The weights are plain values read while building, so after a change every screen is built
  /// again once (state such as scroll positions and open screens is kept). Happens only when
  /// the user switches Normal / Bold.
  static void _redrawEverything() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void mark(Element e) {
        e.markNeedsBuild();
        e.visitChildren(mark);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(mark);
    });
  }
}

final textBoldnessProvider = AsyncNotifierProvider<TextBoldnessNotifier, TextBoldness>(TextBoldnessNotifier.new);

/// The app's text weights (About > Text Weight), for app text only (tabs, lists, Tracker,
/// Collections, About...). Gurbani on reading screens has its own Normal / Bold in the
/// display settings ([DisplaySettings.gurbaniBold]).
typedef AppTextWeight = ({FontWeight text, FontWeight strong});

/// Watch this in widgets that use [boldWeight] / [strongBoldWeight]: its value changes when
/// Normal / Bold changes, so they redraw at once (a provider whose value stays the same,
/// like the old always-true `boldTextSettingsProvider`, does not make widgets redraw).
final appTextWeightProvider = Provider<AppTextWeight>((ref) {
  final level = ref.watch(textBoldnessProvider).value ?? TextBoldness.normal;
  return (text: level.weight, strong: level.strongWeight);
});

/// For app widgets (`final isBold = watchAppTextBold(ref);`): watches [appTextWeightProvider]
/// so the widget redraws when About > Text Weight changes, and returns true (app text always
/// uses [boldWeight] / [strongBoldWeight]: w700 / w800 Normal, w900 Bold).
bool watchAppTextBold(WidgetRef ref) {
  ref.watch(appTextWeightProvider);
  return true;
}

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
