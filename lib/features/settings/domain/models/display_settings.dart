import 'dart:ui' show FontWeight;

enum BaniMaryada {
  sgpc,     // SGPC / Darbar Sahib Maryada (DEFAULT)
  taksal,   // Damdami Taksal Maryada
  budhaDal, // Shiromani Panth Akali Budha Dal Maryada
  medium,   // Medium / Standard Length
}

enum PunjabiTeekaSource {
  ss, // Prof. Sahib Singh Ji (DEFAULT)
  ft, // Fareedkot Steek
  ms, // Giani Manmohan Singh
}

enum EnglishTranslationSource {
  bdb, // Standard Translation (BaniDB) (DEFAULT)
  ms,  // Sant Singh Khalsa / Manmohan Singh
}

class DisplaySettings {
  /// Gurmukhi (Punjabi) Tukk. Gurmukhi, Hindi transliteration ([showHindi]) and English
  /// transliteration ([showTransliteration]) are the "Gurbani texts": at least one stays on.
  final bool showGurmukhi;
  final bool showEnglishMeaning;
  final bool showPunjabiMeaning;
  final bool showTransliteration;
  final bool showHindi; // Hindi Transliteration
  final bool showHindiMeaning; // Hindi Meaning
  final bool showVishrams;
  final bool showLarivaar;
  final bool showJaapSahibParagraphView;
  final PunjabiTeekaSource punjabiTeekaSource;
  final EnglishTranslationSource englishTranslationSource;
  final bool showSpanish;
  final bool showUrduTransliteration;
  final double fontSizeGurmukhi;
  final double fontSizeHindi;
  final double fontSizeEnglish;
  final double fontSizeMeaning;
  final double fontSizePunjabiMeaning;
  final double fontSizeHindiMeaning;
  final BaniMaryada maryada;

  /// Gurbani text weight on reading screens (Tukks, meanings, transliteration, Ang/Raag line):
  /// false = Normal (w700), true = Bold (w900). Separate from the app's Text Weight in About.
  final bool gurbaniBold;

  /// Weight of the Gurbani reading text: w700 Normal, w900 Bold.
  FontWeight get gurbaniWeight => gurbaniBold ? FontWeight.w900 : FontWeight.w700;

  /// Weight of headings on reading screens: w800 Normal, w900 Bold.
  FontWeight get gurbaniStrongWeight => gurbaniBold ? FontWeight.w900 : FontWeight.w800;

  bool get showPunjabiTeekaSs => showPunjabiMeaning && punjabiTeekaSource == PunjabiTeekaSource.ss;
  bool get showPunjabiTeekaFt => showPunjabiMeaning && punjabiTeekaSource == PunjabiTeekaSource.ft;
  bool get showPunjabiTeekaMs => showPunjabiMeaning && punjabiTeekaSource == PunjabiTeekaSource.ms;

  bool get showEnglishBdb => showEnglishMeaning && englishTranslationSource == EnglishTranslationSource.bdb;
  bool get showEnglishMs => showEnglishMeaning && englishTranslationSource == EnglishTranslationSource.ms;

  /// How many of the three Gurbani texts (Gurmukhi, Hindi and English transliteration) are on.
  int get gurbaniTextsOn => [showGurmukhi, showHindi, showTransliteration].where((on) => on).length;

  /// Smallest text size (gear buttons and pinch).
  static const minFontSize = 12.0;

  /// Largest Gurmukhi size (gear buttons and pinch).
  static const maxFontSizeGurmukhi = 80.0;

  /// Largest size of the other texts (transliterations and meanings).
  static const maxFontSize = 60.0;

  /// Pinch to zoom: every text that is visible now gets `its size at the start of the
  /// gesture x [scale]`, kept within its own limits. A text at its limit stops; the others
  /// keep growing / shrinking. Hidden texts keep their size.
  DisplaySettings zoomedFrom(DisplaySettings start, double scale) {
    double z(double size, double max) => (size * scale).clamp(minFontSize, max);
    final englishShared = showTransliteration || showUrduTransliteration;
    final meaningShared = showEnglishMeaning || showSpanish;
    return copyWith(
      fontSizeGurmukhi: showGurmukhi ? z(start.fontSizeGurmukhi, maxFontSizeGurmukhi) : null,
      fontSizeHindi: showHindi ? z(start.fontSizeHindi, maxFontSize) : null,
      fontSizeEnglish: englishShared ? z(start.fontSizeEnglish, maxFontSize) : null,
      fontSizePunjabiMeaning: showPunjabiMeaning ? z(start.fontSizePunjabiMeaning, maxFontSize) : null,
      fontSizeMeaning: meaningShared ? z(start.fontSizeMeaning, maxFontSize) : null,
      fontSizeHindiMeaning: showHindiMeaning ? z(start.fontSizeHindiMeaning, maxFontSize) : null,
    );
  }

