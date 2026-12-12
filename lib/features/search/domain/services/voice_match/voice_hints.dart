/// Vocabulary hints for the speech recognizer (`SpeechListenOptions.contextualPhrases`).
///
/// Apple has no Punjabi model, so iOS/macOS listen in Hindi. Apple's Hindi model
/// snaps unfamiliar Gurbani words to common Hindi words (ਸਿਮਰਹੁ → "समारोह").
/// These Devanagari hints bias it towards Gurbani vocabulary. Taken from the most
/// frequent content words of `verses.transliteration_hi` plus words recognizers
/// commonly mangle. Apple recommends keeping the list to about 100 phrases.
abstract final class VoiceHints {
  static const List<String> hindiGurbani = [
    'हरि', 'हरि हरि', 'नानक', 'गुर', 'गुरु', 'गुरू', 'सतिगुर', 'सतिगुरु', 'गुरमुखि', 'मनमुखि',
    'नामु', 'नाम', 'नामि', 'प्रभ', 'प्रभु', 'सचु', 'साचा', 'सचा', 'सबदु', 'सबदि',
    'सबद', 'माइआ', 'भगति', 'सिमरि', 'सिमरहु', 'सिमरउ', 'सिमरन', 'जपि', 'जपु', 'धिआइ',
    'धिआईऐ', 'आराधि', 'गोबिंद', 'गोपाल', 'ठाकुर', 'ठाकुरु', 'वाहिगुरू', 'करतार', 'करता पुरखु', 'निरंजन',
    'निरंकार', 'पारब्रहम', 'सरणाई', 'सुआमी', 'मुरारि', 'दइआल', 'किरपा', 'नदरि', 'हुकमु', 'हुकमि',
    'हउमै', 'जीउ', 'मनु', 'मनि', 'मन', 'आपे', 'आपि', 'सोई', 'पाइआ', 'पाईऐ',
    'सुखु', 'सुख', 'गुण', 'बिनु', 'राम', 'रहाउ', 'संगि', 'संगति', 'साधसंगि', 'साधसंगति',
    'अंम्रित', 'अनंदु', 'बाणी', 'दरगह', 'भाणा', 'कीरतनु', 'घटि घटि', 'तुधु', 'तेरा', 'तेरी',
    'दासु', 'जन', 'सदा', 'सभु', 'सरब', 'तिसु', 'जिसु', 'जिनि', 'सतु', 'सति',
    'अकाल', 'अकाल पुरख', 'भगउती', 'खालसा', 'चरित्र', 'नमसत्वं', 'तव प्रसादि', 'स्री', 'महला', 'पउड़ी',
  ];
}
