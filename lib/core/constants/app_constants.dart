/// Centralized constants for the Gurbani Voice Search application.
/// Modify these values to update endpoints or file paths globally.
abstract final class AppConstants {
  // --- DATABASE CONSTANTS ---
  
  /// Filenames for the separate SQLite databases.
  static const String shabadDbFile = 'shabads_offline.sqlite';
  static const String nitnemDbFile = 'nitnem_offline.sqlite';
  static const String userTrackerDbFile = 'user_tracker.sqlite';
  
  // --- DOWNLOAD HOSTS ---
  //
  // Every downloadable file (both databases, the offline voice model) is hosted
  // twice, kept in sync by tool/upload_db.sh. The app tries the first URL of
  // each list and falls back to the next if it fails.
  // The constants below are also read by tool/upload_db (do not rename them).

  /// true = GitHub Releases first, Vercel as backup. false = Vercel first.
  static const bool githubFirst = true;

  /// GitHub release that holds the files (public repo, release tag `offline-data`).
  static const String _githubReleaseBase =
      'https://github.com/HackerPreetSingh/gurbani-void-search-mobile/releases/download/offline-data';

  static const String _vercelShabadUrl = 'https://9adxmnfutozpuzyq.public.blob.vercel-storage.com/shabads_offline.sqlite';
  static const String _vercelNitnemUrl = 'https://9adxmnfutozpuzyq.public.blob.vercel-storage.com/nitnem_offline.sqlite';
  static const String _vercelVoiceModelUrl =
      'https://9adxmnfutozpuzyq.public.blob.vercel-storage.com/ggml-surt-small-v3-q8_0.bin';

  static List<String> _hosts(String github, String vercel) => githubFirst ? [github, vercel] : [vercel, github];

  /// Download URLs, in the order they are tried.
  static final List<String> shabadDownloadUrls = _hosts('$_githubReleaseBase/$shabadDbFile', _vercelShabadUrl);
  static final List<String> nitnemDownloadUrls = _hosts('$_githubReleaseBase/$nitnemDbFile', _vercelNitnemUrl);
  static final List<String> voiceModelDownloadUrls =
      _hosts('$_githubReleaseBase/$voiceModelFile', _vercelVoiceModelUrl);

  /// Predefined (occasion) Prakarans, published by tool/upload_db.sh (option 8).
  /// The app also ships a copy in assets/prakarans/.
  static const String prakaransFile = 'predefined_prakarans.json';
  static const String _vercelPrakaransUrl =
      'https://9adxmnfutozpuzyq.public.blob.vercel-storage.com/predefined_prakarans.json';
  static final List<String> prakaransDownloadUrls = _hosts('$_githubReleaseBase/$prakaransFile', _vercelPrakaransUrl);

  /// Nanakshahi calendar (SGPC Jantri), published by tool/upload_db.sh (option 10).
  /// The app also has a built-in copy (lib/features/calendar/data/calendar_builtin.g.dart).
  static const String calendarFile = 'nanakshahi_calendar.json';
  static const String _vercelCalendarUrl =
      'https://9adxmnfutozpuzyq.public.blob.vercel-storage.com/nanakshahi_calendar.json';
  static final List<String> calendarDownloadUrls = _hosts('$_githubReleaseBase/$calendarFile', _vercelCalendarUrl);

  /// db_version.json (written by tool/upload_db): size and SHA-256 of every file.
  static final List<String> manifestUrls = _hosts(
    '$_githubReleaseBase/db_version.json',
    'https://9adxmnfutozpuzyq.public.blob.vercel-storage.com/db_version.json',
  );

  // --- OFFLINE VOICE MODEL ---

  /// surt-small-v3 (Whisper small fine-tuned on Gurbani, Apache-2.0), ggml q8_0.
  static const String voiceModelFile = 'ggml-surt-small-v3-q8_0.bin';

  /// Exact size and SHA-256 of [voiceModelFile]: a download that doesn't match is
  /// discarded. tool/upload_db refuses to upload a model that differs from these.
  static const int voiceModelBytes = 264464624;
  static const String voiceModelSha256 = '31146b926c69c2ae1b70e68b3dd778c24418cf623f77dc845cf2129936884780';

