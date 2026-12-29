import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
import '../network/gzip_unpacker.dart';

enum DownloadStatus { idle, downloading, success, error }

class DownloadState {
  final DownloadStatus status;
  final double? progress; 
  final String? errorMessage;

  /// Downloading, but waiting for the app to be open again (Android cuts the network
  /// of an app in the background). It continues by itself where it stopped.
  final bool paused;

  DownloadState({
    required this.status,
    this.progress = 0,
    this.errorMessage,
    this.paused = false,
  });

  DownloadState copyWith({
    DownloadStatus? status,
    double? progress,
    bool isIndeterminate = false,
    String? errorMessage,
    bool? paused,
  }) {
    return DownloadState(
      status: status ?? this.status,
      progress: isIndeterminate ? null : (progress ?? this.progress),
      errorMessage: errorMessage ?? this.errorMessage,
      paused: paused ?? this.paused,
    );
  }

  /// Text under the progress bar while downloading.
  String get progressLabel {
    final p = progress;
    final percent = p != null && p >= 0 ? '${(p * 100).toStringAsFixed(1)}%' : null;
    if (paused) {
      return 'Paused${percent == null ? '' : ' at $percent'}: continues when you return to the app.';
    }
    return percent == null ? 'Downloading...' : 'Downloading: $percent';
  }
}

/// Downloads the Shabad and Nitnem databases. Robust against a bad connection
/// and against leaving the app mid-download (Android may freeze an app in the
/// background, which stalls its connection):
/// * a failed attempt is retried by itself ([_maxAttempts]), continuing where it stopped;
/// * a failure while the app is in the background does not use up the attempts: the
///   download pauses and continues where it stopped when the app is open again;
/// * coming back to the app restarts a stalled download, or one that failed
///   while the app was in the background;
/// * a file is only used after its size and SHA-256 (db_version.json) were checked.
///   Without that list the attempt fails and is tried again (never an unchecked file);
/// * when db_version.json lists a gzip copy (`gz`), that is downloaded instead (about 4x
///   smaller) and unpacked on the phone; the unpacked file must match the same size and
///   SHA-256. A broken compressed copy falls back to the plain file;
/// * both databases download at the same time, with one combined progress bar.
class DatabaseDownloadNotifier extends Notifier<DownloadState> {
  static const _maxAttempts = 3;

  CancelToken? _cancel; // the running attempt, null between attempts
  bool _restartRequested = false;
  int _transfers = 0; // file downloads running (the cancel token can stop them)
  bool _inBackground = false;
  bool _failedInBackground = false;
  DateTime _lastProgressAt = DateTime.now();
  Map<String, dynamic>? _files; // db_version.json `files`, kept for retries
  final _doneThisRun = <String>{}; // files already finished in this download
  final _plainOnly = <String>{}; // compressed copy failed its check: use the plain file
  Completer<void>? _resumed; // completes when the app is open again (paused download)

  @override
  DownloadState build() {
    if (!kIsWeb) {
      final lifecycle = AppLifecycleListener(
        onPause: () => _inBackground = true,
        onHide: () => _inBackground = true,
        onResume: _onResume,
      );
      ref.onDispose(lifecycle.dispose);
    }
    return DownloadState(status: DownloadStatus.idle);
  }

