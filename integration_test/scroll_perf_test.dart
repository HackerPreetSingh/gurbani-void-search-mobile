// Scroll performance of the Bani screen and long Shabads, on a real device:
//   flutter drive --profile --keep-app-running -d <device> \
//     --driver=test_driver/perf_driver.dart --target=integration_test/scroll_perf_test.dart
// WARNING: without --keep-app-running, `flutter drive` UNINSTALLS the app when it ends,
// deleting its downloaded databases, voice model and user data (trackers, Prakarans).
// Needs the app's databases already downloaded on the device (a fresh install must
// download them in the app first).
// AFTERWARDS the phone holds the test build (opening it only shows the test result).
// Put the normal app back, keeping its data:
//   flutter build apk --profile -t lib/main.dart && adb install -r build/app/outputs/flutter-apk/app-profile.apk Results (frame build /
// raster times, missed frames per screen, Vishrams on and off) are written to
// build/integration_response_data.json. The user's display settings and saved Sukhmani
// Ashtapadi are restored at the end.
import 'dart:ui' show FrameTiming;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gurbani_voice_search/app/shell/app_shell.dart';
import 'package:gurbani_voice_search/features/search/bani/presentation/bani_screen.dart';
import 'package:gurbani_voice_search/features/search/presentation/nitnem_screen.dart';
import 'package:gurbani_voice_search/features/search/shabad/presentation/shabad_screen.dart';
import 'package:gurbani_voice_search/features/settings/data/sources/settings_data_source.dart';
import 'package:gurbani_voice_search/features/settings/presentation/display_settings_notifier.dart';
import 'package:gurbani_voice_search/main.dart' as app;
import 'package:integration_test/integration_test.dart';

Future<void> _wait(WidgetTester tester, int ms) async {
  await tester.pump();
  await Future<void>.delayed(Duration(milliseconds: ms));
}

/// Waits (up to 30 s) until [finder] finds something.
Future<void> _waitFor(WidgetTester tester, Finder finder, String what) async {
  for (var i = 0; i < 150; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await _wait(tester, 200);
  }
  throw StateError('$what did not appear');
}

/// Flings down 6 times and up twice, letting each fling run out.
Future<void> _scroll(WidgetTester tester, Finder scrollable) async {
  for (var i = 0; i < 6; i++) {
    await tester.fling(scrollable, const Offset(0, -500), 3000);
    await _wait(tester, 1300);
  }
  for (var i = 0; i < 2; i++) {
    await tester.fling(scrollable, const Offset(0, 500), 3000);
    await _wait(tester, 1300);
  }
}

/// Frame build/raster times (ms) of every frame drawn while [action] runs: average,
/// 90th/99th percentile, worst, and how many frames took longer than 8.3 ms (120 Hz)
/// and 16.7 ms (60 Hz).
Future<Map<String, Object>> _measure(Future<void> Function() action) async {
  final timings = <FrameTiming>[];
  void collect(List<FrameTiming> t) => timings.addAll(t);
  SchedulerBinding.instance.addTimingsCallback(collect);
  await action();
  await Future<void>.delayed(const Duration(milliseconds: 500));
  SchedulerBinding.instance.removeTimingsCallback(collect);
  Map<String, Object> stats(List<double> ms) {
    ms.sort();
    double pct(double p) => ms.isEmpty ? 0 : ms[((ms.length - 1) * p).round()];
    double r(double v) => (v * 100).round() / 100;
    return {
      'avg': r(ms.isEmpty ? 0 : ms.reduce((a, b) => a + b) / ms.length),
      'p90': r(pct(0.9)),
      'p99': r(pct(0.99)),
      'worst': r(ms.isEmpty ? 0 : ms.last),
      'over_8ms': ms.where((v) => v > 8.33).length,
      'over_16ms': ms.where((v) => v > 16.67).length,
    };
  }

  return {
    'frames': timings.length,
    'build_ms': stats([for (final t in timings) t.buildDuration.inMicroseconds / 1000]),
    'raster_ms': stats([for (final t in timings) t.rasterDuration.inMicroseconds / 1000]),
  };
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Bani and long Shabad scrolling', (tester) async {
    app.main();
    await _waitFor(tester, find.byType(AppShell), 'App shell');
    await _wait(tester, 6000); // welcome screen + databases
    final ctx = tester.element(find.byType(AppShell));
    final router = GoRouter.of(ctx);
    final container = ProviderScope.containerOf(ctx);
    final settingsSource = container.read(settingsDataSourceProvider);
    final baniOriginal = await container.read(baniSettingsProvider.future);
    final shabadOriginal = await container.read(shabadSettingsProvider.future);
    final sukhmaniSaved = await settingsSource.getSukhmaniAshtapadiIndex();

    final screens = [
      ('nitnem_home', '/nitnem', NitnemScreen),
      ('sukhmani', '/nitnem/31', BaniScreen),
      ('jaap', '/nitnem/4', BaniScreen),
      ('asa_di_vaar', '/nitnem/90', BaniScreen),
      ('shabad_3406_oankar', '/shabad/3406', ShabadScreen),
      ('shabad_9489_dasam', '/shabad/9489', ShabadScreen),
    ];
    final report = <String, Object>{};
    try {
      for (final vishrams in [true, false]) {
        await container.read(baniSettingsProvider.notifier).updateSettings(baniOriginal.copyWith(showVishrams: vishrams));
        await container
            .read(shabadSettingsProvider.notifier)
            .updateSettings(shabadOriginal.copyWith(showVishrams: vishrams));
        for (final (name, path, screen) in screens) {
          router.go(path);
          final scrollables = find.descendant(of: find.byType(screen), matching: find.byType(Scrollable));
          await _waitFor(tester, scrollables, path);
          final scrollable = scrollables.first;
          await _wait(tester, 1500); // let the first jump / highlight settle
          report['${name}_vishrams_${vishrams ? 'on' : 'off'}'] = await _measure(() => _scroll(tester, scrollable));
          router.go('/');
          await _wait(tester, 800);
        }
      }
    } finally {
      await container.read(baniSettingsProvider.notifier).updateSettings(baniOriginal);
      await container.read(shabadSettingsProvider.notifier).updateSettings(shabadOriginal);
      await _wait(tester, 500);
      await settingsSource.saveSukhmaniAshtapadiIndex(sukhmaniSaved);
      binding.reportData = report;
    }
  });
}
