import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';

/// Downloads one file from a list of mirror URLs (GitHub Releases, Vercel, …).
///
/// * Tries each URL in order; the first one that delivers a good file wins.
/// * Writes to `<savePath>.part` and only replaces [savePath] after the whole
///   file arrived (and, if given, its size and SHA-256 match). A failed or
///   cancelled download never damages the existing file.
/// * With [resumable], a leftover `.part` is continued (HTTP Range) instead of
///   restarted. Only safe with [expectedSha256], which catches a mix-up.
class FileDownloader {
  FileDownloader(this._dio);

  final Dio _dio;

  Future<void> download({
    required List<String> urls,
    required String savePath,
    required String logLabel,
    void Function(int received, int total)? onProgress,
    int? expectedBytes,
    String? expectedSha256,
    bool resumable = false,
    CancelToken? cancelToken,
  }) async {
    assert(!resumable || expectedSha256 != null, 'resume needs a checksum');
    final part = File('$savePath.part');
    final errors = <String>[];
    var allUnreachable = true; // no source could even be reached
    var badFile = false; // a source sent a file with the wrong size or checksum
    var refused = false; // a source answered with an HTTP error (e.g. 404: file not there)

    for (final url in urls) {
      try {
        if (!resumable && part.existsSync()) part.deleteSync();
        final have = part.existsSync() ? part.lengthSync() : 0;
        if (resumable && expectedBytes != null && have >= expectedBytes) {
          // Already complete (e.g. the app stopped before swapping it in): only check it.
          // Asking the server for the rest would fail (nothing left to send).
          _log('$logLabel: partial file already complete, verifying…');
        } else {
          await _fetch(url, part, logLabel, onProgress, cancelToken);
          _log('$logLabel: downloaded from ${Uri.parse(url).host}, verifying…');
        }

        final size = part.lengthSync();
        if (expectedBytes != null && size != expectedBytes) {
          throw FileSystemException('size $size, expected $expectedBytes', part.path);
        }
        if (expectedSha256 != null) {
          final digest = await sha256.bind(part.openRead()).first;
          if (digest.toString() != expectedSha256) {
            throw FileSystemException('checksum mismatch', part.path);
          }
        }
        await _replace(part, File(savePath));
        _log('$logLabel: ready ($size bytes) at $savePath');
        return;
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) rethrow;
        if (e.type != DioExceptionType.connectionError) allUnreachable = false;
        if (e.type == DioExceptionType.badResponse) refused = true;
        errors.add('${Uri.parse(url).host}: ${e.message ?? e.type.name}');
      } on FileSystemException catch (e) {
        // Wrong size or checksum: a bad file must not be resumed from the next mirror.
        allUnreachable = false;
        badFile = true;
        errors.add('${Uri.parse(url).host}: $e');
        if (part.existsSync()) part.deleteSync();
      } on IOException catch (e) {
        // The connection broke mid-transfer (e.g. "Connection closed while receiving
        // data": Android cuts the network of an app in the background). What arrived
        // is fine: keep it, the next try continues there.
        allUnreachable = false;
        errors.add('${Uri.parse(url).host}: $e');
      } catch (e) {
        allUnreachable = false;
        errors.add('${Uri.parse(url).host}: $e');
        // A bad file must not be resumed from the next mirror.
        if (part.existsSync()) part.deleteSync();
      }
      _log('$logLabel: ${errors.last} — trying next source');
    }
    throw DownloadException(
      noInternet: allUnreachable,
      badFile: badFile,
      refused: refused,
      details: errors.join('; '),
    );
  }

  Future<void> _fetch(
    String url,
    File part,
    String logLabel,
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  ) async {
    final already = part.existsSync() ? part.lengthSync() : 0;
    _log('$logLabel: GET $url${already > 0 ? ' (resuming at $already bytes)' : ''}');
    final response = await _dio.get<ResponseBody>(
      url,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        followRedirects: true,
        maxRedirects: 5,
        // A source that stops sending for a minute is abandoned for the next one.
        receiveTimeout: const Duration(seconds: 60),
        headers: already > 0 ? {'Range': 'bytes=$already-'} : null,
      ),
    );

    // 206 = the server continues where we stopped; anything else restarts.
    final resumed = already > 0 && response.statusCode == 206;
    final start = resumed ? already : 0;
    final length = int.tryParse(response.headers.value(Headers.contentLengthHeader) ?? '') ?? -1;
    final total = length >= 0 ? start + length : -1;

    final sink = part.openWrite(mode: resumed ? FileMode.append : FileMode.write);
    var received = start;
    try {
      await for (final chunk in response.data!.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
    } finally {
      await sink.flush();
      await sink.close();
    }
    if (total >= 0 && received != total) {
      throw DioException(
        requestOptions: response.requestOptions,
        message: 'connection closed at $received of $total bytes',
      );
    }
  }

  /// Swaps the finished download in. Rename is atomic on Android/iOS/macOS; if
  /// the target can't be replaced that way (e.g. open on Windows), copy over it.
  static Future<void> _replace(File part, File target) async {
    try {
      await part.rename(target.path);
    } on FileSystemException {
      await part.copy(target.path);
      await part.delete();
    }
  }

  static void _log(String msg) => debugPrint('${AppConstants.logTag} DOWNLOAD $msg');
}

/// Every source failed. [toString] is the user-facing message; [details] the
/// technical reasons (logged).
class DownloadException implements Exception {
  const DownloadException({
    required this.noInternet,
    this.badFile = false,
    this.refused = false,
    required this.details,
  });

  /// No source could be reached at all: almost always no internet connection.
  final bool noInternet;

  /// A source sent a complete file that failed the size / SHA-256 check.
  final bool badFile;

  /// A source answered with an HTTP error (e.g. 404: the file is not there).
  final bool refused;
  final String details;

  @override
  String toString() => noInternet
      ? 'No internet connection. Please connect to the internet and try again.'
      : 'Download failed. Please try again in a little while.';
}
