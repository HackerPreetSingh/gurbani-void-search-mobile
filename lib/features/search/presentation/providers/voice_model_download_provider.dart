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

  @override
  VoiceModelDownloadState build() {
    ref.onDispose(() => _cancel?.cancel());
    return const VoiceModelDownloadState();
  }

  /// true when the model is on the device afterwards.
  Future<bool> download() async {
    if (state.isDownloading) return false;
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
    await ref.read(whisperSpeechServiceProvider).deleteModel();
    state = const VoiceModelDownloadState();
    ref.invalidate(whisperModelReadyProvider);
  }
}

final voiceModelDownloadProvider =
    NotifierProvider<VoiceModelDownloadNotifier, VoiceModelDownloadState>(VoiceModelDownloadNotifier.new);
