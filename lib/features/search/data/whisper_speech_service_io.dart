import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../../../core/constants/app_constants.dart';

/// On-device (offline) speech recognition with Whisper (whisper.cpp via
/// `whisper_ggml`) on Android, iOS and macOS. Native builds only; web gets the
/// stub in `whisper_speech_service_stub.dart` (see `whisper_speech_service.dart`).
///
/// Flow: [startRecording] writes a 16 kHz mono WAV, [stopRecording] finishes it,
/// [transcribe] turns it into Gurmukhi text. The model is surt-small-v3, a
/// Whisper small fine-tuned on Gurbani (Apache-2.0), converted to ggml q8_0;
/// see docs/flows/shabad/voice_search_whisper.md.
///
/// The model file lives in `<app documents>/voice_models/` (downloaded once, in a
/// later milestone). A small Silero VAD model is bundled as an asset and trims
/// silence before decoding, which stops Whisper inventing words in quiet parts.
class WhisperSpeechService {
  static const modelFileName = AppConstants.voiceModelFile;
  static const _vadAsset = 'assets/models/ggml-silero-v5.1.2.bin';
  static const _vadFileName = 'ggml-silero-v5.1.2.bin';
  static const _modelsDirName = 'voice_models';
  static const _prompt = 'ਵਾਹਿਗੁਰੂ';

  /// A real model is ~264 MB; anything much smaller is a partial/corrupt file.
  static const _minModelBytes = 100 * 1000 * 1000;

  // The enum is required by the API but unused: [modelPath] is always passed.
  final Whisper _whisper = const Whisper(model: WhisperModel.small);
  AudioRecorder? _recorder;
  String? _recordingPath;
  String? _vadPath;
  bool _warm = false;
  Future<void>? _warming;

  static bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  AudioRecorder get _rec => _recorder ??= AudioRecorder();

