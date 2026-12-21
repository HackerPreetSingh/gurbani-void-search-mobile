import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/gurbani_search_result.dart';
import '../../domain/verse_text.dart';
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

  bool _isValidText(String? str) => VerseText.isValid(str);

  /// Long press on the Gurmukhi Tukk: a small "Copy Tukk" menu at the finger.
  /// Copies the Gurmukhi only (no meanings or transliteration).
  static Future<void> showCopyMenu(BuildContext context, Offset at, String gurmukhi) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(at & const Size(1, 1), Offset.zero & overlay.size),
      items: const [
        PopupMenuItem(value: 'copy', child: ListTile(leading: Icon(Icons.copy), title: Text('Copy Tukk'))),
      ],
    );
    if (choice != 'copy' || !context.mounted) return;
    await Clipboard.setData(ClipboardData(text: gurmukhi.trim()));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tukk copied'), duration: Duration(seconds: 2)));
    }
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
    final defaultPunjabiMeaningColor = gurmukhiColor ?? Theme.of(context).colorScheme.primary;

    return Container(
      width: double.infinity,
      color: isHighlighted ? Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: isDark ? 0.6 : 0.8) : null,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPressStart: (d) => showCopyMenu(context, d.globalPosition, verse.gurmukhi),
            child: _buildGurmukhiText(context, ref, verse.gurmukhi, verse.visraams, settings, isBold),
          ),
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
              final punjabiText = VerseText.punjabiMeaning(verse, settings);
              if (punjabiText != null) {
                return Padding(
                  padding: const EdgeInsets.only(top: 6.0),
                  child: Text(
                    punjabiText,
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
              final englishText = VerseText.englishMeaning(verse, settings);
              if (englishText != null) {
                return Padding(
                  padding: const EdgeInsets.only(top: 6.0),
                  child: Text(
                    englishText,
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
