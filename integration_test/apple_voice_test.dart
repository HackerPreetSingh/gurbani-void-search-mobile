// Apple Punjabi voice search on the Mac (macOS 26+), real microphone:
//   flutter test integration_test/apple_voice_test.dart -d macos
// The test taps the mic N times (N = --dart-define=CLIPS=5) and prints "SPEAK <n>" each
// time; a helper plays clip n aloud (afplay) so the Mac's microphone hears it. After
// each search it prints what Apple heard, the Gurmukhi and the top 3 Tukks
// ("VOICE_RESULT ..."). Uses the Mac app's own databases and settings (nothing changed).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/app/shell/app_shell.dart';
import 'package:gurbani_voice_search/features/search/presentation/providers/voice_search_provider.dart';
import 'package:gurbani_voice_search/features/search/presentation/search_view_model.dart';
import 'package:gurbani_voice_search/main.dart' as app;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _wait(WidgetTester tester, int ms) async {
  await tester.pump();
  await Future<void>.delayed(Duration(milliseconds: ms));
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  const clips = int.fromEnvironment('CLIPS', defaultValue: 5);

  testWidgets('Apple Punjabi voice search', (tester) async {
    app.main();
    for (var i = 0; i < 150 && find.byType(AppShell).evaluate().isEmpty; i++) {
      await _wait(tester, 200);
    }
    await _wait(tester, 5000);
    // First start (fresh simulator): welcome screen, then the reminders question.
    final mic = find.byIcon(Icons.mic_none).hitTestable();
    for (var i = 0; i < 100 && mic.evaluate().isEmpty; i++) {
      final noThanks = find.text('No, thanks').hitTestable();
      if (noThanks.evaluate().isNotEmpty) await tester.tap(noThanks.first);
      await _wait(tester, 300);
    }
    final container = ProviderScope.containerOf(tester.element(find.byType(AppShell)));

    for (var n = 1; n <= clips; n++) {
      await tester.tap(mic.first);
      // Wait until listening (the model may be installed first).
      for (var i = 0; i < 300 && !container.read(voiceSearchProvider).isListening; i++) {
        if (!container.read(voiceSearchProvider).isActive) break;
        await _wait(tester, 100);
      }
      // ignore: avoid_print
      print('SPEAK $n');
      // Wait until voice search is done (pause after speaking, or 20 s at most).
      for (var i = 0; i < 300 && container.read(voiceSearchProvider).isActive; i++) {
        await _wait(tester, 100);
      }
      await _wait(tester, 1500); // search
      final v = container.read(voiceSearchProvider);
      final top = container.read(searchViewModelProvider).value?.results.take(3).map((r) => r.gurmukhi).join(' | ');
      // ignore: avoid_print
      print('VOICE_RESULT $n heard="${v.transcript}" msg="${v.message ?? ''}" top=[$top]');
      await _wait(tester, 1500);
    }
  });
}
