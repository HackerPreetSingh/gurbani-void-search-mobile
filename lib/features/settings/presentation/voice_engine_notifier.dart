import 'package:apple_speech/apple_speech.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../search/data/whisper_speech_service.dart';
import '../data/sources/settings_data_source.dart';

/// Which speech recognizer the mic button uses.
enum VoiceEngine {
  /// On-device Whisper: fully offline, Gurbani-tuned model.
  whisper,

  /// The platform recognizer: Google Punjabi (Android); Apple Punjabi on the device
  /// (iOS/macOS 26+, see [applePunjabiVoiceProvider]), else Apple Hindi -> Gurmukhi.
  system,
}

/// The user's voice engine choice (About page). Defaults per platform
/// ([AppConstants.defaultToWhisperVoiceApple] / [AppConstants.defaultToWhisperVoiceAndroid]);
/// iOS/macOS 26+ with Apple's Punjabi recognizer default to [VoiceEngine.system].
/// Platforms without Whisper always report [VoiceEngine.system].
///
/// Android with [VoiceEngine.system] still uses Whisper when there is no
/// internet (see VoiceSearchNotifier).
class VoiceEngineNotifier extends AsyncNotifier<VoiceEngine> {
  @override
  Future<VoiceEngine> build() async {
    if (!WhisperSpeechService.isSupportedPlatform) return VoiceEngine.system;
    final stored = await ref.watch(settingsDataSourceProvider).getVoiceEngine();
    return switch (stored) {
      'whisper' => VoiceEngine.whisper,
      'system' => VoiceEngine.system,
      _ => await _defaultIsWhisper() ? VoiceEngine.whisper : VoiceEngine.system,
    };
  }

  Future<bool> _defaultIsWhisper() async {
    if (defaultTargetPlatform == TargetPlatform.android) return AppConstants.defaultToWhisperVoiceAndroid;
    // Apple's own Punjabi recognizer (iOS/macOS 26+) is better than Whisper and needs no download.
    if (await ref.watch(applePunjabiVoiceProvider.future)) return false;
    return AppConstants.defaultToWhisperVoiceApple;
  }

  Future<void> setEngine(VoiceEngine engine) async {
    state = AsyncData(engine);
    await ref.read(settingsDataSourceProvider).saveVoiceEngine(engine.name);
  }
}

/// iOS/macOS 26+: Apple's on-device Punjabi recognizer is available (false elsewhere).
final applePunjabiVoiceProvider = FutureProvider<bool>((ref) => ApplePunjabiSpeech.isSupported());

final voiceEngineProvider = AsyncNotifierProvider<VoiceEngineNotifier, VoiceEngine>(VoiceEngineNotifier.new);

/// Shared Whisper service (one recorder, one loaded model per app).
final whisperSpeechServiceProvider = Provider<WhisperSpeechService>((ref) {
  final service = WhisperSpeechService();
  ref.onDispose(service.dispose);
  return service;
});

/// Whether the Whisper model file is on this device. Invalidate after a download.
final whisperModelReadyProvider = FutureProvider<bool>(
  (ref) => ref.watch(whisperSpeechServiceProvider).isModelReady(),
);
