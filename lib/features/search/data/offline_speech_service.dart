import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Wraps the "gurbani/offline_speech" channel in MainActivity.kt (Android).
///
/// Only "is there internet?": Google's recognizer needs it for Punjabi (it has
/// no offline Punjabi), so without internet voice search uses offline Whisper.
class OfflineSpeechService {
  static const _channel = MethodChannel('gurbani/offline_speech');

  bool get isSupportedPlatform => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// null = unknown (not Android / channel failure).
  Future<bool?> isOnline() async {
    if (!isSupportedPlatform) return null;
    try {
      final online = await _channel.invokeMethod<bool>('isOnline');
      debugPrint('[GURBANI_LOG] OFFLINE_SPEECH isOnline=$online');
      return online;
    } catch (e) {
      debugPrint('[GURBANI_LOG] OFFLINE_SPEECH isOnline failed: $e');
      return null;
    }
  }
}