  const DisplaySettings({
    this.showGurmukhi = true,
    required this.showEnglishMeaning,
    required this.showPunjabiMeaning,
    required this.showTransliteration,
    required this.showHindi,
    required this.showHindiMeaning,
    required this.showVishrams,
    required this.showLarivaar,
    this.showJaapSahibParagraphView = true,
    this.punjabiTeekaSource = PunjabiTeekaSource.ss,
    this.englishTranslationSource = EnglishTranslationSource.bdb,
    this.showSpanish = false,
    this.showUrduTransliteration = false,
    required this.fontSizeGurmukhi,
    required this.fontSizeHindi,
    required this.fontSizeEnglish,
    required this.fontSizeMeaning,
    required this.fontSizePunjabiMeaning,
    required this.fontSizeHindiMeaning,
    this.maryada = BaniMaryada.sgpc,
    this.gurbaniBold = false,
  });

  factory DisplaySettings.defaults() {
    return const DisplaySettings(
      showGurmukhi: true,
      showEnglishMeaning: false,
      showPunjabiMeaning: true,
      showTransliteration: false,
      showHindi: false,
      showHindiMeaning: false,
      showVishrams: true,
      showLarivaar: false,
      showJaapSahibParagraphView: true,
      punjabiTeekaSource: PunjabiTeekaSource.ss,
      englishTranslationSource: EnglishTranslationSource.bdb,
      showSpanish: false,
      showUrduTransliteration: false,
      fontSizeGurmukhi: 30,
      fontSizeHindi: 22,
      fontSizeEnglish: 18,
      fontSizeMeaning: 18,
      fontSizePunjabiMeaning: 22,
      fontSizeHindiMeaning: 22,
      maryada: BaniMaryada.sgpc,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'showGurmukhi': showGurmukhi,
      'showEnglishMeaning': showEnglishMeaning,
      'showPunjabiMeaning': showPunjabiMeaning,
      'showTransliteration': showTransliteration,
      'showHindi': showHindi,
      'showHindiMeaning': showHindiMeaning,
      'showVishrams': showVishrams,
      'showLarivaar': showLarivaar,
      'showJaapSahibParagraphView': showJaapSahibParagraphView,
      'punjabiTeekaSource': punjabiTeekaSource.name,
      'englishTranslationSource': englishTranslationSource.name,
      'showSpanish': showSpanish,
      'showUrduTransliteration': showUrduTransliteration,
      'fontSizeGurmukhi': fontSizeGurmukhi,
      'fontSizeHindi': fontSizeHindi,
      'fontSizeEnglish': fontSizeEnglish,
      'fontSizeMeaning': fontSizeMeaning,
      'fontSizePunjabiMeaning': fontSizePunjabiMeaning,
      'fontSizeHindiMeaning': fontSizeHindiMeaning,
      'maryada': maryada.name,
      'gurbaniBold': gurbaniBold,
    };
  }

