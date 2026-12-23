import '../../../core/constants/app_constants.dart';

/// Web build of [WhisperSpeechService]: Whisper needs native code (dart:ffi),
/// so on the web it is never available and voice search uses the browser's
/// recognizer. Mirrors the public API of `whisper_speech_service_io.dart`.
class WhisperSpeechService {
  static const modelFileName = AppConstants.voiceModelFile;

  static bool get isSupportedPlatform => false;

  Future<bool> isModelReady() async => false;
  Future<String> modelFilePath() => throw UnsupportedError('Whisper is not available on the web');
  Future<void> deleteModel() async {}
  Future<bool> hasPermission() async => false;
  Future<void> startRecording() => throw UnsupportedError('Whisper is not available on the web');
  Stream<double> levels(Duration interval) => const Stream.empty();
  Future<String?> stopRecording() async => null;
  Future<void> cancelRecording() async {}
  Future<String> transcribe(String wavPath, {bool trimSilence = true}) async => '';
  Future<void> primeMicrophone() async {}
  void abort() {}
  static Future<void> trimStart(String path, {Duration cut = Duration.zero}) async {}
  Future<void> warmUp() async {}
  Future<void> releaseModel() async {}
  Future<void> dispose() async {}
  static void deleteQuietly(String? path) {}
}
