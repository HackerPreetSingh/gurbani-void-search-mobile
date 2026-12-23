import 'dart:ffi';

import 'package:universal_io/io.dart';

/// gurbani_voice_search: opens the whisper.cpp engine library.
///
/// Android ships up to three builds of the engine (see android CMakeLists and
/// PATCHES.md); this picks the fastest one the phone's CPU supports, read from
/// /proc/cpuinfo. Elsewhere the engine is linked into the app process.
DynamicLibrary openWhisperLibrary() {
  if (Platform.isAndroid) {
    for (final String name in androidLibraryCandidates()) {
      try {
        final DynamicLibrary lib = DynamicLibrary.open(name);
        loadedEngine = name;
        return lib;
      } on ArgumentError {
        // This variant isn't in the APK (other ABI): try the next one.
      }
    }
    return DynamicLibrary.open('libwhisper.so');
  } else if (Platform.isWindows) {
    return DynamicLibrary.open('whisper_ggml.dll');
  } else if (Platform.isLinux) {
    return DynamicLibrary.open('libwhisper_ggml.so');
  } else {
    return DynamicLibrary.process();
  }
}

List<String>? _candidates;

/// Name of the engine library opened in this isolate (Android), for logs.
String? loadedEngine;

/// Engine libraries to try, fastest first, for this phone's CPU features.
List<String> androidLibraryCandidates() {
  return _candidates ??= () {
    String features = '';
    try {
      features = File('/proc/cpuinfo')
          .readAsLinesSync()
          .firstWhere((String l) => l.startsWith('Features'), orElse: () => '');
    } catch (_) {
      // Unreadable: fall back to the baseline build.
    }
    final Set<String> f = features.split(RegExp(r'[\s:]+')).toSet();
    return <String>[
      if (f.contains('asimddp') && f.contains('i8mm') && f.contains('asimdhp')) 'libwhisper_i8mm.so',
      if (f.contains('asimddp') && f.contains('asimdhp')) 'libwhisper_dp.so',
      'libwhisper.so',
    ];
  }();
}

typedef _VoidNative = Void Function();
typedef _VoidDart = void Function();
typedef _SetIntNative = Void Function(Int32);
typedef _SetIntDart = void Function(int);

/// gurbani_voice_search: native controls added to the engine (PATCHES.md).
class WhisperNativeControls {
  WhisperNativeControls._();

  static DynamicLibrary? _lib;
  static DynamicLibrary get _library => _lib ??= openWhisperLibrary();

  /// Which engine build this device uses (Android: e.g. libwhisper_dp.so).
  static String get engine {
    _library;
    return loadedEngine ?? 'built-in';
  }

  /// Stops the transcription that is running now; its `transcribe` call then
  /// fails. Safe to call when nothing runs.
  static void abort() {
    _library.lookupFunction<_VoidNative, _VoidDart>('whisper_ggml_abort')();
  }

  /// Encoder window for the next transcriptions, in 20 ms frames
  /// (1500 = 30 s = whisper.cpp default; 0 = default).
  static void setAudioContext(int frames) {
    _library.lookupFunction<_SetIntNative, _SetIntDart>('whisper_ggml_set_audio_ctx')(frames);
  }
}
