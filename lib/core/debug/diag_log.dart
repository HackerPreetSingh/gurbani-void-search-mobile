import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:path_provider/path_provider.dart';

/// Test-only diagnostics written to files in `<app support>/diag/` (debug and profile
/// builds, or a release build made with `--dart-define=DIAG=true`). Release builds for
/// users write nothing.
///
/// * `voice_cases.tsv`: one line per Apple Punjabi voice search (romanized text,
///   Gurmukhi conversion, top results, recording) → failures to add to
///   `bin/check_voice_index.dart --apple`.
/// * `voice_*.wav`: the exact audio Apple's recognizer got (last 20 kept).
/// * `frames.log`: frame-time summary every 5 s while something moves (scroll jank).
abstract final class DiagLog {
  static const bool enabled = !kReleaseMode || bool.fromEnvironment('DIAG');

  static Future<Directory>? _dir;

  /// `<app support>/diag`, created on first use.
  static Future<Directory> dir() => _dir ??= () async {
        final base = await getApplicationSupportDirectory();
        return Directory('${base.path}/diag').create(recursive: true);
      }();

  /// Appends [text] as one line to [file] (fire and forget).
  static void append(String file, String text) {
    if (!enabled) return;
    () async {
      try {
        final d = await dir();
        await File('${d.path}/$file').writeAsString('$text\n', mode: FileMode.append);
      } catch (_) {}
    }();
  }

  static String now() => DateTime.now().toIso8601String().substring(0, 19);

  /// A new path for a voice recording; keeps only the newest 20.
  static Future<String?> newVoiceRecordingPath() async {
    if (!enabled) return null;
    try {
      final d = await dir();
      final old = d.listSync().whereType<File>().where((f) => f.path.endsWith('.wav')).toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      for (final f in old.take((old.length - 19).clamp(0, old.length))) {
        f.deleteSync();
      }
      final stamp = DateTime.now().toIso8601String().replaceAll(RegExp(r'[^0-9T]'), '').substring(0, 15);
      return '${d.path}/voice_$stamp.wav';
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------- frame timings

  static final _build = <int>[];
  static final _raster = <int>[];
  static DateTime? _windowStart;

  /// Logs frame build/raster times (µs → ms) in 5-s windows to `frames.log`.
  static void startFrameStats() {
    if (!enabled) return;
    append('frames.log', '--- ${now()} app start (${defaultTargetPlatform.name}, '
        '${kProfileMode ? 'profile' : kDebugMode ? 'debug' : 'release'})');
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  static void _onTimings(List<FrameTiming> timings) {
    final start = _windowStart ??= DateTime.now();
    for (final t in timings) {
      _build.add(t.buildDuration.inMicroseconds);
      _raster.add(t.rasterDuration.inMicroseconds);
    }
    if (DateTime.now().difference(start) < const Duration(seconds: 5)) return;
    _windowStart = null;
    if (_build.length >= 10) {
      // Budget for a 60 Hz screen; a frame over it is a visible stutter.
      final slow = [for (var i = 0; i < _build.length; i++) if (_build[i] > 16667 || _raster[i] > 16667) i].length;
      String stats(List<int> v) {
        v.sort();
        final p90 = v[(v.length * 0.9).floor().clamp(0, v.length - 1)];
        return 'avg ${(v.reduce((a, b) => a + b) / v.length / 1000).toStringAsFixed(1)} '
            'p90 ${(p90 / 1000).toStringAsFixed(1)} max ${(v.last / 1000).toStringAsFixed(1)}';
      }

      append('frames.log', '${now()} frames ${_build.length}, slow(>16.7ms) $slow | '
          'build ms ${stats(_build)} | raster ms ${stats(_raster)}');
    }
    _build.clear();
    _raster.clear();
  }
}
