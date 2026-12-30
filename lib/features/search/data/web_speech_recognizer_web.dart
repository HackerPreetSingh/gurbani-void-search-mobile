import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'web_speech_text.dart';

/// One browser speech session at a time (Chrome/Edge: `SpeechRecognition`,
/// Safari: `webkitSpeechRecognition`). A new recognizer object per session: Safari
/// is more reliable that way, and late events of an old session can't leak in.
class WebSpeechRecognizer {
  web.SpeechRecognition? _rec;

  /// [continuous]: keep listening through pauses until [stop] (Chrome). Safari
  /// is unreliable in continuous mode, so there it ends at the first pause.
  void start({
    required String lang,
    required bool continuous,
    required void Function() onAudioStart,
    required void Function(WebSpeechHeard heard) onResult,
    required void Function(String error) onError,
    required void Function() onEnd,
  }) {
    abort();
    final ctor = (globalContext['SpeechRecognition'] ?? globalContext['webkitSpeechRecognition']) as JSFunction?;
    if (ctor == null) throw UnsupportedError('No Web Speech API');
    final rec = _rec = ctor.callAsConstructor<web.SpeechRecognition>();
    rec
      ..lang = lang
      ..continuous = continuous
      ..interimResults = true
      ..maxAlternatives = 3;
    bool current() => identical(_rec, rec);
    rec.onaudiostart = ((web.Event _) {
      if (current()) onAudioStart();
    }).toJS;
    rec.onresult = ((web.SpeechRecognitionEvent event) {
      if (!current()) return;
      final list = event.results;
      onResult(WebSpeechText.combine([
        for (var i = 0; i < list.length; i++)
          (
            isFinal: list.item(i).isFinal,
            guesses: [for (var k = 0; k < list.item(i).length; k++) list.item(i).item(k).transcript],
          ),
      ]));
    }).toJS;
    rec.onerror = ((web.SpeechRecognitionErrorEvent event) {
      if (current()) onError(event.error);
    }).toJS;
    rec.onend = ((web.Event _) {
      if (!current()) return;
      _rec = null;
      onEnd();
    }).toJS;
    rec.start();
  }

  /// Stop listening; the browser still sends what it heard, then ends.
  void stop() => _rec?.stop();

  /// Stop at once; nothing more is reported.
  void abort() {
    final rec = _rec;
    _rec = null;
    rec?.abort();
  }
}
