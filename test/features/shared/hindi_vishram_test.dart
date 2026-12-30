import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/domain/services/vishram_service.dart';

void main() {
  final service = VishramService();
  const style = TextStyle(color: Colors.red);
  const gurmukhi = 'ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ ਜੇ ਸੋਚੀ ਲਖ ਵਾਰ ॥';
  const hindi = 'सोचै सोचि न होवई जे सोची लख वार ॥';
  const visraams = '[{"p":3,"t":"v"},{"p":0,"t":"y"}]';

  List<TextSpan> words(InlineSpan span) =>
      (span as TextSpan).children!.cast<TextSpan>().where((s) => s.text != ' ').toList();

  test('Hindi gets the Vishram colours at the same word positions', () {
    final w = words(service.buildTransliterationText(hindi, gurmukhi, visraams, style, true));
    expect(w.length, 9);
    expect(w[0].text, 'सोचै');
    expect(w[0].style!.color, Colors.green.shade800); // short pause
    expect(w[3].text, 'होवई');
    expect(w[3].style!.color, Colors.deepOrange.shade800); // long pause
    expect(w[1].style!.color, Colors.red);
  });

  test('plain when Vishrams are off or the word counts differ', () {
    final off = service.buildTransliterationText(hindi, gurmukhi, visraams, style, false) as TextSpan;
    expect(off.children, isNull);
    final mismatch =
        service.buildTransliterationText('सोचै सोचि', gurmukhi, visraams, style, true) as TextSpan;
    expect(mismatch.children, isNull);
    expect(mismatch.text, 'सोचै सोचि');
  });
}