  // --- API CONSTANTS ---

  /// Base URL for the BaniDB API (v2).
  static const String banidbBaseUrl = 'https://api.banidb.com/v2';

  // --- VOICE SEARCH ---

  /// Fallback switch. true = voice transcripts use the fuzzy matcher backed by the
  /// precomputed `voice_trigrams` index (see docs/flows/shabad/voice_search_matching.md).
  /// false = voice transcripts go through the old first-letter (initials) search.
  /// The initials path is also used automatically when the downloaded database
  /// has no voice index yet.
  static const bool useFuzzyVoiceSearch = true;

  /// Website voice index (built by bin/build_web_voice_index.dart), served from this
  /// public repo at a fixed commit: jsDelivr's CDN first, raw GitHub second (both
  /// allow other websites to read them; GitHub Releases does not). A new file needs
  /// a new commit here, pushed before the website is deployed.
  static const String webVoiceIndexCommit = 'c7019584b15c19b025cc719f9529b797d9fdfbe9';
  static const String _webVoiceIndexPath = 'web_data/voice_index_v1.txt.gz';
  static const String _repo = 'HackerPreetSingh/gurbani-void-search-mobile';

  /// Test option: `--dart-define=WEB_VOICE_INDEX_URL=http://localhost:8099/voice_index_v1.txt.gz`.
  static const String _webVoiceIndexTestUrl = String.fromEnvironment('WEB_VOICE_INDEX_URL');

  static List<String> get webVoiceIndexUrls => _webVoiceIndexTestUrl.isNotEmpty
      ? const [_webVoiceIndexTestUrl]
      : const [
          'https://cdn.jsdelivr.net/gh/$_repo@$webVoiceIndexCommit/$_webVoiceIndexPath',
          'https://raw.githubusercontent.com/$_repo/$webVoiceIndexCommit/$_webVoiceIndexPath',
        ];

  /// Default voice engine for users who never touched the About switch.
  /// true = offline Whisper, false = the platform recognizer (the behaviour
  /// before Whisper). Users can always switch in About; without the Whisper
  /// model on the device the platform recognizer is used anyway.
  ///
  /// iOS/macOS before 26: Whisper (Apple's classic recognizer has no Punjabi; Hindi -> Gurmukhi
  /// makes many mistakes). iOS/macOS 26+ default to Apple's on-device Punjabi recognizer
  /// instead (`applePunjabiVoiceProvider`).
  static const bool defaultToWhisperVoiceApple = true;

  /// Android: Google Punjabi (fast, very accurate) while online. With no internet,
  /// Whisper is used automatically if its model is on the phone.
  static const bool defaultToWhisperVoiceAndroid = false;

  // --- LOGGING CONSTANTS ---
  
  /// Standard prefix for all debug logs related to Gurbani data or engine.
  static const String logTag = '[GURBANI_LOG]';

  /// Virtual ID used for Sri Guru Granth Sahib Ji in the Bani tab.
  static const int sggsVirtualId = 9999999;

  /// Angs of Sri Guru Granth Sahib Ji.
  static const int sggsAngCount = 1430;

  // --- LITURGICAL CONSTANTS ---

  /// The default order of Banis by ID. 
  /// Banis not in this list will follow at the end in their original ID order.
  static const List<int> defaultBaniOrder = [
    2,   // Japji Sahib
    4,   // Jaap Sahib
    6,   // Tav Prasad Sawaiye
    9,   // Chaupai Sahib
    10,  // Anand Sahib
    3,   // Shabad Hazare
    31,  // Sukhmani Sahib
    21,  // Rehras Sahib
    24,  // Ardas
    23,  // Sohila
    22,  // Aarti
    90,  // Aasa Ki Var
    sggsVirtualId, // Sri Guru Granth Sahib Ji (inserted after Aasa Ki Var)
    104, // Basant Ki Vaar
  ];
}
