import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/gurbani_search_result.dart';
import '../../domain/verse_text.dart';
import '../../../../settings/domain/models/display_settings.dart';
import '../../../domain/providers/search_providers.dart';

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

  /// Long press on the Tukk: a small "Copy Tukk" menu at the finger.
  /// Copies [text]: the Gurmukhi (or, with Gurmukhi off, the transliterations shown), no meanings.
  static Future<void> showCopyMenu(BuildContext context, Offset at, String text) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(at & const Size(1, 1), Offset.zero & overlay.size),
      items: const [
        PopupMenuItem(value: 'copy', child: ListTile(leading: Icon(Icons.copy), title: Text('Copy Tukk'))),
      ],
    );
    if (choice != 'copy' || !context.mounted) return;
    await Clipboard.setData(ClipboardData(text: text.trim()));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tukk copied'), duration: Duration(seconds: 2)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Gurbani Normal / Bold from this screen's display settings (not the app's Text Weight).
    final weight = settings.gurbaniWeight;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bool hasHindi = _isValidText(verse.transliterationHi);
    final bool hasTranslit = _isValidText(verse.transliteration);
    // Gurmukhi switched off: the transliterations are the Tukk (long press copies them).
    final bool showGurmukhi = VerseText.showsGurmukhi(verse, settings);
    void copyMenu(LongPressStartDetails d) =>
        showCopyMenu(context, d.globalPosition, VerseText.copyText(verse, settings));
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
          if (showGurmukhi)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPressStart: copyMenu,
              child: _buildGurmukhiText(context, ref, verse.gurmukhi, verse.visraams, settings),
            ),
          if (!showGurmukhi)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPressStart: copyMenu,
              child: Column(children: [
                if (settings.showHindi && hasHindi) _hindiText(ref, weight, defaultHindiColor),
                if (settings.showTransliteration && hasTranslit) ...[
                  if (settings.showHindi && hasHindi) const SizedBox(height: 4),
                  _translitText(verse.transliteration!, weight, defaultTranslitColor),
                ],
              ]),
            )
          else ...[
            if (settings.showHindi && hasHindi) ...[
              const SizedBox(height: 4),
              _hindiText(ref, weight, defaultHindiColor),
            ],
            if (settings.showTransliteration && hasTranslit) ...[
              const SizedBox(height: 4),
              _translitText(verse.transliteration!, weight, defaultTranslitColor),
            ],
          ],
          if (settings.showUrduTransliteration && hasUrdu) ...[
            const SizedBox(height: 4),
            Text(verse.transliterationUr!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: settings.fontSizeEnglish,
                  fontWeight: weight,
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
                      fontWeight: weight,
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
                      fontWeight: weight,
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
                  fontWeight: weight,
                  color: Colors.deepOrange,
                )),
          ],
          if (settings.showHindiMeaning && hasHindiMeaning) ...[
            const SizedBox(height: 6),
            Text(verse.translationHi!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: settings.fontSizeHindiMeaning,
                  fontWeight: weight,
                  color: Colors.brown.shade300,
                )),
          ],
        ],
      ),
    );
  }

  /// Hindi transliteration, with the same Vishram colours as the Gurmukhi Tukk.
  Widget _hindiText(WidgetRef ref, FontWeight weight, Color color) => Text.rich(
        ref.read(vishramServiceProvider).buildTransliterationText(
              verse.transliterationHi!,
              verse.gurmukhi,
              verse.visraams,
              TextStyle(fontSize: settings.fontSizeHindi, fontWeight: weight, color: color),
              settings.showVishrams,
            ),
        textAlign: TextAlign.center,
      );

  Widget _translitText(String text, FontWeight weight, Color color) => Text(text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: settings.fontSizeEnglish, fontWeight: weight, color: color));

  Widget _buildGurmukhiText(BuildContext context, WidgetRef ref, String gurmukhi, String? visraamsJson, DisplaySettings settings) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseStyle = TextStyle(
      fontSize: settings.fontSizeGurmukhi,
      fontWeight: settings.gurbaniWeight, // Normal w700, Bold w900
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
