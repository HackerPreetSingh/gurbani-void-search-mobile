import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/models/bani.dart';
import '../../../domain/models/gurbani_search_result.dart';
import '../../../../settings/domain/models/display_settings.dart';
import '../../../domain/providers/search_providers.dart';
import '../../../shared/domain/verse_text.dart';
import '../../../shared/presentation/widgets/gurbani_verse_view.dart';

class BaniParagraphView extends ConsumerWidget {
  final List<BaniVerse> verses;
  final DisplaySettings settings;
  final String? highlightVerseId;
  final Map<String, GlobalKey> verseKeys;

  const BaniParagraphView({
    super.key,
    required this.verses,
    required this.settings,
    this.highlightVerseId,
    required this.verseKeys,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseStyle = TextStyle(
      fontSize: settings.fontSizeGurmukhi,
      fontWeight: settings.gurbaniWeight, // Gurbani Normal / Bold (display settings)
      height: 1.5,
      color: isDark ? Colors.white : Colors.black,
    );

    if (!settings.showGurmukhi) return _transliterationParagraphs(context, ref);

    final vishramService = ref.read(vishramServiceProvider);
    final List<InlineSpan> paragraphSpans = [];

    for (int i = 0; i < verses.length; i++) {
      final bv = verses[i];
      final verse = bv.verse;
      final bool isHighlighted = highlightVerseId != null && verse.stableId == highlightVerseId;

      final verseSpan = vishramService.buildGurmukhiText(
        verse.gurmukhi,
        verse.visraams,
        isHighlighted
            ? baseStyle.copyWith(backgroundColor: Theme.of(context).colorScheme.secondaryContainer)
            : baseStyle,
        settings.showVishrams,
        settings.showLarivaar,
      );

      paragraphSpans.add(verseSpan);

      // Add inter-verse spacing for continuous paragraph flow
      if (i < verses.length - 1) {
        paragraphSpans.add(TextSpan(
          text: '   ',
          style: baseStyle,
        ));
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0, left: 16.0, right: 16.0),
      // Long press: copy this paragraph's Gurmukhi lines.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPressStart: (d) => GurbaniVerseView.showCopyMenu(
          context,
          d.globalPosition,
          VerseText.gurmukhiOnly([for (final bv in verses) bv.verse]),
        ),
        child: Text.rich(
          TextSpan(children: paragraphSpans),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  /// Gurmukhi switched off: the paragraph in Hindi transliteration, then in English
  /// transliteration (whichever are on). A Tukk without them keeps its Gurmukhi.
  Widget _transliterationParagraphs(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final all = [for (final bv in verses) bv.verse];
    final highlight = Theme.of(context).colorScheme.secondaryContainer;
    final vishramService = ref.read(vishramServiceProvider);

    // [vishrams]: colour the words like the Gurmukhi Tukk's Vishrams (Hindi only).
    TextSpan paragraph(String? Function(GurbaniSearchResult v) pick, TextStyle base, {bool vishrams = false}) =>
        TextSpan(children: [
          for (final v in all)
            if (pick(v) case final t?) ...() {
              final style = highlightVerseId != null && v.stableId == highlightVerseId
                  ? base.copyWith(backgroundColor: highlight)
                  : base;
              return [
                vishrams
                    ? vishramService.buildTransliterationText(t, v.gurmukhi, v.visraams, style, settings.showVishrams)
                    : TextSpan(text: t, style: style),
                TextSpan(text: '   ', style: style),
              ];
            }(),
        ]);

    final hindiStyle = TextStyle(
      fontSize: settings.fontSizeHindi,
      fontWeight: settings.gurbaniWeight,
      height: 1.5,
      color: isDark ? Colors.red.shade200 : Colors.red.shade900,
    );
    final englishStyle = TextStyle(
      fontSize: settings.fontSizeEnglish,
      fontWeight: settings.gurbaniWeight,
      height: 1.5,
      color: isDark ? Colors.blueGrey.shade200 : Colors.blueGrey,
    );
    final gurmukhiStyle = hindiStyle.copyWith(
      fontSize: settings.fontSizeGurmukhi,
      color: isDark ? Colors.white : Colors.black,
    );

    final first = settings.showHindi
        ? paragraph(
            (v) => VerseText.showsGurmukhi(v, settings)
                ? null
                : VerseText.isValid(v.transliterationHi)
                    ? v.transliterationHi!.trim()
                    : null,
            hindiStyle,
            vishrams: true)
        : null;
    final second = settings.showTransliteration
        ? paragraph(
            (v) => !VerseText.showsGurmukhi(v, settings) && VerseText.isValid(v.transliteration)
                ? v.transliteration!.trim()
                : null,
            englishStyle)
        : null;
    final fallback = paragraph((v) => VerseText.showsGurmukhi(v, settings) ? v.gurmukhi.trim() : null, gurmukhiStyle);

    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0, left: 16.0, right: 16.0),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPressStart: (d) =>
            GurbaniVerseView.showCopyMenu(context, d.globalPosition, VerseText.copyTexts(all, settings)),
        child: Column(
          children: [
            for (final p in [fallback, first, second])
              if (p != null && p.children!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text.rich(p, textAlign: TextAlign.center),
                ),
          ],
        ),
      ),
    );
  }
}
