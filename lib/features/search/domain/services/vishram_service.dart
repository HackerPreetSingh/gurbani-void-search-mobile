import 'dart:convert';
import 'package:material_ui/material_ui.dart';

class VishramService {
  /// Hindi transliteration with the Vishram colours of its Gurmukhi Tukk. The Vishram
  /// positions are word numbers in the Gurmukhi Tukk, so they are used only when both have
  /// the same number of words (true for every Tukk today, see `bin/check_hindi_vishram.dart`);
  /// otherwise the text stays plain.
  InlineSpan buildTransliterationText(
    String text,
    String gurmukhi,
    String? visraamsJson,
    TextStyle baseStyle,
    bool showVishrams,
  ) {
    final plain = TextSpan(text: text, style: baseStyle);
    if (!showVishrams || visraamsJson == null || visraamsJson.isEmpty || visraamsJson == '[]') return plain;
    if (_wordCount(text) != _wordCount(gurmukhi)) return plain;
    return buildGurmukhiText(text, visraamsJson, baseStyle, true, false);
  }

  static int _wordCount(String s) => s.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

  InlineSpan buildGurmukhiText(
    String gurmukhi, 
    String? visraamsJson, 
    TextStyle baseStyle,
    bool showVishrams,
    bool isLarivaar,
  ) {
    if ((!showVishrams || visraamsJson == null || visraamsJson.isEmpty || visraamsJson == '[]') && !isLarivaar) {
      return TextSpan(text: gurmukhi, style: baseStyle);
    }

    try {
      final List<dynamic> vList = visraamsJson != null && visraamsJson.isNotEmpty && visraamsJson != '[]' 
          ? jsonDecode(visraamsJson) 
          : [];
      
      final words = gurmukhi.trim().split(RegExp(r'\s+'));
      final List<InlineSpan> spans = [];

      for (int i = 0; i < words.length; i++) {
        String? type;
        if (showVishrams) {
          for (final v in vList) {
            final p = v['p'];
            final pIndex = p is int ? p : int.tryParse(p.toString());
            if (pIndex == i) {
              type = v['t'];
              break;
            }
          }
        }
        
        Color? textColor;
        if (type == 'v') {
          // Main / Long Pause -> Deep Orange
          textColor = Colors.deepOrange.shade800;
        } else if (type == 'y') {
          // Secondary / Short Pause -> Green
          textColor = Colors.green.shade800;
        }

        spans.add(TextSpan(
          text: words[i],
          style: TextStyle(
            color: textColor ?? baseStyle.color,
            fontWeight: baseStyle.fontWeight,
          ),
        ));

        // In Larivaar mode, we skip adding spaces between words.
        if (!isLarivaar && i < words.length - 1) {
          spans.add(TextSpan(text: ' ', style: TextStyle(color: baseStyle.color)));
        }
      }

      // Add double danda if it was lost during splitting
      if (gurmukhi.endsWith('॥') && !words.last.contains('॥')) {
        if (!isLarivaar) {
          spans.add(TextSpan(text: ' ॥', style: TextStyle(color: baseStyle.color)));
        } else {
          spans.add(TextSpan(text: '॥', style: TextStyle(color: baseStyle.color)));
        }
      }

      return TextSpan(style: baseStyle, children: spans);
    } catch (e) {
      String text = isLarivaar ? gurmukhi.replaceAll(' ', '') : gurmukhi;
      return TextSpan(text: text, style: baseStyle);
    }
  }
}