  factory DisplaySettings.fromJson(Map<String, dynamic> json) {
    final d = DisplaySettings.defaults();
    final maryadaStr = json['maryada'] as String?;
    final maryadaVal = BaniMaryada.values.firstWhere(
      (m) => m.name == maryadaStr,
      orElse: () => BaniMaryada.sgpc,
    );

    final paSourceStr = json['punjabiTeekaSource'] as String?;
    final paSourceVal = PunjabiTeekaSource.values.firstWhere(
      (p) => p.name == paSourceStr,
      orElse: () => PunjabiTeekaSource.ss,
    );

    final enSourceStr = json['englishTranslationSource'] as String?;
    final enSourceVal = EnglishTranslationSource.values.firstWhere(
      (e) => e.name == enSourceStr,
      orElse: () => EnglishTranslationSource.bdb,
    );

    final loaded = DisplaySettings(
      showGurmukhi: json['showGurmukhi'] ?? d.showGurmukhi,
      showEnglishMeaning: json['showEnglishMeaning'] ?? d.showEnglishMeaning,
      showPunjabiMeaning: json['showPunjabiMeaning'] ?? d.showPunjabiMeaning,
      showTransliteration: json['showTransliteration'] ?? d.showTransliteration,
      showHindi: json['showHindi'] ?? d.showHindi,
      showHindiMeaning: json['showHindiMeaning'] ?? d.showHindiMeaning,
      showVishrams: json['showVishrams'] ?? d.showVishrams,
      showLarivaar: json['showLarivaar'] ?? d.showLarivaar,
      showJaapSahibParagraphView: json['showJaapSahibParagraphView'] ?? d.showJaapSahibParagraphView,
      punjabiTeekaSource: paSourceVal,
      englishTranslationSource: enSourceVal,
      showSpanish: json['showSpanish'] ?? d.showSpanish,
      showUrduTransliteration: json['showUrduTransliteration'] ?? d.showUrduTransliteration,
      fontSizeGurmukhi: (json['fontSizeGurmukhi'] as num?)?.toDouble() ?? d.fontSizeGurmukhi,
      fontSizeHindi: (json['fontSizeHindi'] as num?)?.toDouble() ?? d.fontSizeHindi,
      fontSizeEnglish: (json['fontSizeEnglish'] as num?)?.toDouble() ?? d.fontSizeEnglish,
      fontSizeMeaning: (json['fontSizeMeaning'] as num?)?.toDouble() ?? d.fontSizeMeaning,
      fontSizePunjabiMeaning: (json['fontSizePunjabiMeaning'] as num?)?.toDouble() ?? d.fontSizePunjabiMeaning,
      fontSizeHindiMeaning: (json['fontSizeHindiMeaning'] as num?)?.toDouble() ?? d.fontSizeHindiMeaning,
      maryada: maryadaVal,
      gurbaniBold: json['gurbaniBold'] == true,
    );
    // Never all three Gurbani texts off (e.g. a damaged save): show Gurmukhi again.
    return loaded.gurbaniTextsOn == 0 ? loaded.copyWith(showGurmukhi: true) : loaded;
  }

  DisplaySettings copyWith({
    bool? showGurmukhi,
    bool? showEnglishMeaning,
    bool? showPunjabiMeaning,
    bool? showTransliteration,
    bool? showHindi,
    bool? showHindiMeaning,
    bool? showVishrams,
    bool? showLarivaar,
    bool? showJaapSahibParagraphView,
    PunjabiTeekaSource? punjabiTeekaSource,
    EnglishTranslationSource? englishTranslationSource,
    bool? showSpanish,
    bool? showUrduTransliteration,
    double? fontSizeGurmukhi,
    double? fontSizeHindi,
    double? fontSizeEnglish,
    double? fontSizeMeaning,
    double? fontSizePunjabiMeaning,
    double? fontSizeHindiMeaning,
    BaniMaryada? maryada,
    bool? gurbaniBold,
  }) {
    return DisplaySettings(
      showGurmukhi: showGurmukhi ?? this.showGurmukhi,
      showEnglishMeaning: showEnglishMeaning ?? this.showEnglishMeaning,
      showPunjabiMeaning: showPunjabiMeaning ?? this.showPunjabiMeaning,
      showTransliteration: showTransliteration ?? this.showTransliteration,
      showHindi: showHindi ?? this.showHindi,
      showHindiMeaning: showHindiMeaning ?? this.showHindiMeaning,
      showVishrams: showVishrams ?? this.showVishrams,
      showLarivaar: showLarivaar ?? this.showLarivaar,
      showJaapSahibParagraphView: showJaapSahibParagraphView ?? this.showJaapSahibParagraphView,
      punjabiTeekaSource: punjabiTeekaSource ?? this.punjabiTeekaSource,
      englishTranslationSource: englishTranslationSource ?? this.englishTranslationSource,
      showSpanish: showSpanish ?? this.showSpanish,
      showUrduTransliteration: showUrduTransliteration ?? this.showUrduTransliteration,
      fontSizeGurmukhi: fontSizeGurmukhi ?? this.fontSizeGurmukhi,
      fontSizeHindi: fontSizeHindi ?? this.fontSizeHindi,
      fontSizeEnglish: fontSizeEnglish ?? this.fontSizeEnglish,
      fontSizeMeaning: fontSizeMeaning ?? this.fontSizeMeaning,
      fontSizePunjabiMeaning: fontSizePunjabiMeaning ?? this.fontSizePunjabiMeaning,
      fontSizeHindiMeaning: fontSizeHindiMeaning ?? this.fontSizeHindiMeaning,
      maryada: maryada ?? this.maryada,
      gurbaniBold: gurbaniBold ?? this.gurbaniBold,
    );
  }
}
