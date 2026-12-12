import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Offline speech-recognition model state for one language (Android only).
class OfflineSpeechStatus {
  const OfflineSpeechStatus({this.onDeviceAvailable = false, this.supported, this.installed, this.pending});

  /// The phone has Google's on-device recognizer at all (Android 12+).
  final bool onDeviceAvailable;

  /// null = unknown (Android 12, or the check failed).
  final bool? supported;
  final bool? installed;
  final bool? pending;

  static const unknown = OfflineSpeechStatus();
}

/// Wraps the "gurbani/offline_speech" channel in MainActivity.kt.
/// Used so voice search can work without internet when the offline Punjabi
/// model is installed, and can guide the user to download it when it is not.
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

  Future<OfflineSpeechStatus> status(String language) async {
    if (!isSupportedPlatform) return OfflineSpeechStatus.unknown;
    try {
      final m = await _channel.invokeMapMethod<String, dynamic>('status', {'language': language});
      debugPrint('[GURBANI_LOG] OFFLINE_SPEECH status($language): $m');
      if (m == null) return OfflineSpeechStatus.unknown;
      final hasAnswer = m['error'] == null;
      return OfflineSpeechStatus(
        onDeviceAvailable: m['onDeviceAvailable'] == true,
        supported: hasAnswer ? m['supported'] as bool? : null,
        installed: hasAnswer ? m['installed'] as bool? : null,
        pending: hasAnswer ? m['pending'] as bool? : null,
      );
    } catch (e) {
      debugPrint('[GURBANI_LOG] OFFLINE_SPEECH status failed: $e');
      return OfflineSpeechStatus.unknown;
    }
  }

  /// Asks Google's on-device recognizer to download [language] (Android 13+).
  Future<bool> download(String language) async {
    if (!isSupportedPlatform) return false;
    try {
      final started = await _channel.invokeMethod<bool>('download', {'language': language}) ?? false;
      debugPrint('[GURBANI_LOG] OFFLINE_SPEECH download($language) started=$started');
      return started;
    } catch (_) {
      return false;
    }
  }
}
