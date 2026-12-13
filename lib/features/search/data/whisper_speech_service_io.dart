import 'dart:io';
import 'dart:typed_data';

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

  /// 1-second synthetic "Waheguru ji" (16 kHz mono WAV) used only for warm-up.
  static const _warmupAsset = 'assets/models/voice_warmup.wav';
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

  // 16 kHz mono 16-bit WAV is exactly what whisper.cpp reads, so no conversion.
  // Auto-gain and noise suppression off: auto-gain lifts room noise in pauses
  // (Whisper then invents words there), noise suppression smears consonants.
  static const _recordConfig = RecordConfig(
    encoder: AudioEncoder.wav,
    sampleRate: 16000,
    numChannels: 1,
    autoGain: false,
    noiseSuppress: false,
  );

  bool _micPrimed = false;

  /// The very first recording after the app starts came out bad on phones and
  /// Macs (start-up noise: Whisper invented words and re-decoded for ~25 s).
  /// A short throwaway recording gets the microphone past that. Never asks for
  /// permission itself: without it, this does nothing.
  Future<void> primeMicrophone() async {
    if (_micPrimed) return;
    try {
      if (!await _rec.hasPermission(request: false)) return;
      _micPrimed = true;
      final path = p.join((await _tempDirectory()).path, 'voice_prime.wav');
      await _rec.start(_recordConfig, path: path);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await _rec.cancel();
      deleteQuietly(path);
    } catch (e) {
      debugPrint('${AppConstants.logTag} WHISPER: mic priming failed: $e');
    }
  }

  Future<void> startRecording() async {
    await primeMicrophone(); // first use only (permission was just granted)
    final dir = await _tempDirectory();
    final path = p.join(dir.path, 'voice_${DateTime.now().millisecondsSinceEpoch}.wav');
    await _rec.start(_recordConfig, path: path);
    _recordingPath = path;
  }

  /// Rewrites a WAV with only the standard 44-byte header + audio. The plugin's
  /// Android WAV reader assumes that layout: a WAV with extra chunks (macOS `say`
  /// adds an "FLLR" filler) was read as noise and decoding looped for minutes.
  /// Returns null for anything that isn't a PCM WAV.
  static Uint8List? plainWav(Uint8List bytes) {
    if (bytes.length < 44 || String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') return null;
    final h = ByteData.sublistView(bytes);
    int? fmtAt;
    int? dataAt;
    int dataLen = 0;
    var pos = 12;
    while (pos + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(pos, pos + 4));
      final len = h.getUint32(pos + 4, Endian.little);
      if (id == 'fmt ') fmtAt = pos + 8;
      if (id == 'data') {
        dataAt = pos + 8;
        dataLen = len.clamp(0, bytes.length - dataAt);
        break;
      }
      pos += 8 + len + (len.isOdd ? 1 : 0);
    }
    if (fmtAt == null || dataAt == null) return null;
    final out = BytesBuilder(copy: false)
      ..add(ascii('RIFF'))
      ..add(_u32(36 + dataLen))
      ..add(ascii('WAVEfmt '))
      ..add(_u32(16))
      ..add(bytes.sublist(fmtAt, fmtAt + 16)) // format, channels, rate, byte rate, align, bits
      ..add(ascii('data'))
      ..add(_u32(dataLen))
      ..add(bytes.sublist(dataAt, dataAt + dataLen));
    return out.toBytes();
  }

  static Uint8List ascii(String s) => Uint8List.fromList(s.codeUnits);
  static Uint8List _u32(int v) => (ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List();

  /// Removes the first [cut] of a recording (tap sound + microphone start-up
  /// noise), rewriting the WAV header. Leaves very short files untouched.
  static Future<void> trimStart(String path, {Duration cut = const Duration(milliseconds: 300)}) async {
    final file = File(path);
    final bytes = await file.readAsBytes();
    if (bytes.length < 44) return;
    final h = ByteData.sublistView(bytes);
    if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') return;
    final rate = h.getUint32(24, Endian.little);
    final blockAlign = h.getUint16(32, Endian.little);
    // Find the 'data' chunk (headers are not always exactly 44 bytes).
    var pos = 12;
    while (pos + 8 <= bytes.length && String.fromCharCodes(bytes.sublist(pos, pos + 4)) != 'data') {
      pos += 8 + h.getUint32(pos + 4, Endian.little);
    }
    if (pos + 8 > bytes.length || rate == 0 || blockAlign == 0) return;
    final dataStart = pos + 8;
    final dataLen = bytes.length - dataStart;
    final drop = (rate * cut.inMilliseconds ~/ 1000) * blockAlign;
    if (dataLen <= drop * 3) return; // keep short recordings as they are
    final out = BytesBuilder(copy: false)
      ..add(bytes.sublist(0, dataStart))
      ..add(bytes.sublist(dataStart + drop));
    final result = out.toBytes();
    final oh = ByteData.sublistView(result);
    oh.setUint32(4, result.length - 8, Endian.little);
    oh.setUint32(pos + 4, dataLen - drop, Endian.little);
    await file.writeAsBytes(result, flush: true);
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
  ///
  /// [trimSilence] runs the Silero VAD first (normal). Without it, the whole
  /// recording is decoded: used as a retry when VAD judged sung Gurbani (with
  /// music) as "no speech".
  Future<String> transcribe(String wavPath, {bool trimSilence = true}) async {
    // A search right after opening the screen waits for the warm-up instead of
    // loading a second copy of the model next to it.
    // Never wait forever: if warm-up is stuck, transcribe anyway.
    final warming = _warming;
    if (warming != null) {
      await warming.timeout(const Duration(seconds: 20), onTimeout: () {
        debugPrint('${AppConstants.logTag} WHISPER: warm-up still running, not waiting for it');
      });
    }
    return _transcribe(wavPath, trimSilence: trimSilence);
  }

  /// Stops a transcription that is running now (the user tapped ✕). Its
  /// [transcribe] call then fails; the caller ignores that.
  void abort() {
    try {
      WhisperNativeControls.abort();
    } catch (e) {
      debugPrint('${AppConstants.logTag} WHISPER: abort failed: $e');
    }
  }

  // No shorter encoder window (audio_ctx): it would be faster, but with this
  // Gurbani fine-tune it produced garbage on a Galaxy A37 (38 s, wrong text).
  // The native switch stays available: WhisperNativeControls.setAudioContext.

  Future<String> _transcribe(String wavPath, {bool trimSilence = true}) async {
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
        vadModelPath: trimSilence ? await _vadModelPath() : null,
        vadSpeechPadMs: trimSilence ? 100 : null,
      ),
      modelPath: model.path,
    );
    _warm = true;
    debugPrint('${AppConstants.logTag} WHISPER: ${sw.elapsedMilliseconds} ms -> "${res.text.trim()}"');
    return res.text.trim();
  }

  /// Prepares everything ahead of the first search, in the background:
  /// * the microphone (a short throwaway recording, see [primeMicrophone]);
  /// * the model: transcribes a bundled 1-second spoken clip. Speech (not
  ///   silence) matters: the first real decode also prepares the model's
  ///   weights for the CPU, which made the first search ~2x slower (20 s vs
  ///   10 s on a Galaxy A37) when warm-up used silence.
  Future<void> warmUp() {
    if (_warm) return Future.value();
    return _warming ??= _warmUp().whenComplete(() => _warming = null);
  }

  Future<void> _warmUp() async {
    if (!await isModelReady()) return;
    await primeMicrophone();
    final clip = File(p.join((await _tempDirectory()).path, 'voice_warmup.wav'));
    try {
      final data = await rootBundle.load(_warmupAsset);
      final plain = plainWav(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      if (plain == null) return;
      await clip.writeAsBytes(plain, flush: true);
      final sw = Stopwatch()..start();
      await _transcribe(clip.path);
      debugPrint('${AppConstants.logTag} WHISPER: model warmed up in ${sw.elapsedMilliseconds} ms '
          '(engine: ${WhisperNativeControls.engine})');
    } catch (e) {
      _warm = false;
      debugPrint('${AppConstants.logTag} WHISPER: warm-up failed: $e');
    } finally {
      deleteQuietly(clip.path);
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

  /// Deletes a temporary recording; never throws.
  static void deleteQuietly(String? path) {
    if (path == null) return;
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }
}
