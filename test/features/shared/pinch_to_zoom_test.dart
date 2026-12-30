import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/shared/presentation/widgets/pinch_to_zoom_wrapper.dart';
import 'package:gurbani_voice_search/features/settings/domain/models/display_settings.dart';

void main() {
  testWidgets('two-finger pinch out makes every visible text bigger', (tester) async {
    var settings = DisplaySettings.defaults().copyWith(showHindi: true, showPunjabiMeaning: true);
    final start = settings;
    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(
        builder: (context, setState) => PinchToZoomWrapper(
          settings: settings,
          onChanged: (s) => setState(() => settings = s),
          child: const ColoredBox(color: Colors.white, child: SizedBox.expand()),
        ),
      ),
    ));

    final center = tester.getCenter(find.byType(PinchToZoomWrapper));
    final a = await tester.startGesture(center - const Offset(50, 0), pointer: 1);
    final b = await tester.startGesture(center + const Offset(50, 0), pointer: 2);
    await tester.pump();
    for (var i = 1; i <= 5; i++) {
      await a.moveTo(center - Offset(50.0 + 10 * i, 0));
      await b.moveTo(center + Offset(50.0 + 10 * i, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pump();

    expect(settings.fontSizeGurmukhi, greaterThan(start.fontSizeGurmukhi));
    expect(settings.fontSizeHindi, greaterThan(start.fontSizeHindi));
    expect(settings.fontSizePunjabiMeaning, greaterThan(start.fontSizePunjabiMeaning));
    // Same factor for all visible texts.
    expect(settings.fontSizeHindi / start.fontSizeHindi,
        closeTo(settings.fontSizeGurmukhi / start.fontSizeGurmukhi, 0.001));
    // Hidden English meaning keeps its size.
    expect(settings.fontSizeMeaning, start.fontSizeMeaning);
  });
}
