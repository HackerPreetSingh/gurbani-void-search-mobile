import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/gurbani_search_result.dart';
import '../../../../settings/domain/models/display_settings.dart';
import '../../../domain/providers/search_providers.dart';

import '../../../../settings/presentation/display_settings_notifier.dart';

class GurbaniVerseView extends ConsumerWidget {
  final GurbaniSearchResult verse;
  final DisplaySettings settings;
  final bool isHighlighted;
  final Color? gurmukhiColor;

  const GurbaniVerseView({
    super.key,
    required this.verse,
    required this.settings,
    this.isHighlighted = false,
    this.gurmukhiColor,
  });

  bool _isValidText(String? str) {
    if (str == null) return false;
    final trimmed = str.trim();
    return trimmed.isNotEmpty && !trimmed.toLowerCase().contains('null');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBold = ref.watch(boldTextSettingsProvider).value ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bool hasHindi = _isValidText(verse.transliterationHi);
    final bool hasTranslit = _isValidText(verse.transliteration);
    final bool hasUrdu = _isValidText(verse.transliterationUr);
    final bool hasSpanish = _isValidText(verse.translationEs);
    final bool hasHindiMeaning = _isValidText(verse.translationHi);

    final defaultHindiColor = gurmukhiColor ?? (isDark ? Colors.red.shade200 : Colors.red.shade900);
    final defaultTranslitColor = gurmukhiColor?.withAlpha(180) ?? (isDark ? Colors.blueGrey.shade200 : Colors.blueGrey);
    final defaultEnglishMeaningColor = isDark ? Colors.white70 : Colors.black87;
    final defaultPunjabiMeaningColor = gurmukhiColor ?? (isDark ? Colors.tealAccent.shade100 : Colors.teal.shade900);

    return Container(
      width: double.infinity,
      color: isHighlighted ? (isDark ? Colors.teal.withAlpha(50) : Colors.teal.withAlpha(25)) : null,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _buildGurmukhiText(context, ref, verse.gurmukhi, verse.visraams, settings, isBold),
          if (settings.showHindi && hasHindi) ...[
            const SizedBox(height: 4),
            Text(verse.transliterationHi!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: settings.fontSizeHindi,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                  color: defaultHindiColor,
                )),
          ],
          if (settings.showTransliteration && hasTranslit) ...[
            const SizedBox(height: 4),
            Text(verse.transliteration!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: settings.fontSizeEnglish,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                  color: defaultTranslitColor,
                )),
          ],
          if (settings.showUrduTransliteration && hasUrdu) ...[
            const SizedBox(height: 4),
            Text(verse.transliterationUr!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: settings.fontSizeEnglish,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                  color: Colors.amber.shade700,
                )),
          ],

          // --- PUNJABI MEANING ---
          if (settings.showPunjabiMeaning) ...[
            () {
              String? punjabiText;
              if (settings.punjabiTeekaSource == PunjabiTeekaSource.ft) {
                punjabiText = verse.translationPaFt ?? verse.translationPaSs ?? verse.translationPa;
              } else if (settings.punjabiTeekaSource == PunjabiTeekaSource.ms) {
                punjabiText = verse.translationPaMs ?? verse.translationPaSs ?? verse.translationPa;
              } else {
                punjabiText = verse.translationPaSs ?? verse.translationPa;
              }

              if (_isValidText(punjabiText)) {
                return Padding(
                  padding: const EdgeInsets.only(top: 6.0),
                  child: Text(
                    punjabiText!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: settings.fontSizePunjabiMeaning,
                      fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                      color: defaultPunjabiMeaningColor,
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            }(),
          ],

          // --- ENGLISH MEANING ---
          if (settings.showEnglishMeaning) ...[
            () {
              String? englishText;
              if (settings.englishTranslationSource == EnglishTranslationSource.ms) {
                englishText = verse.translationEnMs ?? verse.translationEnBdb ?? verse.translation;
              } else {
                englishText = verse.translationEnBdb ?? verse.translation;
              }

              if (_isValidText(englishText)) {
                return Padding(
                  padding: const EdgeInsets.only(top: 6.0),
                  child: Text(
                    englishText!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: settings.fontSizeMeaning,
                      fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                      fontStyle: FontStyle.italic,
                      color: defaultEnglishMeaningColor,
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            }(),
          ],

          // --- SPANISH & HINDI MEANINGS ---
          if (settings.showSpanish && hasSpanish) ...[
            const SizedBox(height: 6),
            Text(verse.translationEs!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: settings.fontSizeMeaning,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                  color: Colors.deepOrange,
                )),
          ],
          if (settings.showHindiMeaning && hasHindiMeaning) ...[
            const SizedBox(height: 6),
            Text(verse.translationHi!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: settings.fontSizeHindiMeaning,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                  color: Colors.brown.shade300,
                )),
          ],
        ],
      ),
    );
  }

  Widget _buildGurmukhiText(BuildContext context, WidgetRef ref, String gurmukhi, String? visraamsJson, DisplaySettings settings, bool isBold) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseStyle = TextStyle(
      fontSize: settings.fontSizeGurmukhi,
      fontWeight: isBold ? FontWeight.w900 : FontWeight.w500,
      height: 1.4,
      color: gurmukhiColor ?? (isDark ? Colors.white : Colors.black),
    );

    final vishramService = ref.read(vishramServiceProvider);
    final span = vishramService.buildGurmukhiText(
      gurmukhi, 
      visraamsJson, 
      baseStyle, 
      settings.showVishrams,
      settings.showLarivaar,
    );

    return Text.rich(
      span as TextSpan,
      textAlign: TextAlign.center,
    );
  }
}
