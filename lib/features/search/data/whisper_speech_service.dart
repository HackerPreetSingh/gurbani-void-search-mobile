// Offline Whisper speech recognition. Native builds (Android, iOS, macOS) get the
// real implementation; web builds, where dart:ffi doesn't exist, get a stub that
// reports Whisper as unavailable.
export 'whisper_speech_service_stub.dart' if (dart.library.ffi) 'whisper_speech_service_io.dart';
