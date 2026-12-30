import 'web_speech_text.dart';

/// Not on the web: the app uses speech_to_text or Whisper.
class WebSpeechRecognizer {
  void start({
    required String lang,
    required bool continuous,
    required void Function() onAudioStart,
    required void Function(WebSpeechHeard heard) onResult,
    required void Function(String error) onError,
    required void Function() onEnd,
  }) =>
      throw UnsupportedError('Web Speech is only used on the website');

  void stop() {}

  void abort() {}
}
