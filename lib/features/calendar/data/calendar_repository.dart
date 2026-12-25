import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/di/core_providers.dart';
import '../../settings/data/sources/settings_data_source.dart';
import '../domain/nanakshahi_calendar.dart';
import 'calendar_builtin.g.dart';

/// The Nanakshahi calendar: the copy inside the app, or a newer one downloaded earlier
/// (kept with the settings). Each app run checks once for a newer published copy
/// (tool/upload_db.sh option 10, every March).
class CalendarRepository {
  CalendarRepository(this._settings, this._dio);

  final SettingsDataSource _settings;
  final Dio _dio;

  /// The newest calendar on the device.
  Future<NanakshahiCalendar> loadLocal() async {
    final builtIn = NanakshahiCalendar.fromJson(jsonDecode(builtInCalendarJson) as Map<String, dynamic>);
    try {
      final cached = await _settings.getCalendarCache();
      if (cached != null) {
        final saved = NanakshahiCalendar.fromJson(jsonDecode(cached) as Map<String, dynamic>);
        if (saved.version > builtIn.version) return saved;
      }
    } catch (e) {
      debugPrint('Calendar: saved copy unusable ($e)');
    }
    return builtIn;
  }

  /// A published calendar newer than [version] (also saved for next time), or null
  /// (none newer, or offline).
  Future<NanakshahiCalendar?> fetchNewer(int version) async {
    // Browsers block GitHub release downloads (no CORS): the web asks Vercel only.
    final urls = kIsWeb
        ? AppConstants.calendarDownloadUrls.where((u) => !u.contains('github.com'))
        : AppConstants.calendarDownloadUrls;
    for (final url in urls) {
      try {
        final res = await _dio
            .get<String>(url, options: Options(responseType: ResponseType.plain))
            .timeout(const Duration(seconds: 15));
        final text = res.data!;
        final online = NanakshahiCalendar.fromJson(jsonDecode(text) as Map<String, dynamic>);
        if (online.version <= version) return null;
        await _settings.saveCalendarCache(text);
        debugPrint('Calendar: version ${online.version} downloaded');
        return online;
      } catch (e) {
        debugPrint('Calendar: $url failed ($e)');
      }
    }
    return null;
  }
}

final calendarRepositoryProvider = Provider<CalendarRepository>(
  (ref) => CalendarRepository(ref.watch(settingsDataSourceProvider), ref.read(dioProvider)),
);

/// The calendar shown and used for reminders. Starts with the local copy, then (once per
/// app run) checks online; a newer version replaces it and [onCalendarUpdated] runs.
class CalendarNotifier extends AsyncNotifier<NanakshahiCalendar> {
  /// Set by the reminders (they are scheduled again with the new dates).
  static void Function(NanakshahiCalendar calendar)? onCalendarUpdated;

  @override
  Future<NanakshahiCalendar> build() async {
    final repo = ref.watch(calendarRepositoryProvider);
    final local = await repo.loadLocal();
    unawaited(() async {
      final newer = await repo.fetchNewer(local.version);
      if (newer != null && ref.mounted) {
        state = AsyncData(newer);
        onCalendarUpdated?.call(newer);
      }
    }());
    return local;
  }
}

final calendarProvider = AsyncNotifierProvider<CalendarNotifier, NanakshahiCalendar>(CalendarNotifier.new);
