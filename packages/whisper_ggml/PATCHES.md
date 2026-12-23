# Local patches to whisper_ggml 2.14.1

This is a vendored copy of [whisper_ggml](https://pub.dev/packages/whisper_ggml)
2.14.1 (MIT), used by the app through a `path:` dependency. Changes, all marked
`gurbani_voice_search` in the code:

1. **FFmpeg removed** (`ffmpeg_kit_flutter_new_min`, about 45 MB of native
   libraries across ABIs). `Whisper.transcribe` now requires a 16 kHz 16-bit PCM
   WAV (the app records exactly that) and throws otherwise.
   Files: `pubspec.yaml`, `lib/src/whisper.dart`, `lib/whisper_ggml.dart`,
   `android/consumer-rules.pro`; `lib/src/whisper_audio_convert.dart` deleted.

2. **Faster Android engine builds.** `android/src/whisper/CMakeLists.txt` builds
   `libwhisper.so` (baseline armv8-a, as upstream) and on arm64 also
   `libwhisper_dp.so` (armv8.2-a + dotprod + fp16) and `libwhisper_i8mm.so`
   (armv8.6-a + i8mm). `lib/src/native_library.dart` loads the fastest one the
   CPU supports (from /proc/cpuinfo), so older phones keep the baseline build
   (upstream dropped -march flags because they crashed armv8.0 phones, #15).

3. **Cancel + encoder window** (all three native copies: android `main.cpp`,
   macos `whisper_ggml.cpp`, ios `whisper_flutter_plus.cpp`):
   `whisper_ggml_abort()` stops the running transcription via whisper.cpp's
   `abort_callback`; `whisper_ggml_set_audio_ctx(n)` sets `audio_ctx`.
   Dart: `WhisperNativeControls.abort()` / `.setAudioContext(n)`.
   The app uses `abort()` (the ✕ next to the mic). It does **not** use
   `setAudioContext`: with the surt-small-v3 Gurbani model a shorter window gave
   garbage text on a Galaxy A37 (and repeated phrases on the Mac).

Measured on a Galaxy A37 (Exynos 1580, uses `libwhisper_dp.so`): about 8 s per
search before, 6-8 s after (fast build). Android APK 93.5 MB -> 37 MB.

Updating to a newer whisper_ggml: copy the new release here and re-apply the
three changes above.
