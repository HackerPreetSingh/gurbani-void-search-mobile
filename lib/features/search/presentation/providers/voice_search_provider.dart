import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../settings/presentation/voice_engine_notifier.dart';
import '../../data/offline_speech_service.dart';
import '../../data/whisper_speech_service.dart';
import '../../domain/services/devanagari_to_gurmukhi.dart';
import '../../domain/services/voice_match/voice_hints.dart';
import '../search_view_model.dart';
import 'keyboard_providers.dart';

/// [transcribing]: Whisper only, recording finished and the model is turning it into text.
enum VoiceSearchStatus { idle, initializing, listening, transcribing }

class VoiceSearchState {
  const VoiceSearchState({
    this.status = VoiceSearchStatus.idle,
    this.transcript = '',
    this.message,
    this.offerOfflineDownload = false,
    this.offerVoiceModelDownload = false,
  });

  final VoiceSearchStatus status;

  /// Latest (partial or final) recognized words for the active session.
  final String transcript;

  /// One-shot user-facing hint/error. Reset to null when a new session starts.
  final String? message;

  /// Show a "Download" action with [message] (Punjabi offline speech model, Android).
  final bool offerOfflineDownload;

  /// Show a "Download" action with [message] for the offline (Whisper) voice model.
  final bool offerVoiceModelDownload;

  bool get isActive => status != VoiceSearchStatus.idle;
  bool get isListening => status == VoiceSearchStatus.listening;
  bool get isTranscribing => status == VoiceSearchStatus.transcribing;

  /// The offer flags are not carried over: they only apply to the message they are set with.
  VoiceSearchState copyWith({
    VoiceSearchStatus? status,
    String? transcript,
    String? message,
    bool offerOfflineDownload = false,
    bool offerVoiceModelDownload = false,
  }) {
    return VoiceSearchState(
      status: status ?? this.status,
      transcript: transcript ?? this.transcript,
      message: message ?? this.message,
      offerOfflineDownload: offerOfflineDownload,
      offerVoiceModelDownload: offerVoiceModelDownload,
    );
  }
}

