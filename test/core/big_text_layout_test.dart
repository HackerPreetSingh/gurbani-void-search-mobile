import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/core/widgets/big_text_layout.dart';

void main() {
  // Test font: every letter is a square (14 px wide at size 14), wider than real fonts.
  Future<void> pump(WidgetTester tester, double scale, {double width = 600}) => tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: AdaptiveActionRow(
                leading: const Icon(Icons.cloud_download_outlined, key: Key('icon'), size: 28),
                content: const Text('Gurbani Databases (offline), about 330 MB.', key: Key('text')),
                action: ElevatedButton(onPressed: () {}, child: const Text('Download again')),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('normal text: icon, text and button side by side (like a Row)', (tester) async {
    await pump(tester, 1.0);
    final icon = tester.getRect(find.byKey(const Key('icon')));
    final text = tester.getRect(find.byKey(const Key('text')));
    final button = tester.getRect(find.byType(ElevatedButton));
    expect(text.left, icon.right + 16);
    expect(button.left, greaterThanOrEqualTo(text.right));
    expect(button.right, 600);
    expect(button.center.dy, closeTo(text.center.dy, 1));
  });

  testWidgets('large text: icon on top, text full width, button below', (tester) async {
    await pump(tester, 2.0);
    final icon = tester.getRect(find.byKey(const Key('icon')));
    final text = tester.getRect(find.byKey(const Key('text')));
    final button = tester.getRect(find.byType(ElevatedButton));
    expect(text.top, greaterThan(icon.bottom));
    expect(text.left, 0);
    expect(text.width, 600);
    expect(button.top, greaterThan(text.bottom));
    expect(button.right, 600);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WrapRow: one line when it fits, wraps instead of overflowing', (tester) async {
    Future<void> pumpWrap(double scale) => tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(500, 800), textScaler: TextScaler.linear(scale)),
          child: const Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 500,
                child: WrapRow(
                  children: [Text('45.0% Complete', key: Key('a')), Text('120 / 1430 Angs', key: Key('b'))],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await pumpWrap(1.0);
    expect(tester.getRect(find.byKey(const Key('a'))).top, tester.getRect(find.byKey(const Key('b'))).top);
    expect(tester.getRect(find.byKey(const Key('b'))).right, 500);
    await pumpWrap(2.0);
    expect(tester.getRect(find.byKey(const Key('b'))).top, greaterThan(tester.getRect(find.byKey(const Key('a'))).top));
    expect(tester.takeException(), isNull);
  });
}
