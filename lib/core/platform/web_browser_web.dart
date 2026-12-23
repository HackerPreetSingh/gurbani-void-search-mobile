import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

abstract final class WebBrowser {
  static String get _ua => web.window.navigator.userAgent;

  /// The browser has the Web Speech API (Chrome, Edge, Safari; not Firefox).
  static bool get hasSpeechRecognition =>
      globalContext.has('SpeechRecognition') || globalContext.has('webkitSpeechRecognition');

  /// iPhone/iPad (every browser there uses Apple's engine) or Safari on a Mac:
  /// speech goes to Apple's recognizer, which has no Punjabi (use Hindi).
  static bool get usesAppleSpeech {
    final ua = _ua;
    final ios = RegExp('iPhone|iPad|iPod').hasMatch(ua) ||
        (ua.contains('Macintosh') && web.window.navigator.maxTouchPoints > 1); // iPad "desktop" mode
    if (ios) return true;
    final macSafari = ua.contains('Macintosh') && ua.contains('Safari') && !RegExp('Chrome|Chromium|Edg/|OPR/').hasMatch(ua);
    return macSafari;
  }

  /// Opened from the iPhone Home Screen (not in Safari). Apple blocks speech
  /// recognition there.
  static bool get isIosHomeScreenApp {
    if (!usesAppleSpeech) return false;
    final standalone = web.window.navigator.getProperty<JSAny?>('standalone'.toJS);
    final iosStandalone = standalone.isA<JSBoolean>() && (standalone as JSBoolean).toDart;
    return iosStandalone || web.window.matchMedia('(display-mode: standalone)').matches;
  }
}
