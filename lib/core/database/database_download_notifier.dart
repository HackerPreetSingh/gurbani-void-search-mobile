import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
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

/// Downloads the Shabad and Nitnem databases. Robust against a bad connection
/// and against leaving the app mid-download (Android may freeze an app in the
/// background, which stalls its connection):
/// * a failed attempt is retried by itself ([_maxAttempts]), continuing where it stopped;
/// * coming back to the app restarts a stalled download, or one that failed
///   while the app was in the background.
class DatabaseDownloadNotifier extends Notifier<DownloadState> {
  static const _maxAttempts = 3;

  CancelToken? _cancel; // the running attempt, null between attempts
  bool _restartRequested = false;
  bool _fileTransfer = false; // a file download is running (the cancel token can stop it)
  bool _inBackground = false;
  bool _failedInBackground = false;
  DateTime _lastProgressAt = DateTime.now();
  Map<String, dynamic>? _files; // db_version.json `files`, kept for retries
  final _doneThisRun = <String>{}; // files already finished in this download

  @override
  DownloadState build() {
    if (!kIsWeb) {
      final lifecycle = AppLifecycleListener(
        onPause: () => _inBackground = true,
        onResume: _onResume,
      );
      ref.onDispose(lifecycle.dispose);
    }
    return DownloadState(status: DownloadStatus.idle);
  }

  void _onResume() {
    _inBackground = false;
    if (state.status == DownloadStatus.downloading) {
      final stalled = DateTime.now().difference(_lastProgressAt) > const Duration(seconds: 8);
      // Only during a file transfer: the manifest fetch and the reload can't be cancelled.
      if (stalled && _cancel != null && _fileTransfer) {
        print('${AppConstants.logTag} DOWNLOAD: stalled while in background, restarting');
        _restartRequested = true;
        _cancel!.cancel('stalled');
      }
    } else if (state.status == DownloadStatus.error && _failedInBackground) {
      print('${AppConstants.logTag} DOWNLOAD: failed while in background, retrying');
      downloadDatabase();
    }
  }

  Future<void> downloadDatabase() async {
    if (kIsWeb) {
       print('${AppConstants.logTag} Web platform detected. Manual download disabled.');
       return;
    }
    // Already running (e.g. tapped twice, or from About): never two at once,
    // they would write the same file.
    if (state.status == DownloadStatus.downloading) return;

    final methodStart = DateTime.now();
    print('${AppConstants.logTag} [$methodStart] START: downloadDatabase method');
    // After a failure the bar stays where it was (the download continues there).
    final keepProgress = state.status == DownloadStatus.error;
    state = state.copyWith(status: DownloadStatus.downloading, progress: keepProgress ? (state.progress ?? 0) : 0);
    if (!keepProgress) {
      _doneThisRun.clear();
      _files = null; // a new download: read the published versions again
    }
    _failedInBackground = false;
    _restartRequested = false;
    _lastProgressAt = DateTime.now();
    // Keep the screen on so the phone doesn't sleep and break the download.
    WakelockPlus.enable().ignore();

    try {
      for (var attempt = 1;; attempt++) {
        _cancel = CancelToken();
        try {
          await _downloadOnce(_cancel!);
          break;
        } catch (e) {
          _cancel = null;
          if (_restartRequested) {
            _restartRequested = false;
            attempt = 0; // the user came back: a fresh set of attempts
          } else if (attempt >= _maxAttempts) {
            rethrow;
          } else {
            print('${AppConstants.logTag} DOWNLOAD: attempt $attempt failed ($e), retrying');
            await Future<void>.delayed(Duration(seconds: 3 * attempt));
          }
          _lastProgressAt = DateTime.now();
        }
      }
      _restartRequested = false;
      state = state.copyWith(status: DownloadStatus.success, progress: 1.0);
      print('${AppConstants.logTag} [${DateTime.now()}] END_TO_END_SUCCESS: All databases downloaded and ready.');
    } catch (e) {
      final methodEnd = DateTime.now();
      print('${AppConstants.logTag} [$methodEnd] END: downloadDatabase FAILED with error: $e');
      _failedInBackground = _inBackground;
      state = state.copyWith(
        status: DownloadStatus.error,
        // DownloadException gives a plain message (e.g. "No internet connection").
        errorMessage: e is DownloadException ? e.toString() : 'Download failed. Please try again.',
      );
    } finally {
      _cancel = null;
      WakelockPlus.disable().ignore();
    }
  }

