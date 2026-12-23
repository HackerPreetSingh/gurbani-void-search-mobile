import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/core_providers.dart';
import '../../../../core/network/file_downloader.dart';
import '../../../settings/presentation/voice_engine_notifier.dart';

enum VoiceModelDownloadStatus { idle, downloading, failed }

class VoiceModelDownloadState {
  const VoiceModelDownloadState({
    this.status = VoiceModelDownloadStatus.idle,
    this.received = 0,
    this.total = AppConstants.voiceModelBytes,
    this.message,
  });

  final VoiceModelDownloadStatus status;
  final int received;
  final int total;

  /// User-facing note for the last attempt (error, or "paused").
  final String? message;

  bool get isDownloading => status == VoiceModelDownloadStatus.downloading;
  double get progress => total > 0 ? (received / total).clamp(0.0, 1.0) : 0;
}

/// Downloads the offline voice (Whisper) model once: GitHub Releases first,
/// Vercel as backup, checked against [AppConstants.voiceModelSha256].
/// An interrupted download continues where it stopped next time.
class VoiceModelDownloadNotifier extends Notifier<VoiceModelDownloadState> {
  CancelToken? _cancel;

  /// Started from the About switch: turn offline voice search on once the
  /// download is complete (kept across pause / continue).
  bool _turnOnWhenDone = false;

  @override
  VoiceModelDownloadState build() {
    ref.onDispose(() => _cancel?.cancel());
    return const VoiceModelDownloadState();
  }

  /// true when the model is on the device afterwards. [turnOnWhenDone]: switch
  /// offline voice search on when it is complete (null = keep the earlier wish).
  Future<bool> download({bool? turnOnWhenDone}) async {
    if (state.isDownloading) return false;
    if (turnOnWhenDone != null) _turnOnWhenDone = turnOnWhenDone;
    final cancel = _cancel = CancelToken();
    state = const VoiceModelDownloadState(status: VoiceModelDownloadStatus.downloading);
    // Keep the screen on so the phone doesn't sleep and pause the download.
    WakelockPlus.enable().ignore();
    var lastPercent = -1;
    try {
      final service = ref.read(whisperSpeechServiceProvider);
      await FileDownloader(ref.read(dioProvider)).download(
        urls: AppConstants.voiceModelDownloadUrls,
        savePath: await service.modelFilePath(),
        logLabel: 'VOICE_MODEL',
        expectedBytes: AppConstants.voiceModelBytes,
        expectedSha256: AppConstants.voiceModelSha256,
        resumable: true,
        cancelToken: cancel,
        onProgress: (received, total) {
          final t = total > 0 ? total : AppConstants.voiceModelBytes;
          final percent = received * 100 ~/ t;
          if (percent == lastPercent) return; // repaint once per percent
          lastPercent = percent;
          state = VoiceModelDownloadState(
            status: VoiceModelDownloadStatus.downloading,
            received: received,
            total: t,
          );
        },
      );
      state = const VoiceModelDownloadState();
      ref.invalidate(whisperModelReadyProvider);
      if (_turnOnWhenDone) {
        _turnOnWhenDone = false;
        await ref.read(voiceEngineProvider.notifier).setEngine(VoiceEngine.whisper);
      }
      return true;
    } on DioException catch (e) {
      state = VoiceModelDownloadState(
        status: CancelToken.isCancel(e) ? VoiceModelDownloadStatus.idle : VoiceModelDownloadStatus.failed,
        message: CancelToken.isCancel(e)
            ? 'Download paused. It will continue from here next time.'
            : 'Download failed. Please check your internet and try again.',
      );
      return false;
    } catch (e) {
      debugPrint('${AppConstants.logTag} VOICE_MODEL: $e');
      state = VoiceModelDownloadState(
        status: VoiceModelDownloadStatus.failed,
        message: e is DownloadException ? e.toString() : 'Download failed. Please check your internet and try again.',
      );
      return false;
    } finally {
      _cancel = null;
      WakelockPlus.disable().ignore();
    }
  }

  void cancel() => _cancel?.cancel();

  Future<void> deleteModel() async {
    cancel();
    _turnOnWhenDone = false;
    await ref.read(whisperSpeechServiceProvider).deleteModel();
    state = const VoiceModelDownloadState();
    ref.invalidate(whisperModelReadyProvider);
  }
}

/// What the About page's Offline Voice Search switch does when tapped.
enum VoiceSwitchAction {
  turnOff,
  turnOn,

  /// Downloading now: the switch turns on by itself when done.
  alreadyDownloading,

  /// Paused or failed earlier: continue without asking again.
  continueDownload,

  /// Not downloaded: Beta warning first, then download; on when done.
  askThenDownload,
}

VoiceSwitchAction voiceSwitchAction({
  required bool on,
  required bool modelReady,
  required VoiceModelDownloadState download,
}) {
  if (!on) return VoiceSwitchAction.turnOff;
  if (modelReady) return VoiceSwitchAction.turnOn;
  if (download.isDownloading) return VoiceSwitchAction.alreadyDownloading;
  if (download.message != null) return VoiceSwitchAction.continueDownload;
  return VoiceSwitchAction.askThenDownload;
}

final voiceModelDownloadProvider =
    NotifierProvider<VoiceModelDownloadNotifier, VoiceModelDownloadState>(VoiceModelDownloadNotifier.new);