  Future<Directory> modelsDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, _modelsDirName)).create(recursive: true);
  }

  Future<File> modelFile() async => File(p.join((await modelsDirectory()).path, modelFileName));

  /// Folder for recordings. On macOS the sandbox's temp (Caches) folder may not
  /// exist yet, so it is created here before anything is written to it.
  Future<Directory> _tempDirectory() async =>
      Directory(p.join((await getTemporaryDirectory()).path, 'voice')).create(recursive: true);

  Future<bool> isModelReady() async {
    if (!isSupportedPlatform) return false;
    final f = await modelFile();
    return f.existsSync() && f.lengthSync() > _minModelBytes;
  }

  /// Where the downloader saves the model.
  Future<String> modelFilePath() async => (await modelFile()).path;

  /// Frees the space: unloads the model and deletes it (and any partial download).
  Future<void> deleteModel() async {
    await releaseModel();
    final f = await modelFile();
    for (final path in [f.path, '${f.path}.part']) {
      deleteQuietly(path);
    }
  }

  // ------------------------------------------------------------------ recording

  /// Asks for the microphone permission if it hasn't been decided yet.
  Future<bool> hasPermission() => _rec.hasPermission();

  Future<void> startRecording() async {
    final dir = await _tempDirectory();
    final path = p.join(dir.path, 'voice_${DateTime.now().millisecondsSinceEpoch}.wav');
    // 16 kHz mono 16-bit WAV is exactly what whisper.cpp reads, so no conversion.
    await _rec.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
        // Both off: auto-gain lifts room noise in pauses (Whisper then invents
        // words there) and noise suppression smears soft consonants.
        autoGain: false,
        noiseSuppress: false,
      ),
      path: path,
    );
    _recordingPath = path;
  }

  /// Loudness of the microphone in dBFS (about -60 quiet room … 0 very loud).
  Stream<double> levels(Duration interval) => _rec.onAmplitudeChanged(interval).map((a) => a.current);

  /// Finishes the WAV file and returns its path.
  Future<String?> stopRecording() async {
    final path = await _rec.stop();
    return path ?? _recordingPath;
  }

  Future<void> cancelRecording() async {
    try {
      await _rec.cancel();
    } catch (_) {}
    deleteQuietly(_recordingPath);
    _recordingPath = null;
  }

  // -------------------------------------------------------------- transcription

  /// Raw Whisper text (Gurmukhi). Empty when no speech was detected.
  Future<String> transcribe(String wavPath) async {
    // A search right after opening the screen waits for the warm-up instead of
    // loading a second copy of the model next to it.
    final warming = _warming;
    if (warming != null) await warming;
    return _transcribe(wavPath);
  }

  Future<String> _transcribe(String wavPath) async {
    final model = await modelFile();
    final sw = Stopwatch()..start();
    final res = await _whisper.transcribe(
      transcribeRequest: TranscribeRequest(
        audio: wavPath,
        language: 'pa',
        isNoTimestamps: true,
        threads: _threads,
        // Keep the model in memory between searches (skips a multi-second load).
        keepModelLoaded: true,
        // Temperature fallback re-decodes unclear audio (slower; without it Whisper
        // invented phrases on the emulator). Build-time switch for measuring:
        // --dart-define=WHISPER_NO_FALLBACK=true
        noFallback: const bool.fromEnvironment('WHISPER_NO_FALLBACK'),
        suppressNonSpeechTokens: true,
        // surt-small-v3 quirk: without a prompt it starts with a junk "!" in the
        // slot where it wants the last word, so the last word is lost. A short
        // Gurmukhi prompt brings it back (6 of 11 test clips, none worse); see
        // docs/flows/shabad/voice_search_whisper.md.
        initialPrompt: _prompt,
        vadModelPath: await _vadModelPath(),
        vadSpeechPadMs: 100,
      ),
      modelPath: model.path,
    );
    _warm = true;
    debugPrint('${AppConstants.logTag} WHISPER: ${sw.elapsedMilliseconds} ms -> "${res.text.trim()}"');
    return res.text.trim();
  }

  /// Loads the model into memory ahead of the first search, so the first
  /// voice search doesn't pay the load time. Transcribes a short silent clip:
  /// VAD finds no speech, so this costs only the load.
  Future<void> warmUp() {
    if (_warm) return Future.value();
    return _warming ??= _warmUp().whenComplete(() => _warming = null);
  }

  Future<void> _warmUp() async {
    if (!await isModelReady()) return;
    final dir = await _tempDirectory();
    final silent = File(p.join(dir.path, 'voice_warmup.wav'));
    try {
      await silent.writeAsBytes(_silentWav(const Duration(milliseconds: 500)), flush: true);
      final sw = Stopwatch()..start();
      await _transcribe(silent.path);
      debugPrint('${AppConstants.logTag} WHISPER: model warmed up in ${sw.elapsedMilliseconds} ms');
    } catch (e) {
      _warm = false;
      debugPrint('${AppConstants.logTag} WHISPER: warm-up failed: $e');
    } finally {
      deleteQuietly(silent.path);
    }
  }

  Future<void> releaseModel() async {
    _warm = false;
    try {
      await _whisper.releaseModel();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await cancelRecording();
    await _recorder?.dispose();
    _recorder = null;
  }

  /// Phones: 4 threads keep whisper on the fast cores (all 8 cores were slower
  /// and jumpy on a Galaxy A37). Macs: use the performance cores.
  int get _threads => defaultTargetPlatform == TargetPlatform.macOS
      ? Platform.numberOfProcessors.clamp(1, 8)
      : 4;

  /// whisper.cpp needs a file path, so the bundled VAD model is copied out once.
  Future<String> _vadModelPath() async {
    if (_vadPath != null) return _vadPath!;
    final data = await rootBundle.load(_vadAsset);
    final file = File(p.join((await modelsDirectory()).path, _vadFileName));
    if (!file.existsSync() || file.lengthSync() != data.lengthInBytes) {
      await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
    }
    return _vadPath = file.path;
  }

  static Uint8List _silentWav(Duration length) {
    const rate = 16000;
    final samples = rate * length.inMilliseconds ~/ 1000;
    final dataBytes = samples * 2;
    final b = ByteData(44 + dataBytes);
    void ascii(int at, String s) {
      for (var i = 0; i < s.length; i++) {
        b.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    b.setUint32(4, 36 + dataBytes, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    b.setUint32(16, 16, Endian.little); // PCM header size
    b.setUint16(20, 1, Endian.little); // PCM
    b.setUint16(22, 1, Endian.little); // mono
    b.setUint32(24, rate, Endian.little);
    b.setUint32(28, rate * 2, Endian.little); // byte rate
    b.setUint16(32, 2, Endian.little); // block align
    b.setUint16(34, 16, Endian.little); // bits per sample
    ascii(36, 'data');
    b.setUint32(40, dataBytes, Endian.little);
    return b.buffer.asUint8List();
  }

  /// Deletes a temporary recording; never throws.
  static void deleteQuietly(String? path) {
    if (path == null) return;
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }
}
