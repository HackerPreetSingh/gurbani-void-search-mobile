import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/widgets/big_text_layout.dart';
import '../../../../settings/domain/models/display_settings.dart';
import '../../../../settings/presentation/display_settings_notifier.dart';
import 'gurbani_settings_control.dart';

/// Display settings for reading screens. One dialog for both kinds:
/// * Shabad / Ang screens ([isBani] false): saved under the Shabad settings.
/// * Nitnem Banis ([isBani] true): saved under the Bani settings, and also shows
///   the Maryada choice and (Jaap Sahib only) the paragraph view switch.
///
/// Spanish and Urdu transliteration are supported by [DisplaySettings]
/// but not offered here yet; add a [GurbaniSettingsControl] to show them.
class DisplaySettingsDialog extends ConsumerWidget {
  const DisplaySettingsDialog({
    super.key,
    required this.initialSettings,
    this.isBani = false,
    this.baniId,
  });

  final DisplaySettings initialSettings;
  final bool isBani;
  final int? baniId;

  static const _jaapSahibId = 4;
  static const _itemStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w500);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncNotifierProvider<DisplaySettingsBaseNotifier, DisplaySettings> provider =
        isBani ? baniSettingsProvider : shabadSettingsProvider;
    final s = ref.watch(provider).value ?? initialSettings;
    final notifier = ref.read(provider.notifier);
    final cs = Theme.of(context).colorScheme;
    final themeMode = ref.watch(themeModeSettingsProvider).value;
    final isDark = themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system && Theme.of(context).brightness == Brightness.dark);

    return AlertDialog(
      title: const Text('Display Settings'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dark Mode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              secondary: Icon(
                isDark ? Icons.dark_mode : Icons.light_mode_outlined,
                color: isDark ? cs.secondary : cs.primary,
              ),
              value: isDark,
              onChanged: (val) => ref
                  .read(themeModeSettingsProvider.notifier)
                  .setThemeMode(val ? ThemeMode.dark : ThemeMode.light),
            ),
            const Divider(),
            // --- GURBANI TEXT WEIGHT (reading screens only; the app's text: About > Text Weight) ---
            AdaptiveActionRow(
              letterFontSize: 15,
              content: const Text('Gurbani Text', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              action: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: const [
                    ButtonSegment(value: false, label: Text('Normal', style: TextStyle(fontWeight: FontWeight.w700))),
                    ButtonSegment(value: true, label: Text('Bold', style: TextStyle(fontWeight: FontWeight.w900))),
                  ],
                  selected: {s.gurbaniBold},
                  onSelectionChanged: (v) => notifier.change((s) => s.copyWith(gurbaniBold: v.first)),
                ),
            ),
            const Divider(),
            if (isBani) ...[
              const Text('Bani Maryada Version', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cs.outline),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<BaniMaryada>(
                    value: s.maryada,
                    isExpanded: true,
                    itemHeight: _itemHeight,
                    items: const [
                      DropdownMenuItem(value: BaniMaryada.sgpc, child: Text('SGPC / Darbar Sahib (Default)')),
                      DropdownMenuItem(value: BaniMaryada.taksal, child: Text('Damdami Taksal')),
                      DropdownMenuItem(value: BaniMaryada.budhaDal, child: Text('Shiromani Panth Akali Budha Dal')),
                      DropdownMenuItem(value: BaniMaryada.medium, child: Text('Medium / Standard')),
                    ],
                    onChanged: (val) {
                      if (val != null) notifier.change((s) => s.copyWith(maryada: val));
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Divider(),
            ],
            // --- GURMUKHI TUKK (one of the three Gurbani texts, see [_lastOn]) ---
            GurbaniSettingsControl(
              label: 'Gurmukhi',
              isVisible: s.showGurmukhi,
              size: s.fontSizeGurmukhi,
              maxSize: DisplaySettings.maxFontSizeGurmukhi,
              switchEnabled: !_lastOn(s, s.showGurmukhi),
              note: _lastOn(s, s.showGurmukhi) ? _lastOnNote : null,
              onToggle: (_) => notifier.change((s) => s.copyWith(showGurmukhi: !s.showGurmukhi)),
              onSizeChanged: notifier.updateFontSizeGurmukhi,
            ),
            const Divider(),

            // --- PUNJABI MEANING ---
            GurbaniSettingsControl(
              label: 'Punjabi Meaning',
              isVisible: s.showPunjabiMeaning,
              size: s.fontSizePunjabiMeaning,
              onToggle: (_) => notifier.change((s) => s.copyWith(showPunjabiMeaning: !s.showPunjabiMeaning)),
              onSizeChanged: (v) => notifier.change((s) => s.copyWith(fontSizePunjabiMeaning: v)),
            ),
            if (s.showPunjabiMeaning)
              _sourcePicker<PunjabiTeekaSource>(
                cs,
                value: s.punjabiTeekaSource,
                items: const {
                  PunjabiTeekaSource.ss: 'Prof. Sahib Singh Ji Teeka (Default)',
                  PunjabiTeekaSource.ft: 'Fareedkot Steek',
                  PunjabiTeekaSource.ms: 'Giani Manmohan Singh Teeka',
                },
                onChanged: (v) => notifier.change((s) => s.copyWith(punjabiTeekaSource: v)),
              ),
            const Divider(),

            // --- ENGLISH MEANING ---
            GurbaniSettingsControl(
              label: 'English Meaning',
              isVisible: s.showEnglishMeaning,
              size: s.fontSizeMeaning,
              onToggle: (_) => notifier.change((s) => s.copyWith(showEnglishMeaning: !s.showEnglishMeaning)),
              onSizeChanged: (v) => notifier.change((s) => s.copyWith(fontSizeMeaning: v)),
            ),
            if (s.showEnglishMeaning)
              _sourcePicker<EnglishTranslationSource>(
                cs,
                value: s.englishTranslationSource,
                items: const {
                  EnglishTranslationSource.bdb: 'Standard Translation (BaniDB)',
                  EnglishTranslationSource.ms: 'Sant Singh Khalsa / Manmohan Singh',
                },
                onChanged: (v) => notifier.change((s) => s.copyWith(englishTranslationSource: v)),
              ),
            const Divider(),

            // --- HINDI ---
            GurbaniSettingsControl(
              label: 'Hindi Transliteration',
              isVisible: s.showHindi,
              size: s.fontSizeHindi,
              switchEnabled: !_lastOn(s, s.showHindi),
              note: _lastOn(s, s.showHindi) ? _lastOnNote : null,
              onToggle: (_) => notifier.change((s) => s.copyWith(showHindi: !s.showHindi)),
              onSizeChanged: (v) => notifier.change((s) => s.copyWith(fontSizeHindi: v)),
            ),
            const Divider(),
            // --- ENGLISH TRANSLITERATION (size shared with Urdu, see [GurbaniVerseView]) ---
            GurbaniSettingsControl(
              label: 'English Transliteration',
              isVisible: s.showTransliteration,
              size: s.fontSizeEnglish,
              switchEnabled: !_lastOn(s, s.showTransliteration),
              note: _lastOn(s, s.showTransliteration) ? _lastOnNote : null,
              onToggle: (_) => notifier.change((s) => s.copyWith(showTransliteration: !s.showTransliteration)),
              onSizeChanged: (v) => notifier.change((s) => s.copyWith(fontSizeEnglish: v)),
            ),
            const Divider(),
            GurbaniSettingsControl(
              label: 'Hindi Meaning',
              isVisible: s.showHindiMeaning,
              size: s.fontSizeHindiMeaning,
              onToggle: (_) => notifier.change((s) => s.copyWith(showHindiMeaning: !s.showHindiMeaning)),
              onSizeChanged: (v) => notifier.change((s) => s.copyWith(fontSizeHindiMeaning: v)),
            ),
            const Divider(),

            // --- RECITATION ---
            _switch('Pauses (Vishrams)', s.showVishrams,
                () => notifier.change((s) => s.copyWith(showVishrams: !s.showVishrams))),
            // Larivaar joins the Gurmukhi words: greyed out while Gurmukhi is off.
            _switch('Larivaar Continuous Script', s.showLarivaar,
                () => notifier.change((s) => s.copyWith(showLarivaar: !s.showLarivaar)),
                enabled: s.showGurmukhi, note: s.showGurmukhi ? null : 'Only with Gurmukhi on.'),
            if (isBani && baniId == _jaapSahibId) ...[
              const Divider(),
              _switch(
                'Jaap Sahib Paragraph View',
                s.showJaapSahibParagraphView,
                () => notifier.change((s) => s.copyWith(showJaapSahibParagraphView: !s.showJaapSahibParagraphView)),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }

  /// An on/off row without a size slider.
  static Widget _switch(String label, bool value, VoidCallback onToggle, {bool enabled = true, String? note}) =>
      GurbaniSettingsControl(
        label: label,
        isVisible: value,
        size: 0,
        isVisibilityOnly: true,
        switchEnabled: enabled,
        note: note,
        onToggle: (_) => onToggle(),
        onSizeChanged: (_) {},
      );

  /// True for the only Gurbani text (Gurmukhi, Hindi or English transliteration) still on:
  /// its switch is greyed out, because at least one must stay on.
  static bool _lastOn(DisplaySettings s, bool isOn) => isOn && s.gurbaniTextsOn == 1;

  static const _lastOnNote = 'At least one of Gurmukhi, Hindi or English transliteration stays on.';

  /// Dropdown under a meaning row to choose whose Teeka / translation is shown.
  static Widget _sourcePicker<T>(
    ColorScheme cs, {
    required T value,
    required Map<T, String> items,
    required ValueChanged<T> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0, bottom: 8.0, top: 2.0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cs.outline),
        ),
        child: DropdownButtonHideUnderline(
          child: Builder(
            builder: (context) => DropdownButton<T>(
            value: value,
            isExpanded: true,
            itemHeight: _itemHeight,
            items: [
              for (final e in items.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value, style: _itemStyle)),
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
          ),
        ),
      ),
    );
  }

  /// Dropdown item height: at least 48, and taller when a name needs two lines (narrow
  /// phones, large system text), so it is not cut off (e.g. "SGPC / Darbar Sahib (Default)").
  static const double? _itemHeight = null;
}
