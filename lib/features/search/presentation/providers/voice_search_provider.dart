import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'keyboard_providers.dart';

enum VoiceSearchStatus { idle, initializing, listening }

class VoiceSearchState {
  const VoiceSearchState({
    this.status = VoiceSearchStatus.idle,
    this.transcript = '',
    this.message,
  });

  final VoiceSearchStatus status;

  /// Latest (partial or final) recognized words for the active session.
  final String transcript;

  /// One-shot user-facing hint/error. Reset to null when a new session starts.
  final String? message;

  bool get isActive => status != VoiceSearchStatus.idle;
  bool get isListening => status == VoiceSearchStatus.listening;

  VoiceSearchState copyWith({VoiceSearchStatus? status, String? transcript, String? message}) {
    return VoiceSearchState(
      status: status ?? this.status,
      transcript: transcript ?? this.transcript,
      message: message ?? this.message,
    );
  }
}

/// Voice-to-search bridge.
///
/// Uses the platform speech recognizer (Android `RecognitionService`, iOS
/// `SFSpeechRecognizer`, Web Speech API) and pushes the recognized words into
/// [searchQueryProvider]. The existing search pipeline then reduces the spoken
/// phrase to first letters (`initials_pa` / `initials_en`), which tolerates the
/// spelling drift between modern speech output and Gurbani orthography far
/// better than matching the raw `transliteration` text.
///
/// Recognition language follows the active keyboard: Punjabi -> `pa-IN`,
/// English -> `en-IN`.
class VoiceSearchNotifier extends Notifier<VoiceSearchState> {
  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;
  List<LocaleName>? _locales;
  bool _isPunjabiSession = true;

  @override
  VoiceSearchState build() {
    ref.onDispose(() {
      if (_speech.isListening) _speech.cancel();
    });
    return const VoiceSearchState();
  }

  Future<void> toggle() => state.isActive ? stop() : start();

  Future<void> start() async {
    if (state.isActive) return;
    state = const VoiceSearchState(status: VoiceSearchStatus.initializing);

    if (!_initialized) {
      try {
        _initialized = await _speech.initialize(onError: _onError, onStatus: _onStatus);
      } catch (_) {
        _initialized = false;
      }
      if (!_initialized) {
        final permitted = await _safeHasPermission();
        state = VoiceSearchState(
          message: permitted
              ? 'Voice search is not available on this device.'
              : 'Microphone permission is required for voice search. Please allow it in Settings.',
        );
        return;
      }
    }

    _isPunjabiSession = ref.read(keyboardTypeProvider) == KeyboardType.punjabi;
    final localeId = await _resolveLocaleId(_isPunjabiSession);

    // Give the results list the full screen while the user is speaking.
    ref.read(customKeyboardVisibleProvider.notifier).setVisible(false);
    state = const VoiceSearchState(status: VoiceSearchStatus.listening);

    try {
      await _speech.listen(
        onResult: _onResult,
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          listenMode: ListenMode.search,
          partialResults: true,
          cancelOnError: true,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 3),
        ),
      );
    } catch (_) {
      state = const VoiceSearchState(message: 'Could not start voice search. Please try again.');
    }
  }

  Future<void> stop() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
    if (state.isActive) state = state.copyWith(status: VoiceSearchStatus.idle);
  }

  void _onResult(SpeechRecognitionResult result) {
    final text = sanitizeTranscript(result.recognizedWords);
    if (text.isNotEmpty) {
      ref.read(searchQueryProvider.notifier).setQuery(text);
    }
    if (result.finalResult) {
      // Speaking is done and the search is fired: keep the results list unobstructed.
      ref.read(customKeyboardVisibleProvider.notifier).setVisible(false);
    }
    state = state.copyWith(
      transcript: text,
      status: result.finalResult ? VoiceSearchStatus.idle : null,
    );
  }

  void _onStatus(String status) {
    if ((status == SpeechToText.doneStatus || status == SpeechToText.notListeningStatus) && state.isActive) {
      state = state.copyWith(status: VoiceSearchStatus.idle);
    }
  }

  void _onError(SpeechRecognitionError error) {
    if (!error.permanent) return;
    final heardSomething = state.transcript.isNotEmpty;
    state = VoiceSearchState(
      transcript: state.transcript,
      message: heardSomething ? null : _messageFor(error.errorMsg),
    );
  }

  String _messageFor(String code) {
    switch (code) {
      case 'error_no_match':
      case 'error_speech_timeout':
        return "Didn't catch that. Tap the mic and speak a Gurbani Tukk.";
      case 'error_language_not_supported':
      case 'error_language_unavailable':
        return _isPunjabiSession
            ? 'Punjabi speech recognition is not available. Install Punjabi in your device speech settings, or switch the keyboard to English.'
            : 'English speech recognition is not available on this device.';
      case 'error_network':
      case 'error_network_timeout':
      case 'error_server':
      case 'error_server_disconnected':
        return 'Offline speech pack not installed. Download it in device speech settings or connect to the internet.';
      case 'error_permission':
      case 'error_insufficient_permissions':
        return 'Microphone permission is required for voice search. Please allow it in Settings.';
      case 'error_busy':
      case 'error_recognizer_busy':
        return 'Speech recognizer is busy. Please try again.';
      default:
        return 'Voice search error ($code). Please try again.';
    }
  }

  Future<String?> _resolveLocaleId(bool punjabi) async {
    try {
      _locales ??= await _speech.locales();
    } catch (_) {
      _locales = const [];
    }
    String norm(String id) => id.toLowerCase().replaceAll('_', '-');

    if (punjabi) {
      final match = _locales!.where((l) => norm(l.localeId).startsWith('pa')).firstOrNull;
      // Some recognizers support Punjabi without advertising it; request it anyway.
      return match?.localeId ?? 'pa-IN';
    }
    final enIn = _locales!.where((l) => norm(l.localeId) == 'en-in').firstOrNull;
    if (enIn != null) return enIn.localeId;
    try {
      return (await _speech.systemLocale())?.localeId;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _safeHasPermission() async {
    try {
      return await _speech.hasPermission;
    } catch (_) {
      return false;
    }
  }

  /// Keeps only Gurmukhi, Latin letters, digits and whitespace so that the
  /// repository's script detection (`_isRoman`) stays reliable.
  static String sanitizeTranscript(String raw) {
    return raw
        .replaceAll(RegExp(r'[^਀-੿a-zA-Z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

final voiceSearchProvider = NotifierProvider<VoiceSearchNotifier, VoiceSearchState>(
  () => VoiceSearchNotifier(),
);
