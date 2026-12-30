import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/reminders/presentation/reminders_prompt_dialog.dart';

/// First-start reminders question: Yes / No answers, and no closing by tapping outside.
void main() {
  /// Opens the dialog; the answer lands in the returned list.
  Future<List<bool?>> open(WidgetTester tester) async {
    final answers = <bool?>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => answers.add(await showRemindersPromptDialog(context)),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Daily Path Reminders?'), findsOneWidget);
    expect(find.textContaining('Japji Sahib'), findsOneWidget);
    expect(find.textContaining('About → Settings → Daily Path Reminders'), findsOneWidget);
    return answers;
  }

  for (final (button, expected) in [('Yes, remind me', true), ('No, thanks', false)]) {
    testWidgets('$button → $expected', (tester) async {
      final answers = await open(tester);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(find.text('Daily Path Reminders?'), findsNothing);
      expect(answers, [expected]);
    });
  }

  testWidgets('tapping outside does not close it', (tester) async {
    final answers = await open(tester);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Daily Path Reminders?'), findsOneWidget);
    expect(answers, isEmpty);
  });
}
