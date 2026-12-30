// The website's own Web Speech API code (instead of speech_to_text's web plugin,
// which always listens in continuous mode, never reports a final result and asks
// for one guess only). Web builds get the real code; other builds a stub.
export 'web_speech_recognizer_stub.dart' if (dart.library.js_interop) 'web_speech_recognizer_web.dart';
export 'web_speech_text.dart';
