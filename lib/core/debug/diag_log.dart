import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Test-only diagnostics written to files in `<app support>/diag/` (debug and profile
/// builds, or a release build made with `--dart-define=DIAG=true`). Release builds for
/// users write nothing.
///
/// * `voice_cases.tsv`: one line per Apple Punjabi voice search (romanized text,
///   Gurmukhi conversion, top results, recording) → failures to add to
///   `tool/apple_speech/live_cases.tsv` (checked by `bin/check_voice_index.dart --apple`).
/// * `voice_*.wav`: the exact audio Apple's recognizer got (last 20 kept).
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
}