  /// One attempt: both files (each continues from a partial download), then reload.
  Future<void> _downloadOnce(CancelToken cancel) async {
    final dio = ref.read(dioProvider);
    final downloader = FileDownloader(dio);
    final shabadDb = ref.read(shabadDatabaseProvider);
    final nitnemDb = ref.read(nitnemDatabaseProvider);

    final docsDir = await getApplicationDocumentsDirectory();
    final files = _files ??= await _publishedFiles(dio);

    // Each file: GitHub Releases first, Vercel as backup. Downloaded to a
    // temporary file and swapped in only when complete, so a dropped
    // connection never leaves a broken database behind. With the published
    // size and SHA-256 (db_version.json) the file is also checked, and an
    // interrupted download continues where it stopped next time.
    Future<void> fetch(String name, List<String> urls, String label, double from, double to) async {
      if (_doneThisRun.contains(name)) return; // finished in an earlier attempt
      final info = files?[name];
      final sha = info is Map ? info['sha256'] as String? : null;
      final size = info is Map ? (info['size'] as num?)?.toInt() : null;
      _fileTransfer = true;
      try {
        await downloader.download(
          urls: urls,
          savePath: p.join(docsDir.path, name),
          logLabel: label,
          expectedBytes: size,
          expectedSha256: sha,
          resumable: sha != null,
          cancelToken: cancel,
          onProgress: (received, total) => _onProgress(received, total > 0 ? total : (size ?? -1), from, to),
        );
      } finally {
        _fileTransfer = false;
      }
      _doneThisRun.add(name);
    }

    await fetch(AppConstants.shabadDbFile, AppConstants.shabadDownloadUrls, 'SHABAD_DB', 0.0, 0.85);
    await fetch(AppConstants.nitnemDbFile, AppConstants.nitnemDownloadUrls, 'NITNEM_DB', 0.85, 1.0);

    print('${AppConstants.logTag} [${DateTime.now()}] RELOAD_PHASE: Triggering local database reloads');
    await shabadDb.reload();
    await nitnemDb.reload();

    print('${AppConstants.logTag} [${DateTime.now()}] RELOAD_PHASE: Invalidating databaseStatusProvider');
    ref.invalidate(databaseStatusProvider);
  }

  /// `files` of db_version.json ({name: {sha256, size, ...}}), or null when it
  /// can't be fetched (the download then runs without the extra checks).
  Future<Map<String, dynamic>?> _publishedFiles(Dio dio) async {
    for (final url in AppConstants.manifestUrls) {
      try {
        final res = await dio.get<String>(
          url,
          options: Options(responseType: ResponseType.plain, receiveTimeout: const Duration(seconds: 20)),
        );
        final files = (jsonDecode(res.data ?? '') as Map)['files'];
        if (files is Map) return Map<String, dynamic>.from(files);
      } catch (e) {
        print('${AppConstants.logTag} MANIFEST: $url failed: $e');
      }
    }
    return null;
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
    _lastProgressAt = DateTime.now();
    if (total > 0) {
      final relative = (received / total).clamp(0.0, 1.0);
      final progress = startProgress + relative * (endProgress - startProgress);
      // Repaint once per 0.1 % instead of for every network chunk.
      if ((progress - (state.progress ?? -1)).abs() < 0.001) return;
      state = state.copyWith(progress: progress);
    } else {
      state = state.copyWith(isIndeterminate: true);
    }
  }
}

final databaseDownloadProvider =
    NotifierProvider<DatabaseDownloadNotifier, DownloadState>(() {
  return DatabaseDownloadNotifier();
});
