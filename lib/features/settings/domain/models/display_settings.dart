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

  const DisplaySettings({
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

    return DisplaySettings(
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
  }

  DisplaySettings copyWith({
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