/// Voice-to-search bridge.
///
/// Two engines (chosen in About, see [voiceEngineProvider]):
/// * Whisper (Android/iOS/macOS, offline): records a WAV until the speaker pauses,
///   then transcribes it on the device ([WhisperSpeechService]).
/// * The platform speech recognizer (Android `RecognitionService`, iOS
///   `SFSpeechRecognizer`, Web Speech API). Also used when the Whisper model
///   isn't on the device yet, and on web.
///
/// Either way the words are pushed into [searchQueryProvider]. The existing search pipeline then reduces the spoken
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
  bool _searchedThisSession = false;
  final OfflineSpeechService _offline = OfflineSpeechService();
  bool _offlineTipShown = false;
  bool _onDeviceSession = false;
  static const _punjabiTag = 'pa-IN';

  // --- Whisper session state ---
  bool _whisperSession = false;
  bool _whisperMissingTipShown = false;
  bool _oldDatabaseTipShown = false;
  StreamSubscription<double>? _levelSub;
  Timer? _maxTimer;
  double? _noiseFloor;
  bool _heardSpeech = false;
  DateTime? _quietSince;
  DateTime _recordStart = DateTime.now();

  /// Recording stops this long after the speaker goes quiet. Long enough for the
  /// breath / note gaps of sung Gurbani.
  static const _endSilence = Duration(milliseconds: 2500);

  /// Never stop automatically before this (singing often starts slowly).
  static const _minRecording = Duration(seconds: 3);

  /// Give up when nothing is said within this time.
  static const _noSpeechTimeout = Duration(seconds: 7);

  /// Hard cap for one recording (a sung Tukk can be long).
  static const _maxRecording = Duration(seconds: 20);

  /// The room's background level is never assumed louder than this (dBFS), so
  /// singing that starts right away (or with harmonium) still counts as sound.
  static const _maxNoiseFloor = -45.0;

  WhisperSpeechService get _whisper => ref.read(whisperSpeechServiceProvider);

  @override
  VoiceSearchState build() {
    ref.onDispose(() {
      if (_speech.isListening) _speech.cancel();
      _stopLevelWatch();
      if (_whisperSession) _whisper.cancelRecording();
    });
    // Load the Whisper model while the user looks at the search screen, so the
    // first voice search doesn't wait for it.
    Future.microtask(() async {
      if (await _shouldUseWhisper()) await _whisper.warmUp();
    });
    if (kDebugMode && _offline.isSupportedPlatform) {
      // Debug builds: log what Google reports about offline Punjabi once at start.
      Future.microtask(() async {
        await _offline.isOnline();
        await _offline.status(_punjabiTag);
      });
    }
    return const VoiceSearchState();
  }

  static bool get _isApple =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS);

  Future<void> toggle() => state.isActive ? stop() : start();

  /// Bumped by [cancel]: a session started before it must not touch the UI.
  int _session = 0;

  /// The ✕ next to the mic: stops voice search right away, at any stage
  /// (listening, or still recognising), and shows nothing.
  Future<void> cancel() async {
    if (!state.isActive) return;
    _session++;
    if (_whisperSession) {
      _stopLevelWatch();
      if (state.isTranscribing) {
        _whisper.abort(); // stop the native decode; its result is ignored
      } else {
        await _whisper.cancelRecording();
      }
    } else if (_speech.isListening) {
      await _speech.cancel();
    }
    state = const VoiceSearchState();
  }

  Future<void> start() async {
    if (state.isActive) return;
    state = const VoiceSearchState(status: VoiceSearchStatus.initializing);
    _whisperSession = false;

    if (await _shouldUseWhisper()) {
      await _startWhisper();
      return;
    }
    if (await _whisperChosenButMissing() && !_whisperMissingTipShown) {
      // Offline chosen but its model isn't here yet: offer the one-time
      // download, and use online voice search for this time.
      _whisperMissingTipShown = true;
      state = state.copyWith(
        status: VoiceSearchStatus.initializing,
        message: 'Offline voice needs a one-time download (264 MB). Online voice search is used until then.',
        offerVoiceModelDownload: true,
      );
    }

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
    // Apple (iOS/macOS) Hindi sessions: bias towards Gurbani words and use dictation
    // mode, which suits a recited sentence better than short search terms.
    final appleHindi = _isApple && (localeId ?? '').toLowerCase().startsWith('hi');

    // Android, no internet: use Google's on-device Punjabi model if it is installed.
    var onDevice = false;
    if (_offline.isSupportedPlatform && _isPunjabiSession && await _offline.isOnline() == false) {
      final st = await _offline.status(_punjabiTag);
      // installed == null: Android 12 can't report languages -> just try on-device.
      if (st.installed == true || (st.installed == null && st.onDeviceAvailable)) {
        onDevice = true;
      } else {
        state = VoiceSearchState(
          message: st.pending == true
              ? 'Punjabi offline speech is still downloading. Please try again in a few minutes.'
              : st.supported == true
                  ? 'You are offline. Download Punjabi offline speech (once, with internet) to use voice search without internet.'
                  : "Offline voice search isn't available for Punjabi on this phone. Please connect to the internet.",
          offerOfflineDownload: st.supported == true && st.pending != true,
        );
        return;
      }
    }

    // Give the results list the full screen while the user is speaking.
    ref.read(customKeyboardVisibleProvider.notifier).setVisible(false);
    state = const VoiceSearchState(status: VoiceSearchStatus.listening);
    _searchedThisSession = false;

    try {
      await _speech.listen(
        onResult: _onResult,
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          listenMode: appleHindi ? ListenMode.dictation : ListenMode.search,
          contextualPhrases: appleHindi ? VoiceHints.hindiGurbani : null,
          partialResults: true,
          onDevice: _onDeviceSession = onDevice,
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
    if (_whisperSession) {
      // Tapping the mic while recording = "I'm done": search what was said.
      // While transcribing there is nothing to stop.
      if (state.isListening) await _finishWhisper();
      return;
    }
    if (_speech.isListening) {
      await _speech.stop();
    }
    if (state.isActive) state = state.copyWith(status: VoiceSearchStatus.idle);
  }

  void _onResult(SpeechRecognitionResult result) {
    // Partial words only update the "Listening..." banner; the search runs once,
    // on the final result (or on 'done' if no final result arrives).
    final text = sanitizeTranscript(result.recognizedWords);
    state = state.copyWith(
      transcript: text,
      status: result.finalResult ? VoiceSearchStatus.idle : null,
    );
    if (result.finalResult && text.isNotEmpty) {
      // The recognizer's other guesses: often one is closer to the Gurbani text.
      final alternates = <String>[];
      for (final a in result.alternates) {
        final alt = sanitizeTranscript(a.recognizedWords);
        if (alt.isNotEmpty && alt != text && !alternates.contains(alt)) alternates.add(alt);
        if (alternates.length >= 3) break;
      }
      _fireSearch(text, alternates: alternates);
    }
  }

  void _onStatus(String status) {
    if (status == SpeechToText.doneStatus && !_searchedThisSession && state.transcript.isNotEmpty) {
      _fireSearch(state.transcript);
    }
    if ((status == SpeechToText.doneStatus || status == SpeechToText.notListeningStatus) && state.isActive) {
      state = state.copyWith(status: VoiceSearchStatus.idle);
    }
  }

  void _fireSearch(String text, {List<String> alternates = const []}) {
    if (_searchedThisSession) return;
    _searchedThisSession = true;
    // Speaking is done and the search is fired: keep the results list unobstructed.
    ref.read(customKeyboardVisibleProvider.notifier).setVisible(false);
    // voiceSearch() records the transcript synchronously, so the search-bar update
    // below does not start a second (initials) search.
    ref.read(searchViewModelProvider.notifier).voiceSearch(text, alternates: alternates).then((usedVoiceIndex) {
      // An older downloaded database has no voice index, so voice search fell
      // back to the much weaker first-letter search. Tell the user once.
      if (!usedVoiceIndex && !kIsWeb && !_oldDatabaseTipShown) {
        _oldDatabaseTipShown = true;
        state = state.copyWith(
          message: 'For accurate voice search, update the database: About → Offline Gurbani Database → Update.',
        );
      }
    });
    ref.read(searchQueryProvider.notifier).setQuery(text);
    if (!_whisperSession) _maybeSuggestOfflineDownload();
  }

  // ------------------------------------------------------------------ Whisper

  /// Whisper when it is chosen in About, or (Android) when Google is chosen but
  /// there is no internet: Google has no offline Punjabi, Whisper does.
  /// Either way only if the Whisper model is on the device.
  Future<bool> _shouldUseWhisper() async {
    if (!WhisperSpeechService.isSupportedPlatform) return false;
    try {
      if (!await _whisper.isModelReady()) return false;
      final engine = await ref.read(voiceEngineProvider.future);
      if (engine == VoiceEngine.whisper) return true;
      return _offline.isSupportedPlatform && await _offline.isOnline() == false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _whisperChosenButMissing() async {
    if (!WhisperSpeechService.isSupportedPlatform) return false;
    try {
      return await ref.read(voiceEngineProvider.future) == VoiceEngine.whisper &&
          !await _whisper.isModelReady();
    } catch (_) {
      return false;
    }
  }

  Future<void> _startWhisper() async {
    if (!await _whisper.hasPermission()) {
      state = const VoiceSearchState(
        message: 'Microphone permission is required for voice search. Please allow it in Settings.',
      );
      return;
    }
    try {
      await _whisper.startRecording();
    } catch (e) {
      debugPrint('${AppConstants.logTag} WHISPER: could not start recording: $e');
      state = const VoiceSearchState(message: 'Could not start the microphone. Please try again.');
      return;
    }
    _whisperSession = true;
    _searchedThisSession = false;
    _noiseFloor = null;
    _heardSpeech = false;
    _quietSince = null;
    _recordStart = DateTime.now();
    ref.read(customKeyboardVisibleProvider.notifier).setVisible(false);
    state = const VoiceSearchState(status: VoiceSearchStatus.listening);

    _levelSub = _whisper.levels(const Duration(milliseconds: 100)).listen(_onLevel);
    _maxTimer = Timer(_maxRecording, () {
      if (state.isListening) _finishWhisper();
    });
  }

  /// Ends the recording on its own: after [_endSilence] of quiet once speech was
  /// heard, or after [_noSpeechTimeout] if nothing was said. "Speech" means
  /// clearly louder than the room's background level, measured as it goes.
  void _onLevel(double db) {
    if (!state.isListening || db.isNaN || db.isInfinite) return;
    final start = _noiseFloor == null ? (db < _maxNoiseFloor ? db : _maxNoiseFloor) : _noiseFloor!;
    final floor = _noiseFloor = db < start ? db : (start + 0.05 < _maxNoiseFloor ? start + 0.05 : start);
    final now = DateTime.now();
    if (now.difference(_recordStart) < _minRecording) {
      if (db > floor + 15 && db > -50) _heardSpeech = true;
      return;
    }
    final loud = db > floor + 15 && db > -50;
    if (loud) {
      _heardSpeech = true;
      _quietSince = null;
      return;
    }
    if (_heardSpeech) {
      final quiet = db < floor + 8;
      if (!quiet) return;
      _quietSince ??= now;
      if (now.difference(_quietSince!) >= _endSilence) _finishWhisper();
    } else if (now.difference(_recordStart) >= _noSpeechTimeout) {
      _finishWhisper();
    }
  }

  void _stopLevelWatch() {
    _levelSub?.cancel();
    _levelSub = null;
    _maxTimer?.cancel();
    _maxTimer = null;
  }

  Future<void> _finishWhisper() async {
    if (!state.isListening) return;
    _stopLevelWatch();
    state = state.copyWith(status: VoiceSearchStatus.transcribing);
    final session = _session;
    bool cancelled() => session != _session; // user tapped ✕ meanwhile

    String text = '';
    String? path;
    final sw = Stopwatch()..start();
    try {
      path = await _whisper.stopRecording();
      if (path != null) {
        await WhisperSpeechService.trimStart(path); // drop tap + mic start-up noise
        text = sanitizeTranscript(await _whisper.transcribe(path));
        // The silence trimmer can judge singing (with music) as "no speech".
        // If the mic clearly heard something, try once without it.
        if (text.isEmpty && _heardSpeech && !cancelled()) {
          debugPrint('${AppConstants.logTag} WHISPER: nothing after silence trimming, retrying without it');
          text = sanitizeTranscript(await _whisper.transcribe(path, trimSilence: false));
        }
      }
    } catch (e) {
      if (cancelled()) return; // aborted on purpose
      debugPrint('${AppConstants.logTag} WHISPER: transcription failed: $e');
      state = const VoiceSearchState(message: 'Could not recognise that. Please try again.');
      return;
    } finally {
      WhisperSpeechService.deleteQuietly(path);
    }
    if (cancelled()) return;
    debugPrint('${AppConstants.logTag} VOICE_TIMING: mic stop -> text in ${sw.elapsedMilliseconds} ms');

    if (text.isEmpty) {
      state = const VoiceSearchState(message: "Didn't catch that. Tap the mic and speak a Gurbani Tukk.");
      return;
    }
    state = VoiceSearchState(transcript: text);
    _fireSearch(text);
  }


  /// Once per app launch, while online: suggest downloading the offline Punjabi
  /// model if the phone supports it but it isn't installed yet.
  Future<void> _maybeSuggestOfflineDownload() async {
    if (_offlineTipShown || !_offline.isSupportedPlatform || !_isPunjabiSession) return;
    _offlineTipShown = true;
    if (await _offline.isOnline() != true) return;
    final st = await _offline.status(_punjabiTag);
    if (st.supported == true && st.installed == false && st.pending != true) {
      state = state.copyWith(
        message: 'Tip: download Punjabi offline speech so voice search also works without internet.',
        offerOfflineDownload: true,
      );
    }
  }

  /// Triggered from the "Download" action next to the message.
  Future<void> downloadOfflinePunjabi() async {
    final started = await _offline.download(_punjabiTag);
    state = state.copyWith(
      message: started
          ? 'Downloading Punjabi offline speech in the background. Voice search will work offline once it finishes.'
          : 'Could not start the download. You can add Punjabi under Settings → Google voice typing → Offline speech recognition.',
    );
  }

  void _onError(SpeechRecognitionError error) {
    if (!error.permanent) return;
    final heardSomething = state.transcript.isNotEmpty;
    final languageMissing =
        error.errorMsg == 'error_language_not_supported' || error.errorMsg == 'error_language_unavailable';
    // Offline Android session and Google has no Punjabi model on the phone yet:
    // offer the in-app download instead of the generic message.
    final offerDownload = languageMissing && _isPunjabiSession && _offline.isSupportedPlatform;
    state = VoiceSearchState(
      transcript: state.transcript,
      message: heardSomething
          ? null
          : offerDownload
              ? (_onDeviceSession
                  ? 'Punjabi offline speech is not downloaded on this phone yet. Tap Download (needs internet once).'
                  : 'Punjabi speech is not available right now. Tap Download to get the Punjabi speech model.')
              : _messageFor(error.errorMsg),
      offerOfflineDownload: offerDownload && !heardSomething,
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
      if (match != null) return match.localeId;
      // Apple's recognizer (iOS/macOS) has no Punjabi model at all. Listen in Hindi
      // instead; the Devanagari transcript is converted to Gurmukhi in
      // [sanitizeTranscript], so search behaves the same.
      if (_isApple) {
        final hindi = _locales!.where((l) => norm(l.localeId).startsWith('hi')).firstOrNull;
        if (hindi != null) return hindi.localeId;
      }
      // Android's Google recognizer supports Punjabi even when not advertised.
      return 'pa-IN';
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
  ///
  /// Words that start with a vowel sign or other combining mark are dropped: no
  /// real Gurmukhi word does, and Whisper sometimes emits a broken first
  /// character (e.g. "�ਾਮ") that would otherwise leave such a fragment behind.
  static String sanitizeTranscript(String raw) {
    return DevanagariToGurmukhi.convert(raw)
        .replaceAll(RegExp(r'[^਀-੿a-zA-Z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !_startsWithMark.hasMatch(w))
        .join(' ');
  }

  static final _startsWithMark = RegExp(r'^[ਁ-ਃ਼-੍ੑੰੱੵ]');
}

final voiceSearchProvider = NotifierProvider<VoiceSearchNotifier, VoiceSearchState>(
  () => VoiceSearchNotifier(),
);
