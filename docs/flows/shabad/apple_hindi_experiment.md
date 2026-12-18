# Experiment: Apple voice search (branch `exp/apple-hindi`, 2026-12-18)

Goal (handover 2026-12-15): make Apple (iOS/macOS) online voice search accurate enough to
maybe drop offline Whisper. Today the app uses the classic `SFSpeechRecognizer` in **hi-IN**
(Apple has no Punjabi there), converts Devanagari → Gurmukhi
(`devanagari_to_gurmukhi.dart`) and matches. Apple's Hindi model often hears *different
words*, which no conversion can repair.

## Finding: Apple's new SpeechTranscriber supports Punjabi
`tool/apple_speech/locales.swift` on this Mac (macOS 26+ SDK):
- `SFSpeechRecognizer` (classic): en-IN, hi-IN, hi-IN-translit. **No Punjabi.**
- `SpeechTranscriber` (SpeechAnalyzer framework, **iOS 26 / macOS 26+**): en-IN, hi-IN,
  **pa-IN**, ur-IN. **On-device** (model downloaded once by `AssetInventory`; no audio sent
  to Apple), no speech-recognition permission prompt needed for file input.
- pa-IN and hi-IN gave identical output: one Indic model that writes **romanized** text
  (e.g. "balehari kudrat vaseya tera ant na jayi").

## Result on the 11 test clips (`~/whisper_poc/audio`, clean recordings)
`tool/apple_speech/transcribe.swift pa-IN ../audio/*.wav` → romanized text →
`RomanToGurmukhi.convert` (new, `lib/features/search/domain/services/roman_to_gurmukhi.dart`)
→ the app's unchanged voice matcher (`dart run bin/check_voice_index.dart --apple`):

| | #1 | top 5 |
|---|---|---|
| Apple SpeechTranscriber pa-IN + RomanToGurmukhi | **10/10** | 10/10 |
| (existing mixed Google/Apple-Hindi cases, unchanged) | 20/23 | 23/23 |

One clip ("charan sharan gur ek painda…", Bhai Gurdas Ji's Kabit Savaiye) is not in the
database, so it can't be matched by any recognizer. The classic hi-IN baseline could not be
re-run from a command-line tool (macOS blocks the permission request); earlier Mac tests
showed it often mishears words (e.g. "सांस सांस समारोह गोविंद" for ਸਾਸਿ ਸਾਸਿ ਸਿਮਰਹੁ ਗੋਬਿੰਦ).

## What it would take in the app (not done; needs the user's OK)
1. Small native plugin (Swift, iOS 26+/macOS 26+): `SpeechAnalyzer` + `SpeechTranscriber`
   (pa-IN) fed from `AVAudioEngine`, model install via `AssetInventory` (one-time download,
   show progress), results back over a MethodChannel/EventChannel.
2. Voice search on Apple: use it when available; romanized result →
   `RomanToGurmukhi` → existing matcher. Older iOS/macOS keep today's hi-IN path.
3. Test on iPhone with real sangat recordings (keertan background, different voices).
If it holds up, offline Whisper could be dropped on Apple devices (Android keeps Google
Punjabi online + Whisper).
