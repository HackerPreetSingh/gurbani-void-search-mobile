import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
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
    // Keep the screen on so the phone doesn't sleep and break the download.
    WakelockPlus.enable().ignore();

    try {
      final dio = ref.read(dioProvider);
      final downloader = FileDownloader(dio);
      final shabadDb = ref.read(shabadDatabaseProvider);
      final nitnemDb = ref.read(nitnemDatabaseProvider);
      
      final docsDir = await getApplicationDocumentsDirectory();
      final files = await _publishedFiles(dio);

      // Each file: GitHub Releases first, Vercel as backup. Downloaded to a
      // temporary file and swapped in only when complete, so a dropped
      // connection never leaves a broken database behind. With the published
      // size and SHA-256 (db_version.json) the file is also checked, and an
      // interrupted download continues where it stopped next time.
      Future<void> fetch(String name, List<String> urls, String label, double from, double to) {
        final info = files?[name];
        final sha = info is Map ? info['sha256'] as String? : null;
        final size = info is Map ? (info['size'] as num?)?.toInt() : null;
        return downloader.download(
          urls: urls,
          savePath: p.join(docsDir.path, name),
          logLabel: label,
          expectedBytes: size,
          expectedSha256: sha,
          resumable: sha != null,
          onProgress: (received, total) => _onProgress(received, total > 0 ? total : (size ?? -1), from, to),
        );
      }

      await fetch(AppConstants.shabadDbFile, AppConstants.shabadDownloadUrls, 'SHABAD_DB', 0.0, 0.85);
      await fetch(AppConstants.nitnemDbFile, AppConstants.nitnemDownloadUrls, 'NITNEM_DB', 0.85, 1.0);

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
    } finally {
      WakelockPlus.disable().ignore();
    }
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
