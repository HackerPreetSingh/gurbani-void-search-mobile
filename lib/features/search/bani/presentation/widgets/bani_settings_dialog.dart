import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../settings/domain/models/display_settings.dart';
import '../../../../settings/presentation/display_settings_notifier.dart';
import '../../../shared/presentation/widgets/gurbani_settings_control.dart';

class BaniSettingsDialog extends ConsumerWidget {
  final DisplaySettings initialSettings;
  final int? baniId;

  const BaniSettingsDialog({
    super.key,
    required this.initialSettings,
    this.baniId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentSettings = ref.watch(baniSettingsProvider).value ?? initialSettings;
    final notifier = ref.read(baniSettingsProvider.notifier);
    final themeMode = ref.watch(themeModeSettingsProvider).value;
    final isDark = themeMode == ThemeMode.dark || (themeMode == ThemeMode.system && Theme.of(context).brightness == Brightness.dark);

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
              secondary: Icon(isDark ? Icons.dark_mode : Icons.light_mode_outlined, color: isDark ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.primary),
              value: isDark,
              onChanged: (val) {
                ref.read(themeModeSettingsProvider.notifier).setThemeMode(
                  val ? ThemeMode.dark : ThemeMode.light,
                );
              },
            ),
            const Divider(),
            const Text(
              'Bani Maryada Version',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(context).colorScheme.outline),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<BaniMaryada>(
                  value: currentSettings.maryada,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                      value: BaniMaryada.sgpc,
                      child: Text('SGPC / Darbar Sahib (Default)'),
                    ),
                    DropdownMenuItem(
                      value: BaniMaryada.taksal,
                      child: Text('Damdami Taksal'),
                    ),
                    DropdownMenuItem(
                      value: BaniMaryada.budhaDal,
                      child: Text('Shiromani Panth Akali Budha Dal'),
                    ),
                    DropdownMenuItem(
                      value: BaniMaryada.medium,
                      child: Text('Medium / Standard'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      notifier.updateMaryada(val);
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Divider(),
            GurbaniSettingsControl(
              label: 'Gurmukhi',
              isVisible: true,
              size: currentSettings.fontSizeGurmukhi,
              isSizeOnly: true,
              onToggle: (_) {},
              onSizeChanged: (val) => notifier.updateFontSizeGurmukhi(val),
            ),
            const Divider(),

            // --- PUNJABI MEANING ---
            GurbaniSettingsControl(
              label: 'Punjabi Meaning',
              isVisible: currentSettings.showPunjabiMeaning,
              size: currentSettings.fontSizePunjabiMeaning,
              onToggle: (_) => notifier.togglePunjabiMeaning(),
              onSizeChanged: (val) => notifier.updateFontSizePunjabiMeaning(val),
            ),
            if (currentSettings.showPunjabiMeaning) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4.0, bottom: 8.0, top: 2.0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Theme.of(context).colorScheme.outline),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<PunjabiTeekaSource>(
                      value: currentSettings.punjabiTeekaSource,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(
                          value: PunjabiTeekaSource.ss,
                          child: Text('Prof. Sahib Singh Ji Teeka (Default)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                        ),
                        DropdownMenuItem(
                          value: PunjabiTeekaSource.ft,
                          child: Text('Fareedkot Steek', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                        ),
                        DropdownMenuItem(
                          value: PunjabiTeekaSource.ms,
                          child: Text('Giani Manmohan Singh Teeka', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          notifier.updatePunjabiTeekaSource(val);
                        }
                      },
                    ),
                  ),
                ),
              ),
            ],
            const Divider(),

            // --- ENGLISH MEANING ---
            GurbaniSettingsControl(
              label: 'English Meaning',
              isVisible: currentSettings.showEnglishMeaning,
              size: currentSettings.fontSizeMeaning,
              onToggle: (_) => notifier.toggleEnglishMeaning(),
              onSizeChanged: (val) => notifier.updateFontSizeMeaning(val),
            ),
            if (currentSettings.showEnglishMeaning) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4.0, bottom: 8.0, top: 2.0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Theme.of(context).colorScheme.outline),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<EnglishTranslationSource>(
                      value: currentSettings.englishTranslationSource,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(
                          value: EnglishTranslationSource.bdb,
                          child: Text('Standard Translation (BaniDB)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                        ),
                        DropdownMenuItem(
                          value: EnglishTranslationSource.ms,
                          child: Text('Sant Singh Khalsa / Manmohan Singh', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          notifier.updateEnglishTranslationSource(val);
                        }
                      },
                    ),
                  ),
                ),
              ),
            ],
            // =========================================================================
            // [OPTIONAL / FUTURE EXTENSION] Spanish Translation (Español)
            // To re-enable Spanish translation in the settings menu, uncomment below:
            // =========================================================================
            // GurbaniSettingsControl(
            //   label: 'Spanish Translation (Español)',
            //   isVisible: currentSettings.showSpanish,
            //   size: currentSettings.fontSizeMeaning,
            //   onToggle: (_) => notifier.toggleSpanish(),
            //   onSizeChanged: (val) => notifier.updateFontSizeMeaning(val),
            // ),
            const Divider(),

            // --- HINDI TRANSLITERATION ---
            GurbaniSettingsControl(
              label: 'Hindi Transliteration',
              isVisible: currentSettings.showHindi,
              size: currentSettings.fontSizeHindi,
              onToggle: (_) => notifier.toggleHindi(),
              onSizeChanged: (val) => notifier.updateFontSizeHindi(val),
            ),
            const Divider(),

            // --- HINDI MEANING ---
            GurbaniSettingsControl(
              label: 'Hindi Meaning',
              isVisible: currentSettings.showHindiMeaning,
              size: currentSettings.fontSizeHindiMeaning,
              onToggle: (_) => notifier.toggleHindiMeaning(),
              onSizeChanged: (val) => notifier.updateFontSizeHindiMeaning(val),
            ),
            // =========================================================================
            // [OPTIONAL / FUTURE EXTENSION] English Transliteration
            // To re-enable English transliteration in the settings menu, uncomment below:
            // =========================================================================
            // GurbaniSettingsControl(
            //   label: 'English Transliteration',
            //   isVisible: currentSettings.showTransliteration,
            //   size: currentSettings.fontSizeEnglish,
            //   onToggle: (_) => notifier.toggleTransliteration(),
            //   onSizeChanged: (val) => notifier.updateFontSizeEnglish(val),
            // ),
            // =========================================================================
            // [OPTIONAL / FUTURE EXTENSION] Urdu Transliteration (اردو)
            // To re-enable Urdu transliteration in the settings menu, uncomment below:
            // =========================================================================
            // GurbaniSettingsControl(
            //   label: 'Urdu Transliteration (اردو)',
            //   isVisible: currentSettings.showUrduTransliteration,
            //   size: currentSettings.fontSizeEnglish,
            //   onToggle: (_) => notifier.toggleUrduTransliteration(),
            //   onSizeChanged: (val) => notifier.updateFontSizeEnglish(val),
            // ),
            const Divider(),

            // --- RECITATION ---
            GurbaniSettingsControl(
              label: 'Pauses (Vishrams)',
              isVisible: currentSettings.showVishrams,
              size: 0,
              isVisibilityOnly: true,
              onToggle: (_) => notifier.toggleVishrams(),
              onSizeChanged: (_) {},
            ),
            GurbaniSettingsControl(
              label: 'Larivaar Continuous Script',
              isVisible: currentSettings.showLarivaar,
              size: 0,
              isVisibilityOnly: true,
              onToggle: (_) => notifier.toggleLarivaar(),
              onSizeChanged: (_) {},
            ),
            if (baniId == 4) ...[
              const Divider(),
              GurbaniSettingsControl(
                label: 'Jaap Sahib Paragraph View',
                isVisible: currentSettings.showJaapSahibParagraphView,
                size: 0,
                isVisibilityOnly: true,
                onToggle: (_) => notifier.toggleJaapSahibParagraphView(),
                onSizeChanged: (_) {},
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
}
