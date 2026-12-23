import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/constants/app_constants.dart';
import '../domain/hukamnama_entry.dart';
import 'hukamnama_file.dart';

/// A Hukamnama and where it came from.
class HukamnamaResult {
  const HukamnamaResult(this.entry, {required this.fromSaved});

  final HukamnamaEntry entry;

  /// True when it came from the saved file (e.g. no internet), not from BaniDB just now.
  final bool fromSaved;
}

/// Daily Hukamnama of Sri Harmandir Sahib from BaniDB. The last [keepDays]
/// days are kept in a small file of their own (date + Shabad IDs) for offline
/// use; older days are fetched online when asked for and not kept.
class HukamnamaRepository {
  HukamnamaRepository(this._dio, this._file);

  final Dio _dio;
  final HukamnamaFile _file;

  static const keepDays = 30;

  /// BaniDB's archive starts here.
  static final firstDate = DateTime(2002, 1, 1);

  Map<String, List<int>>? _saved;

  /// The newest Hukamnama: online, else the newest saved one, else null.
  Future<HukamnamaResult?> latest() async {
    try {
      final res = await _get('today');
      final entry = HukamnamaEntry.fromApi(res.data as Map<String, dynamic>);
      if (entry != null) {
        await _remember(entry, newest: entry.date);
        return HukamnamaResult(entry, fromSaved: false);
      }
    } catch (_) {}
    final saved = await _load();
    if (saved.isEmpty) return null;
    final newestKey = saved.keys.reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
    return HukamnamaResult(
      HukamnamaEntry(date: HukamnamaEntry.parseKey(newestKey)!, shabadIds: saved[newestKey]!),
      fromSaved: true,
    );
  }

  /// The Hukamnama of [day]: saved, else online (kept only if within the last
  /// [keepDays] days up to [newest]); null if it can't be had.
  Future<HukamnamaResult?> forDay(DateTime day, {required DateTime newest}) async {
    final key = HukamnamaEntry.dateKey(day);
    final ids = (await _load())[key];
    if (ids != null) return HukamnamaResult(HukamnamaEntry(date: day, shabadIds: ids), fromSaved: true);
    try {
      final res = await _get('${day.year}/${day.month}/${day.day}');
      final entry = HukamnamaEntry.fromApi(res.data as Map<String, dynamic>);
      if (entry == null) return null;
      if (isKept(entry.date, newest)) await _remember(entry, newest: newest);
      return HukamnamaResult(entry, fromSaved: false);
    } catch (_) {
      return null;
    }
  }

  /// A slow connection must not keep the saved Hukamnama from showing for long.
  Future<Response<dynamic>> _get(String path) => _dio.get(
        '${AppConstants.banidbBaseUrl}/hukamnamas/$path',
        options: Options(receiveTimeout: const Duration(seconds: 15)),
      );

  /// Whether [day] is one of the last [keepDays] days up to [newest].
  static bool isKept(DateTime day, DateTime newest) {
    final oldest = newest.subtract(const Duration(days: keepDays - 1));
    final d = DateTime(day.year, day.month, day.day);
    return !d.isBefore(DateTime(oldest.year, oldest.month, oldest.day)) && !d.isAfter(newest);
  }

  /// Only the last [keepDays] days up to [newest].
  static Map<String, List<int>> prune(Map<String, List<int>> days, DateTime newest) => {
        for (final e in days.entries)
          if (HukamnamaEntry.parseKey(e.key) case final d? when isKept(d, newest)) e.key: e.value,
      };

  Future<void> _remember(HukamnamaEntry entry, {required DateTime newest}) async {
    final days = {...await _load(), entry.key: entry.shabadIds};
    final kept = prune(days, newest.isAfter(entry.date) ? newest : entry.date);
    _saved = kept;
    try {
      await _file.write(jsonEncode({'version': 1, 'days': kept}));
    } catch (_) {
      // Not saved (e.g. disk full): still shown, just not kept for offline.
    }
  }

  Future<Map<String, List<int>>> _load() async {
    if (_saved != null) return _saved!;
    final text = await _file.read();
    final days = <String, List<int>>{};
    if (text != null) {
      try {
        final json = jsonDecode(text) as Map<String, dynamic>;
        for (final e in (json['days'] as Map<String, dynamic>).entries) {
          final ids = [for (final id in e.value as List) if (id is num) id.toInt()];
          if (HukamnamaEntry.parseKey(e.key) != null && ids.isNotEmpty) days[e.key] = ids;
        }
      } catch (_) {
        // Broken file: start again (it is only a cache of BaniDB data).
      }
    }
    return _saved = days;
  }
}
