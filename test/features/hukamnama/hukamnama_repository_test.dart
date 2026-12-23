import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/hukamnama/data/hukamnama_file.dart';
import 'package:gurbani_voice_search/features/hukamnama/data/hukamnama_repository.dart';
import 'package:gurbani_voice_search/features/hukamnama/domain/hukamnama_entry.dart';

/// Answers like BaniDB: [days] 'YYYY/M/D' -> Shabad IDs; [today] is the newest day.
class _FakeBaniDb implements HttpClientAdapter {
  _FakeBaniDb(this.days, this.today);

  final Map<String, List<int>> days;
  String today;
  bool offline = false;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    calls++;
    if (offline) throw DioException.connectionError(requestOptions: options, reason: 'offline');
    final path = options.uri.path.split('/hukamnamas/').last;
    final day = path == 'today' ? today : path;
    final ids = days[day];
    if (ids == null) return ResponseBody.fromString('{"error":true}', 404, headers: _json);
    final [y, m, d] = day.split('/').map(int.parse).toList();
    final body = jsonEncode({
      'date': {'gregorian': {'year': y, 'month': m, 'date': d}},
      'shabadIds': ids,
    });
    return ResponseBody.fromString(body, 200, headers: _json);
  }

  static const _json = {
    Headers.contentTypeHeader: ['application/json'],
  };

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory dir;
  late _FakeBaniDb api;
  late HukamnamaRepository repo;
  late File file;

  HukamnamaRepository newRepo() {
    final dio = Dio()..httpClientAdapter = api;
    return HukamnamaRepository(dio, HukamnamaFile(directory: () async => dir));
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('hukamnama_test');
    file = File('${dir.path}/hukamnama.json');
    api = _FakeBaniDb({
      '2026/12/23': [2542],
      '2026/12/20': [2636],
      '2026/11/1': [100],
      '2020/1/1': [2000, 2001, 2002],
    }, '2026/12/23');
    repo = newRepo();
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Map<String, dynamic> savedDays() => (jsonDecode(file.readAsStringSync()) as Map)['days'] as Map<String, dynamic>;

  test('today is fetched and saved in its own small file', () async {
    final r = await repo.latest();
    expect(r!.entry, HukamnamaEntry(date: DateTime(2026, 12, 23), shabadIds: const [2542]));
    expect(r.fromSaved, isFalse);
    expect(savedDays(), {
      '2026-12-23': [2542],
    });
  });

  test('a day within 30 days is saved; older days are only fetched', () async {
    final newest = DateTime(2026, 12, 23);
    expect((await repo.forDay(DateTime(2026, 12, 20), newest: newest))!.entry.shabadIds, [2636]);
    expect((await repo.forDay(DateTime(2020, 1, 1), newest: newest))!.entry.shabadIds, [2000, 2001, 2002]);
    expect(savedDays().keys, ['2026-12-20']);
  });

  test('saved days are read without internet; newest saved one when offline', () async {
    await repo.latest();
    await repo.forDay(DateTime(2026, 12, 20), newest: DateTime(2026, 12, 23));
    api.offline = true;
    final again = newRepo(); // a fresh start of the app: reads the file
    final latest = await again.latest();
    expect(latest!.entry.key, '2026-12-23');
    expect(latest.fromSaved, isTrue);
    expect((await again.forDay(DateTime(2026, 12, 20), newest: latest.entry.date))!.entry.shabadIds, [2636]);
    expect(await again.forDay(DateTime(2020, 1, 1), newest: latest.entry.date), isNull);
  });

  test('days older than 30 days are removed from the file when a new day comes', () async {
    api.today = '2026/11/1';
    await repo.latest();
    expect(savedDays().keys, ['2026-11-01']);
    api.today = '2026/12/23';
    await repo.latest();
    expect(savedDays().keys, ['2026-12-23']);
  });

  test('a broken file is ignored', () async {
    file.writeAsStringSync('not json');
    api.offline = true;
    expect(await newRepo().latest(), isNull);
  });

  test('isKept: the last 30 days up to the newest day', () {
    final newest = DateTime(2026, 12, 23);
    expect(HukamnamaRepository.isKept(DateTime(2026, 11, 24), newest), isTrue);
    expect(HukamnamaRepository.isKept(DateTime(2026, 11, 23), newest), isFalse);
    expect(HukamnamaRepository.isKept(DateTime(2026, 12, 24), newest), isFalse);
  });
}
