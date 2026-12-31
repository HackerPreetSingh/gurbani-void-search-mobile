# Voice Search on iPhone, iPad and Mac (Apple's Punjabi recognizer)

Branch `feature/apple-voice` (2026-12-30, from the 2026-12-18/19 experiment branch `exp/apple-hindi`,
which was copied here and deleted). The app only: the website in Safari is unchanged (a website can't
use this recognizer; see [voice_search_web.md](voice_search_web.md)).

## Why
Apple's classic recognizer (`SFSpeechRecognizer`, used by `speech_to_text` and by Safari) has no
Punjabi. The app listened in Hindi and converted Devanagari → Gurmukhi, but Apple's Hindi model often
hears *different words*, which no conversion can repair.

Apple's newer **SpeechTranscriber** (SpeechAnalyzer framework, **iOS 26 / iPadOS 26 / macOS 26** and
newer) has **pa-IN**: on the device (Apple downloads its model once, no audio is sent to Apple), no
Speech Recognition permission needed (only the microphone). It writes **romanized** text
("taati vaao na lagai").

## Pipeline

```
Mic tap, Punjabi keyboard, iOS/macOS 26+ (VoiceSearchNotifier.start, voice_search_provider.dart)
   Whisper chosen in Settings AND its model on the device → Whisper (unchanged)
   else ApplePunjabiSpeech (packages/apple_speech): isSupported? model installed?
        (no model: "Getting Apple's Punjabi speech model (one time, needs internet)…")
   not supported (older iOS/macOS, Simulator) → the old Hindi recognizer, as before
   ▼
Native (AppleSpeechPlugin.swift): AVAudioEngine mic → converted to the model's format →
   SpeechAnalyzer + SpeechTranscriber(pa-IN, volatileResults + fastResults + alternativeTranscriptions)
   words stream while speaking (banner shows them)
   ▼
End: 2.5 s after the last new word, 7 s if nothing is said, 20 s at most, or mic tap
   → stop → Apple finalizes → "done" event: full text + up to 3 other sentence guesses
   ▼
RomanToGurmukhi.convert (roman_to_gurmukhi.dart) → sanitizeTranscript → the app's voice matcher
   (same as Android: VoiceCandidates + VoiceScorer; Apple's other guesses matched too,
   each Tukk keeps its best score)
```

The Whisper download tip ("Offline voice needs a one-time download (264 MB)…") is not shown when
Apple's Punjabi recognizer is used: it already works without internet once its model is there.

## Results
* `dart run bin/check_voice_index.dart --apple` (11 clips + real cases in
  `tool/apple_speech/live_cases.tsv`, with Apple's alternatives): **24/26 at #1, 25/26 in the top 5**
  (2026-12-30). The misses: "jagadang nagadang…" (#2) and the half Tukk "taati vaao na lag gai" (#8:
  several Tukks start with ਤਤੀ / ਤਾਤੀ ਵਾਉ ਨ ਲਗ…).
* App on the Mac (macOS 27, debug), real microphone, recorded clips played aloud
  (`integration_test/apple_voice_test.dart`): **4/5 at #1** (the miss is the half Tukk above).
* iPhone Simulator (iOS 26): the app builds and runs, but the Simulator has **no** Apple Punjabi
  model (`isSupported` = false), so it falls back to the Hindi recognizer. **A real iPhone with iOS 26
  is needed** to test the iPhone path (same Swift code as the Mac).

## Tools
* `xcrun swift tool/apple_speech/transcribe.swift pa-IN <file.wav>`: what Apple writes for a recording
  (`ALTS=1` also prints its alternatives). `tool/apple_speech/locales.swift`: which languages each
  recognizer has on this Mac.
* Test builds (debug/profile, or release with `--dart-define=DIAG=true`) write
  `<app support>/diag/voice_cases.tsv` (what was heard, Gurmukhi, top 3, stop reason, alternatives) and
  `voice_*.wav` (the exact audio, last 20): `lib/core/debug/diag_log.dart`. Real misses go into
  `tool/apple_speech/live_cases.tsv`.
* Mac app test with the real microphone:
  `flutter test integration_test/apple_voice_test.dart -d macos --dart-define=CLIPS=5`; it prints
  `SPEAK <n>` before each voice search; play clip n aloud then (e.g. `afplay`). Uses the Mac app's own
  data (search history gets new rows: back up `user_tracker.sqlite` first).

## Default and Settings (2026-12-31)
* iOS/macOS 26+ (`applePunjabiVoiceProvider` in `voice_engine_notifier.dart`): users who never touched
  the switch get Apple's Punjabi recognizer (Offline Voice Search off), even if Whisper is downloaded.
  Who turns Offline Voice Search on gets Whisper (once its model is there). Older iOS/macOS keep
  Whisper as the default (`AppConstants.defaultToWhisperVoiceApple`).
* Settings → Offline Voice Search, when off: "Off: using Apple's Punjabi voice recognition, on this
  device (Apple downloads it once)." The Beta note says Apple's Punjabi voice recognition is more
  reliable. Checked on the Mac (debug).
* About guide, section 1 (EN + PA): one sentence that iPhone, iPad and Mac with iOS / macOS 26+ use
  Apple's own Punjabi recognition on the device.
* Note: this Mac's app folder already has the Whisper model (copied there on 2026-12-13 during the
  Whisper tests), so its Settings shows "Offline voice downloaded (264 MB)" with Delete.

## Release
In 1.0.1+19 (2026-12-31, from `feature/whisper-voice`). Play (Android) only gets the About Settings card;
the Mac app is a local release build (`build/macos/Build/Products/Release/`, signed for this Mac only).

## Not done yet
* Real iPhone test (iOS 26), with keertan in the background and different voices.
* An App Store release (Apple Developer account).
