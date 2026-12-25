import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router/app_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/di/core_providers.dart';
import '../../reminders/data/reminder_scheduler.dart';
import '../../reminders/presentation/daily_reminders_notifier.dart';
import '../../settings/data/sources/settings_data_source.dart';
import '../data/calendar_reminder_scheduler.dart';
import '../data/calendar_repository.dart';
import '../domain/calendar_reminders.dart';
import '../domain/nanakshahi_calendar.dart';

final calendarReminderSchedulerProvider = Provider<CalendarReminderScheduler>(
  (ref) => CalendarReminderScheduler(ref.read(reminderSchedulerProvider)),
);

/// Calendar reminders (Calendar tab, bell button): Off (default) / Gurpurabs only / all.
class CalendarRemindersNotifier extends AsyncNotifier<CalendarReminderMode> {
  @override
  Future<CalendarReminderMode> build() async {
    if (!ReminderScheduler.isSupported) return CalendarReminderMode.off;
    return CalendarReminderMode.parse(await ref.watch(settingsDataSourceProvider).getCalendarReminders());
  }

  /// Saves [mode] and schedules (asks for notification permission first). Returns a
  /// message for the user when that did not work, else null.
  Future<String?> setMode(CalendarReminderMode mode) async {
    final settings = ref.read(settingsDataSourceProvider);
    try {
      if (mode != CalendarReminderMode.off && !await ref.read(reminderSchedulerProvider).requestPermission()) {
        return 'Notifications are turned off for Gurbani Sagar. Allow them in your phone Settings, then try again.';
      }
      await settings.saveCalendarReminders(mode.name);
      state = AsyncData(mode);
      await refresh(force: true);
      return null;
    } catch (e) {
      print('${AppConstants.logTag} CALENDAR REMINDERS: setMode failed: $e');
      ref.invalidateSelf();
      return 'Could not change the reminders. Please try again.';
    }
  }

  /// Schedules the next [CalendarReminders.windowDays] days again, at most once a day
  /// unless [force] (or the calendar, the choice, exact timing or the time zone changed).
  Future<void> refresh({bool force = false}) async {
    if (!ReminderScheduler.isSupported) return;
    try {
      final settings = ref.read(settingsDataSourceProvider);
      final scheduler = ref.read(calendarReminderSchedulerProvider);
      final mode = await future;
      if (mode == CalendarReminderMode.off) {
        if (force) await scheduler.cancelAll();
        await settings.saveCalendarRemindersScheduledOn('');
        return;
      }
      final calendar = await ref.read(calendarProvider.future);
      final now = DateTime.now();
      final stamp =
          '${dayOf(now).toIso8601String().substring(0, 10)}|${calendar.version}|${mode.name}|'
          '${await ref.read(reminderSchedulerProvider).conditions()}';
      if (!force && await settings.getCalendarRemindersScheduledOn() == stamp) return;
      await scheduler.schedule(CalendarReminders.plan(calendar, now, mode));
      await settings.saveCalendarRemindersScheduledOn(stamp);
    } catch (e) {
      print('${AppConstants.logTag} CALENDAR REMINDERS: refresh failed: $e');
    }
  }
}

final calendarRemindersProvider = AsyncNotifierProvider<CalendarRemindersNotifier, CalendarReminderMode>(
  CalendarRemindersNotifier.new,
);

/// At app start: opens the Calendar tab if a Calendar reminder started the app, and tops
/// the reminders up. A newer calendar downloaded later schedules them again.
Future<void> startCalendarReminders(WidgetRef ref) async {
  if (!ReminderScheduler.isSupported) return;
  try {
    final payload = await ref.read(reminderSchedulerProvider).launchPayload();
    if (payload == CalendarReminders.payload) ref.read(appRouterProvider).go(AppRoute.calendar);
    CalendarNotifier.onCalendarUpdated = (_) => ref.read(calendarRemindersProvider.notifier).refresh(force: true);
    await Future<void>.delayed(const Duration(seconds: 4)); // let the app finish loading first
    await ref.read(calendarRemindersProvider.notifier).refresh();
  } catch (e) {
    print('${AppConstants.logTag} CALENDAR REMINDERS: start failed: $e');
  }
}
