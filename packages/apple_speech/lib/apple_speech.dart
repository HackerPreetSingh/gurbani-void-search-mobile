import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the recognizer has heard so far ([isFinal]: Apple fixed this part), or the end
/// of the session ([isDone], after [ApplePunjabiSpeech.stop]) or an error.
class ApplePunjabiEvent {
  const ApplePunjabiEvent({
    this.text = '',
    this.isFinal = false,
    this.isDone = false,
    this.error,
    this.info = '',
    this.alternates = const [],
  });
  final String text;
  final bool isFinal;
  final bool isDone;
  final String? error;

  /// With [isDone]: audio formats used (testing).
  final String info;

  /// With [isDone]: up to 3 other whole-sentence guesses (romanized), best first.
  final List<String> alternates;
}

/// Apple's SpeechTranscriber in Punjabi (pa-IN): on-device, iOS 26 / macOS 26 and newer.
/// The text comes back romanized ("taati vaao na lagai").
///
/// Usage: [isSupported] → (model missing? [installModel]) → listen to [events] → [start] →
/// [stop] (the final text then arrives with `isDone`) or [cancel].
abstract final class ApplePunjabiSpeech {
  static const _methods = MethodChannel('gurbani/apple_speech');
  static const _events = EventChannel('gurbani/apple_speech/events');

  static bool get _isApple =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS);

  /// iOS/macOS 26+ and Apple offers Punjabi on this device.
  static Future<bool> isSupported() async {
    if (!_isApple) return false;
    try {
      return await _methods.invokeMethod<bool>('isSupported') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Whether Apple's Punjabi model is already on the device.
  static Future<bool> isModelInstalled() async {
    try {
      return await _methods.invokeMethod<bool>('isModelInstalled') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Downloads Apple's Punjabi model (once; Apple manages it, needs internet).
  static Future<void> installModel() => _methods.invokeMethod<void>('installModel');

  static Stream<ApplePunjabiEvent> get events => _events.receiveBroadcastStream().map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        return ApplePunjabiEvent(
          text: (m['text'] as String?) ?? '',
          isFinal: m['final'] == true,
          isDone: m['type'] == 'done',
          error: m['type'] == 'error' ? (m['message'] as String? ?? 'error') : null,
          info: (m['info'] as String?) ?? '',
          alternates: [for (final a in (m['alternates'] as List?) ?? const []) a as String],
        );
      });

  /// Starts the microphone and recognition (asks for microphone permission if needed).
  /// [recordTo]: also save the audio the recognizer gets as a WAV file there (testing).
  static Future<void> start({String? recordTo}) =>
      _methods.invokeMethod<void>('start', recordTo == null ? null : {'recordTo': recordTo});

  /// Stops listening; the final text arrives as an event with `isDone`.
  static Future<void> stop() => _methods.invokeMethod<void>('stop');

  /// Stops at once, without a result.
  static Future<void> cancel() => _methods.invokeMethod<void>('cancel');
}
