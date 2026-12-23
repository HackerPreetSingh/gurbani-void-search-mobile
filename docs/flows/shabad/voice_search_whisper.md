# Offline voice search with Whisper

Branch: `feature/whisper-voice` (trial build for testers; `main` keeps the
Google / Apple recognizers only).

## What it does

Android, iOS, macOS: tap the mic → **Listening…** → recording stops by itself
~1.5 s after you stop speaking (or tap the mic again; 15 s max; gives up after
7 s with no speech) → **Recognising… (offline)** → the Gurmukhi text goes
through the same fuzzy voice search as before
([voice_search_matching.md](voice_search_matching.md)).

No live text while speaking: Whisper transcribes the finished recording.

Web (and Windows/Linux) are unchanged: browser / platform speech recognizer.

## Engine switch and fallbacks

| Where | What |
|---|---|
| About → **Offline Voice Search** | User switch: on = Whisper, off = Google (Android) / Apple Hindi→Gurmukhi (iOS, macOS). Stored in `app_metadata` key `voice_engine`. |
| `AppConstants.defaultToWhisperVoiceApple` / `…Android` | Default for users who never touched the switch: iPhone/Mac **on** (Apple has no Punjabi), Android **off** (Google is fast and very accurate online). Set both `false` = old behaviour for everyone. |
| Android, switch off, no internet | Whisper is used automatically (Google has no offline Punjabi), if the model is on the phone. |
| Model missing | Whisper chosen but no model file → the platform recognizer is used automatically (one-time hint). |
| Whole feature | Don't merge the branch: `main` is the original app. |

## Pieces

| File | Role |
|---|---|
| `lib/features/search/data/whisper_speech_service_io.dart` | Recording (`record`, 16 kHz mono WAV), model paths, transcription (`whisper_ggml`), warm-up |
| `lib/features/search/data/whisper_speech_service_stub.dart` | Web stand-in (no `dart:ffi` on the web): reports Whisper as unavailable. `whisper_speech_service.dart` picks one of the two |
| `lib/features/settings/presentation/voice_engine_notifier.dart` | `VoiceEngine` setting, shared service provider, `whisperModelReadyProvider` |
| `lib/features/search/presentation/providers/voice_search_provider.dart` | Session flow: engine choice, silence detection, `transcribing` state, search |
| `lib/features/search/presentation/widgets/voice_search_button.dart` | Mic spinner + "Recognising…" banner |
| `lib/features/about/presentation/about_page.dart` | The switch |
| `assets/models/ggml-silero-v5.1.2.bin` | Silero VAD (0.9 MB, MIT): trims silence before decoding |

## Model

- **surt-small-v3** — Whisper small fine-tuned on Gurbani (Apache-2.0), converted
  to ggml and quantized **q8_0** (264 MB). Outputs Gurbani spelling.
- Location: `<app documents>/voice_models/ggml-surt-small-v3-q8_0.bin`
  (Android `app_flutter/`, macOS sandbox `Documents/`).
- **Download** (one time): from the mic message ("Download") or About →
  Offline Voice Search → Download. GitHub Releases first, Vercel as backup
  (`AppConstants.voiceModelDownloadUrls`), saved as `.part`, checked against
  `voiceModelBytes` + `voiceModelSha256`, then swapped in. Pause = continue
  later from the same point. About also has Delete (frees 264 MB).
  Code: `lib/core/network/file_downloader.dart`,
  `voice_model_download_provider.dart`.
- **Hosting**: `tool/upload_db.sh` → "Offline voice model" uploads
  `assets/voice_model/` (git-ignored) to both hosts.
- Kept in memory after first use (`keepModelLoaded`) and pre-loaded when the
  Search screen opens (a silent clip: VAD finds no speech, so only the load runs).

## Decoding settings (and why)

| Setting | Value | Why |
|---|---|---|
| language | `pa` | Punjabi / Gurmukhi output |
| threads | 4 (phones), ≤ 8 (Mac) | All 8 cores on a Galaxy A37 were slower and jumpy (slow cores hold the fast ones back) |
| noFallback | false | With fallback off, live-mic audio produced invented / repeated phrases ("ਪ੍ਰੀਤਮ ਅਰਦਾਸ ਪ੍ਰੀਤਮ ਅਰਦਾਸ…"). Costs time only on hard clips |
| VAD | Silero, 100 ms padding | Silence otherwise makes Whisper invent words |
| suppressNonSpeechTokens | true | No `[music]` / `[BLANK_AUDIO]` in the transcript |
| initialPrompt | `ਵਾਹਿਗੁਰੂ` | Fixes the missing last word (below) |

### The missing last word (surt-small-v3 quirk)

The model wants to emit the **last** word first ("ਜਾਈ ਬਲਿਹਾਰੀ … ਅੰਤੁ ਨ"). In
the plugin's (timestamp) decoding a junk `!` takes that first slot instead, so
the last word is simply lost ("!ਬਲਿਹਾਰੀ … ਅੰਤੁ ਨ"). A one-word prompt
(`ਵਾਹਿਗੁਰੂ`) restores normal order. whisper-cli, app settings (VAD, -sns),
11 recordings: last word restored in 6, already complete in 2, still missing in
3 (…ਹੈ, ਪਿਆਰੇ, ਲਾਏ), none worse. It also removed a hallucinated leading
"ਵਾਹਿਗੁਰੂ" in one clip. Ranking is unaffected by order: the fuzzy matcher
aligns the whole transcript.
| Recording | 16 kHz mono WAV, auto-gain **off**, noise suppression off | Auto-gain lifts room noise in pauses, which Whisper turns into words |

End of speech: the mic level (dBFS, every 100 ms) is compared with the room's
background level measured during the session: speech = 15 dB above it, quiet =
within 8 dB. 1.5 s of quiet after speech ends the recording.

Transcript cleanup (`sanitizeTranscript`) drops punctuation (Whisper often adds a
leading `!`) and any word starting with a vowel sign (a broken first character).

## Measured (POC, 11 recordings, q8)

| Device | #1 | Top 5 | Time per search |
|---|---|---|---|
| MacBook (M4) | 9/11 | 11/11 | ~1.4 s |
| Galaxy A37 | 9/11 | 11/11 | ~10 s typical (6–25 s) |

Android speed tuning (fast ARM dot-product build, smaller audio window) is
milestone 3 if testers find it too slow.
