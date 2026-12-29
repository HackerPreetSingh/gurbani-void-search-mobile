import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/core/database/database_download_notifier.dart';
import 'package:gurbani_voice_search/core/database/local_database.dart';
import 'package:gurbani_voice_search/core/network/file_downloader.dart';
import 'package:gurbani_voice_search/core/network/gzip_unpacker.dart';

/// Serves [data]; honours "Range: bytes=N-"; with [breakAfter] the connection
/// "closes" after that many bytes (like Android cutting a background app's network).
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.data);
  final Uint8List data;
  int? breakAfter;
  final requests = <String?>[]; // Range header of each request

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? _, Future<void>? _) async {
    final range = options.headers['Range'] as String?;
    requests.add(range);
    final start = range == null ? 0 : int.parse(range.substring(6, range.length - 1));
    final body = data.sublist(start);
    final cut = breakAfter;
    breakAfter = null; // only the first request breaks
    Stream<Uint8List> stream() async* {
      if (cut == null) {
        yield body;
      } else {
        yield body.sublist(0, cut);
        throw const HttpException('Connection closed while receiving data');
      }
    }

    return ResponseBody(
      stream(),
      range == null ? 200 : 206,
      headers: {
        Headers.contentLengthHeader: ['${body.length}'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory dir;
  final data = Uint8List.fromList(List.generate(5000, (i) => i % 251));
  final sha = sha256.convert(data).toString();

  setUp(() => dir = Directory.systemTemp.createTempSync('dl_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> download(_FakeAdapter adapter, String path, {String? expectedSha}) =>
      FileDownloader(Dio()..httpClientAdapter = adapter).download(
        urls: ['https://example.org/db.sqlite'],
        savePath: path,
        logLabel: 'TEST',
        expectedBytes: data.length,
        expectedSha256: expectedSha ?? sha,
        resumable: true,
      );

  test('connection closed mid-transfer: partial file kept, next try continues there', () async {
    final path = '${dir.path}/db.sqlite';
    final adapter = _FakeAdapter(data)..breakAfter = 2000;
    await expectLater(download(adapter, path), throwsA(isA<DownloadException>()));
    expect(File('$path.part').lengthSync(), 2000);

    await download(adapter, path);
    expect(adapter.requests.last, 'bytes=2000-');
    expect(File(path).readAsBytesSync(), data);
    expect(File('$path.part').existsSync(), isFalse);
  });

  test('partial file already complete: only checked, no request', () async {
    final path = '${dir.path}/db.sqlite';
    File('$path.part').writeAsBytesSync(data);
    final adapter = _FakeAdapter(data);
    await download(adapter, path);
    expect(adapter.requests, isEmpty);
    expect(File(path).readAsBytesSync(), data);
  });

  test('wrong checksum: file not used, partial file removed', () async {
    final path = '${dir.path}/db.sqlite';
    await expectLater(
      download(_FakeAdapter(data), path, expectedSha: '0' * 64),
      throwsA(isA<DownloadException>()),
    );
    expect(File(path).existsSync(), isFalse);
    expect(File('$path.part').existsSync(), isFalse);
  });

  test('damaged database file is recognised', () async {
    final html = File('${dir.path}/html.sqlite')..writeAsStringSync('<html>${'x' * 200}</html>');
    final good = File('${dir.path}/good.sqlite')
      ..writeAsBytesSync([...'SQLite format 3\u0000'.codeUnits, ...List.filled(200, 0)]);
    expect(await sqliteHeaderOk(html), isFalse);
    expect(await sqliteHeaderOk(good), isTrue);
    expect(isDamagedDatabaseError(Exception('SqliteException(26): file is not a database')), isTrue);
    expect(isDamagedDatabaseError(Exception('database disk image is malformed')), isTrue);
    expect(isDamagedDatabaseError(Exception('database is locked')), isFalse);
  });

  test('gzip copy unpacks to exactly the same file', () async {
    final gzPath = '${dir.path}/db.sqlite.gz';
    File(gzPath).writeAsBytesSync(gzip.encode(data));
    final r = await gunzipFile(gzPath, '${dir.path}/db.sqlite.unpack');
    expect(r.size, data.length);
    expect(r.sha256, sha);
    expect(File('${dir.path}/db.sqlite.unpack').readAsBytesSync(), data);
  });

  test('paused download text', () {
    final s = DownloadState(status: DownloadStatus.downloading, progress: 0.421, paused: true);
    expect(s.progressLabel, 'Paused at 42.1%: continues when you return to the app.');
    expect(s.copyWith(paused: false).progressLabel, 'Downloading: 42.1%');
  });
}
