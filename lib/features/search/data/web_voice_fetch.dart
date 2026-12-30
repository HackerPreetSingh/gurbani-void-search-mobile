// Downloads the website's voice index file (see WebVoiceSearch). Web builds get
// the real code (browser fetch + gzip unpacking); other builds a stub.
export 'web_voice_fetch_stub.dart' if (dart.library.js_interop) 'web_voice_fetch_web.dart';