  void _onResume() {
    _inBackground = false;
    if (_resumed != null) {
      _resumed!.complete();
      _resumed = null;
      return;
    }
    if (state.status == DownloadStatus.downloading) {
      final stalled = DateTime.now().difference(_lastProgressAt) > const Duration(seconds: 8);
      // Only during a file transfer: the manifest fetch and the reload can't be cancelled.
      if (stalled && _cancel != null && _transfers > 0) {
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
      _plainOnly.clear();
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
          if (_inBackground && !_restartRequested) {
            // Android cut the network while the app is away: wait for the user to come
            // back, then continue where it stopped with a fresh set of attempts.
            print('${AppConstants.logTag} DOWNLOAD: failed in background ($e), paused until the app is open');
            state = state.copyWith(paused: true);
            _resumed = Completer<void>();
            await _resumed!.future;
            state = state.copyWith(paused: false);
            await Future<void>.delayed(const Duration(seconds: 1)); // let the network come back
            attempt = 0;
          } else if (_restartRequested) {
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
      state = state.copyWith(status: DownloadStatus.success, progress: 1.0, paused: false);
      print('${AppConstants.logTag} [${DateTime.now()}] END_TO_END_SUCCESS: All databases downloaded and ready.');
    } catch (e) {
      final methodEnd = DateTime.now();
      print('${AppConstants.logTag} [$methodEnd] END: downloadDatabase FAILED with error: $e');
      _failedInBackground = _inBackground;
      state = state.copyWith(
        status: DownloadStatus.error,
        paused: false,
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
    // Required: without each file's size and SHA-256 a broken or wrong file (e.g. a
    // network's login page) could be saved as the database. Throws when unavailable.
    final files = _files ??= await _publishedFiles(dio);

    // What each file needs: the plain file's size + SHA-256, and (if published) the
    // compressed copy's. Checked before anything is downloaded.
    final plan = <_DbFile>[];
    for (final (name, urls, label) in [
      (AppConstants.shabadDbFile, AppConstants.shabadDownloadUrls, 'SHABAD_DB'),
      (AppConstants.nitnemDbFile, AppConstants.nitnemDownloadUrls, 'NITNEM_DB'),
    ]) {
      final info = files[name];
      final sha = info is Map ? info['sha256'] as String? : null;
      final size = info is Map ? (info['size'] as num?)?.toInt() : null;
      if (sha == null || size == null) {
        throw DownloadException(noInternet: false, details: 'no size/sha256 for $name in db_version.json');
      }
      final gz = info is Map ? info['gz'] : null;
      final gzSha = gz is Map ? gz['sha256'] as String? : null;
      final gzSize = gz is Map ? (gz['size'] as num?)?.toInt() : null;
      final compressed = gzSha != null && gzSize != null && !_plainOnly.contains(name);
      plan.add(_DbFile(
        name: name,
        urls: urls,
        label: label,
        path: p.join(docsDir.path, name),
        sha: sha,
        size: size,
        gzSha: compressed ? gzSha : null,
        gzSize: compressed ? gzSize : null,
      ));
    }

    // One bar for both files, by bytes to download (97 %), the rest for unpacking.
    final totals = {for (final f in plan) f.name: f.downloadBytes};
    final received = {for (final f in plan) f.name: _doneThisRun.contains(f.name) ? f.downloadBytes : 0};
    void onBytes(String name, int bytes) {
      received[name] = bytes;
      final total = totals.values.fold(0, (a, b) => a + b);
      _onProgress(received.values.fold(0, (a, b) => a + b), total, 0.0, 0.97);
    }

    // Each file: GitHub Releases first, Vercel as backup. Downloaded to a
    // temporary file and swapped in only when complete and checked (size and
    // SHA-256 from db_version.json), so a dropped connection never leaves a broken
    // database behind; an interrupted download continues where it stopped.
    Future<void> fetch(_DbFile f) async {
      if (_doneThisRun.contains(f.name)) return; // finished in an earlier attempt
      _transfers++;
      try {
        if (f.gzSha != null && !_plainOnly.contains(f.name)) {
          try {
            await _fetchCompressed(downloader, f, cancel, (bytes) => onBytes(f.name, bytes));
            _doneThisRun.add(f.name);
            return;
          } on DownloadException catch (e) {
            // Network trouble: try the compressed copy again / pause, as usual.
            if (!e.badFile && !e.refused) rethrow;
            _switchToPlain(f, e); // not there (e.g. 404) or failed its check
          } on _UnpackMismatch catch (e) {
            _switchToPlain(f, e);
          }
          totals[f.name] = f.size; // the bar now counts the plain file
          onBytes(f.name, 0);
        }
        // Plain file (no compressed copy published, or it failed).
        await downloader.download(
          urls: f.urls,
          savePath: f.path,
          logLabel: f.label,
          expectedBytes: f.size,
          expectedSha256: f.sha,
          resumable: true,
          cancelToken: cancel,
          onProgress: (bytes, _) => onBytes(f.name, bytes),
        );
      } finally {
        _transfers--;
      }
      _doneThisRun.add(f.name);
    }

    // Both at once (each on its own connection). Future.wait waits for both before
    // reporting an error, so a retry never runs next to a still-running download.
    await Future.wait([for (final f in plan) fetch(f)]);
    state = state.copyWith(progress: 1.0);

    print('${AppConstants.logTag} [${DateTime.now()}] RELOAD_PHASE: Triggering local database reloads');
    await shabadDb.reload();
    await nitnemDb.reload();

    print('${AppConstants.logTag} [${DateTime.now()}] RELOAD_PHASE: Invalidating databaseStatusProvider');
    ref.invalidate(databaseStatusProvider);
  }

  /// Downloads `<name>.gz`, unpacks it next to the database, checks the result against
  /// the plain file's size and SHA-256 and swaps it in.
  Future<void> _fetchCompressed(
    FileDownloader downloader,
    _DbFile f,
    CancelToken cancel,
    void Function(int bytes) onBytes,
  ) async {
    final gzPath = '${f.path}.gz';
    await downloader.download(
      urls: AppConstants.compressedUrls(f.urls),
      savePath: gzPath,
      logLabel: '${f.label}_GZ',
      expectedBytes: f.gzSize,
      expectedSha256: f.gzSha,
      resumable: true,
      cancelToken: cancel,
      onProgress: (bytes, _) => onBytes(bytes),
    );
    final started = DateTime.now();
    final unpackPath = '${f.path}.unpack';
    final result = await gunzipFile(gzPath, unpackPath);
    print('${AppConstants.logTag} DOWNLOAD ${f.label}: unpacked ${result.size} bytes in '
        '${DateTime.now().difference(started).inMilliseconds} ms');
    if (result.size != f.size || result.sha256 != f.sha) {
      for (final path in [unpackPath, gzPath]) {
        if (File(path).existsSync()) File(path).deleteSync();
      }
      throw _UnpackMismatch('${f.name}: unpacked ${result.size} bytes, expected ${f.size} (or checksum differs)');
    }
    await File(unpackPath).rename(f.path);
    await File(gzPath).delete();
  }

  /// Fallback: the compressed copy is not there or failed its check, so this file is
  /// downloaded uncompressed from now on (this download and its retries). Safe: the
  /// plain file is still published next to the `.gz`.
  void _switchToPlain(_DbFile f, Object reason) {
    print('${AppConstants.logTag} DOWNLOAD ${f.label}: compressed copy failed ($reason), using the plain file');
    _plainOnly.add(f.name);
    for (final path in ['${f.path}.gz', '${f.path}.gz.part', '${f.path}.unpack']) {
      if (File(path).existsSync()) File(path).deleteSync();
    }
  }

  /// `files` of db_version.json ({name: {sha256, size, ...}}). Throws a
  /// [DownloadException] when no source has it (the attempt is then tried again).
  Future<Map<String, dynamic>> _publishedFiles(Dio dio) async {
    var allUnreachable = true;
    final errors = <String>[];
    for (final url in AppConstants.manifestUrls) {
      try {
        final res = await dio.get<String>(
          url,
          options: Options(responseType: ResponseType.plain, receiveTimeout: const Duration(seconds: 20)),
        );
        final files = (jsonDecode(res.data ?? '') as Map)['files'];
        if (files is Map) return Map<String, dynamic>.from(files);
        allUnreachable = false;
        errors.add('$url: no files list');
      } catch (e) {
        if (e is! DioException || e.type != DioExceptionType.connectionError) allUnreachable = false;
        errors.add('$url: $e');
        print('${AppConstants.logTag} MANIFEST: $url failed: $e');
      }
    }
    throw DownloadException(noInternet: allUnreachable, details: errors.join('; '));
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

/// One database to download: the plain file and, if published, its gzip copy.
class _DbFile {
  _DbFile({
    required this.name,
    required this.urls,
    required this.label,
    required this.path,
    required this.sha,
    required this.size,
    this.gzSha,
    this.gzSize,
  });

  final String name;
  final List<String> urls;
  final String label;
  final String path;
  final String sha;
  final int size;
  final String? gzSha;
  final int? gzSize;

  /// Bytes that come over the network for this file.
  int get downloadBytes => gzSize ?? size;
}

class _UnpackMismatch implements Exception {
  const _UnpackMismatch(this.message);
  final String message;
  @override
  String toString() => message;
}

final databaseDownloadProvider =
    NotifierProvider<DatabaseDownloadNotifier, DownloadState>(() {
  return DatabaseDownloadNotifier();
});
