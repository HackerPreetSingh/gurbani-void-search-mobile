import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../constants/app_constants.dart';
import '../di/core_providers.dart';
import '../network/file_downloader.dart';

enum DownloadStatus { idle, downloading, success, error }

class DownloadState {
  final DownloadStatus status;
  final double? progress; 
  final String? errorMessage;

  DownloadState({
    required this.status,
    this.progress = 0,
    this.errorMessage,
  });

  DownloadState copyWith({
    DownloadStatus? status,
    double? progress,
    bool isIndeterminate = false,
    String? errorMessage,
  }) {
    return DownloadState(
      status: status ?? this.status,
      progress: isIndeterminate ? null : (progress ?? this.progress),
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

class DatabaseDownloadNotifier extends Notifier<DownloadState> {
  @override
  DownloadState build() {
    return DownloadState(status: DownloadStatus.idle);
  }

  Future<void> downloadDatabase() async {
    if (kIsWeb) {
       print('${AppConstants.logTag} Web platform detected. Manual download disabled.');
       return;
    }

    final methodStart = DateTime.now();
    print('${AppConstants.logTag} [$methodStart] START: downloadDatabase method');
    state = state.copyWith(status: DownloadStatus.downloading, progress: 0);

    try {
      final downloader = FileDownloader(ref.read(dioProvider));
      final shabadDb = ref.read(shabadDatabaseProvider);
      final nitnemDb = ref.read(nitnemDatabaseProvider);
      
      final docsDir = await getApplicationDocumentsDirectory();
      
      // Each file: GitHub Releases first, Vercel as backup. Downloaded to a
      // temporary file and swapped in only when complete, so a dropped
      // connection never leaves a broken database behind.
      // 1. Shabad database
      await downloader.download(
        urls: AppConstants.shabadDownloadUrls,
        savePath: p.join(docsDir.path, AppConstants.shabadDbFile),
        logLabel: 'SHABAD_DB',
        onProgress: (received, total) => _onProgress(received, total, 0.0, 0.5),
      );

      // 2. Nitnem database
      await downloader.download(
        urls: AppConstants.nitnemDownloadUrls,
        savePath: p.join(docsDir.path, AppConstants.nitnemDbFile),
        logLabel: 'NITNEM_DB',
        onProgress: (received, total) => _onProgress(received, total, 0.5, 1.0),
      );

      print('${AppConstants.logTag} [${DateTime.now()}] RELOAD_PHASE: Triggering local database reloads');
      await shabadDb.reload();
      await nitnemDb.reload();
      
      print('${AppConstants.logTag} [${DateTime.now()}] RELOAD_PHASE: Invalidating databaseStatusProvider');
      ref.invalidate(databaseStatusProvider);
      
      state = state.copyWith(status: DownloadStatus.success, progress: 1.0);
      print('${AppConstants.logTag} [${DateTime.now()}] END_TO_END_SUCCESS: All databases downloaded and ready.');
    } catch (e) {
      final methodEnd = DateTime.now();
      print('${AppConstants.logTag} [$methodEnd] END: downloadDatabase FAILED with error: $e');
      state = state.copyWith(
        status: DownloadStatus.error,
        // DownloadException gives a plain message (e.g. "No internet connection").
        errorMessage: e is DownloadException ? e.toString() : 'Download failed. Please try again.',
      );
    }
  }

  /// Deletes the downloaded Shabad and Nitnem databases to free space. User data
  /// (settings, history, Tracker, Prakarans) is in user_tracker.sqlite and is
  /// kept. The app then shows its "download the database" screen again.
  Future<void> removeDownloadedDatabases() async {
    if (kIsWeb) return;
    await ref.read(shabadDatabaseProvider).hardReset();
    await ref.read(nitnemDatabaseProvider).hardReset();
    state = DownloadState(status: DownloadStatus.idle);
    ref.invalidate(databaseStatusProvider);
  }

  /// Maps one file's progress onto its share of the overall bar.
  void _onProgress(int received, int total, double startProgress, double endProgress) {
    if (total > 0) {
      final relative = received / total;
      state = state.copyWith(progress: startProgress + relative * (endProgress - startProgress));
    } else {
      state = state.copyWith(isIndeterminate: true);
    }
  }
}

final databaseDownloadProvider =
    NotifierProvider<DatabaseDownloadNotifier, DownloadState>(() {
  return DatabaseDownloadNotifier();
});
