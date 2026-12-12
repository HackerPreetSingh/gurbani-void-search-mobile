# Offline Voice Search Feature: Overview & Requirements

This document outlines the complete feature overview and technical requirements for the offline-first **Voice Search** capability in **Gurbani Sagar**.

---

## 1. Feature Overview: What We Want to Achieve

### **The User Goal**
As a user of Gurbani Sagar, I want to be able to tap a microphone button 🎙️ directly on the Shabad search bar, speak a Gurbani Tukk or keyword phrase (in Punjabi or English transliteration), and have the app instantly listen, transcribe my voice, and display the matching Shabads on screen without requiring manual typing.

### **Key Experience Goals**
* **Instant Activation**: Tapping the mic button immediately opens audio recording with a clear visual listening indicator.
* **Seamless Search Integration**: Spoken voice input flows directly into the search bar, automatically triggering the local SQLite search engine.
* **Fuzzy & Substring Matching**: Leveraging the database's pre-existing English `transliteration` column (`"maangau raam te ik daan ||"`), the search engine tolerates slight pronunciation variations or minor spelling differences so users easily find what they recite.
* **Clean Offline Execution**: Runs entirely on-device using native Speech-to-Text without relying on heavy external cloud AI servers.

---

## 2. Technical Requirements

### **2.1 UI & Permissions Layer**
* **Microphone Button**: A persistent, accessible `IconButton` (mic icon) placed inside the Shabad search bar container in `SearchScreen`.
* **Visual Feedback**: Active listening indicator (pulsing animation or loading banner: *"Listening... Speak a Gurbani Tukk"*).
* **Platform Permissions**:
  * **Android**: Declare `<uses-permission android:name="android.permission.RECORD_AUDIO"/>` and `<queries><intent><action android:name="android.speech.RecognitionService"/></intent></queries>` in `AndroidManifest.xml`.
  * **iOS**: Declare `NSSpeechRecognitionUsageDescription` and `NSMicrophoneUsageDescription` in `Info.plist`.

### **2.2 Speech-to-Text & Search Engine Wiring**
* **Speech Recognition Engine**: Integrate `speech_to_text` to capture raw audio stream and transcribe it into text.
* **Query Binding**: Bind recognized text output directly to `searchQueryProvider`.
* **Database Transliteration Lookup**: Route search queries against the pre-indexed `transliteration` column in `shabads_offline.sqlite` using high-speed substring/fuzzy matching to return matched Shabads in < 20ms.

---

## 3. Implementation Notes (as built)

### **3.1 Deviation: initials matching instead of `transliteration` matching**
* `transliteration` is **not indexed** (only `initials_pa`, `initials_en`, `shabad_id`), and `LIKE '%…%'` cannot use a B-tree index anyway (~4x slower than an initials scan).
* BaniDB spelling (`maa(n)gau raam te ik dhaan`) never matches what a speech recognizer writes (`mangu ram te ik daan`), so text matching fails even when the words are right.
* **First letters are stable** across spellings. Voice transcripts therefore reuse the existing indexed initials pipeline:
  * Gurmukhi transcript `ਮਾਂਗਉ ਰਾਮ ਤੇ ਇਕੁ ਦਾਨੁ` → `extractPunjabiInitials` → `ਮਰਤੲਦ` → `initials_pa`.
  * English transcript `maangau raam te ik daan` → `GurmukhiProcessor.romanPhraseInitials` → `mrtid` → `initials_en` (+ phonetic variations).
  * Typed initials (`kkdpen`, `kkdp en`) are unaffected: a Roman phrase needs ≥ 2 words that each contain a vowel.
  * Multi-word Gurmukhi now uses `generateFirstLetterStr` (per-word) for the `first_letter_str` fallback.

### **3.2 Files**
* `lib/features/search/presentation/providers/voice_search_provider.dart`: `VoiceSearchNotifier` (speech_to_text session, locale selection, error mapping, writes to `searchQueryProvider`).
* `lib/features/search/presentation/widgets/voice_search_button.dart`: `VoiceSearchButton` (pulsing mic in the search bar) and `VoiceListeningBanner` (live transcript).
* `lib/features/search/data/sqlite_punjabi_search_repository.dart`: phrase-aware query routing.
* Permissions: `AndroidManifest.xml` (`RECORD_AUDIO`, optional microphone feature, `RecognitionService` query), iOS + macOS `Info.plist`, macOS `audio-input` entitlement.

### **3.3 Language & offline behaviour**
* Recognition language follows the active keyboard: **Punjabi → `pa-IN`**, **English → `en-IN`** (falls back to the system locale).
* The platform recognizer decides on-device vs network. On Android it runs fully offline once the **Punjabi offline speech pack** is installed (Google app / Speech Services → Offline speech recognition). Without that pack it needs internet; the app shows a SnackBar hint. iOS on-device support for Punjabi depends on the iOS version.
