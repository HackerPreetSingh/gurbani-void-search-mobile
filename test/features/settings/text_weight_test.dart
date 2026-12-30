import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/settings/domain/models/display_settings.dart';
import 'package:gurbani_voice_search/features/settings/presentation/display_settings_notifier.dart';

void main() {
  test('Gurbani Normal / Bold is saved with the display settings', () {
    final bold = DisplaySettings.defaults().copyWith(gurbaniBold: true);
    final back = DisplaySettings.fromJson(bold.toJson());
    expect(back.gurbaniBold, isTrue);
    expect(back.gurbaniWeight, FontWeight.w900);
    expect(back.gurbaniStrongWeight, FontWeight.w900);
  });

  test('settings saved before the option existed are Normal (w700)', () {
    final old = DisplaySettings.defaults().toJson()..remove('gurbaniBold');
    final s = DisplaySettings.fromJson(old);
    expect(s.gurbaniBold, isFalse);
    expect(s.gurbaniWeight, FontWeight.w700);
    expect(s.gurbaniStrongWeight, FontWeight.w800);
  });

  test('app Text Weight: Normal w700 / w800, Bold w900', () {
    expect(TextBoldness.normal.weight, FontWeight.w700);
    expect(TextBoldness.normal.strongWeight, FontWeight.w800);
    expect(TextBoldness.bold.weight, FontWeight.w900);
    expect(TextBoldness.bold.strongWeight, FontWeight.w900);
  });
}
