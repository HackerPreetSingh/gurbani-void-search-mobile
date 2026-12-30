import 'package:material_ui/material_ui.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/constants/app_constants.dart';
import '../../reminders/data/reminder_scheduler.dart';
import '../domain/calendar_reminders.dart';

/// Schedules the Calendar reminders (Android, iOS, macOS): one notification per day that
/// lists the occasions of the next days ([CalendarReminders.plan]). Uses the same
/// notification setup, permission and time zone as the daily Path reminders.
class CalendarReminderScheduler {
  CalendarReminderScheduler(this._base);

  final ReminderScheduler _base;
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void> _queue = Future.value();

  Future<void> _serial(Future<void> Function() job) => _queue = _queue.catchError((_) {}).then((_) => job());

  /// Replaces all Calendar reminders with [notices].
  Future<void> schedule(List<CalendarNotice> notices) => _serial(() async {
    await _base.init();
    await _cancel();
    final mode = await _base.canBeExact()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = tz.TZDateTime.now(tz.local);
    var count = 0;
    for (final n in notices) {
      final at = tz.TZDateTime(
        tz.local,
        n.day.year,
        n.day.month,
        n.day.day,
        CalendarReminders.hour,
        CalendarReminders.minute,
      );
      if (!at.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        id: CalendarReminders.baseId + n.offset,
        scheduledDate: at,
        title: n.title,
        body: n.body,
        payload: CalendarReminders.payload,
        androidScheduleMode: mode,
        notificationDetails: _details(n),
      );
      count++;
    }
    print('${AppConstants.logTag} CALENDAR REMINDERS: scheduled $count (${mode.name}, ${tz.local.name})');
  });

  Future<void> cancelAll() => _serial(_cancel);

  Future<void> _cancel() async {
    await _base.init();
    for (var i = 0; i < CalendarReminders.windowDays; i++) {
      await _plugin.cancel(id: CalendarReminders.baseId + i);
    }
  }

  NotificationDetails _details(CalendarNotice n) => NotificationDetails(
    android: AndroidNotificationDetails(
      'calendar_reminders',
      'Gurpurab reminders',
      channelDescription: 'Gurpurabs and historic days from the Nanakshahi calendar, 3 days ahead',
      icon: 'ic_stat_reminder',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      color: const Color(0xFFFF9933),
      subText: 'Nanakshahi calendar',
      styleInformation: BigTextStyleInformation(
        n.lines.join('\n'),
        contentTitle: n.title,
        summaryText: 'Nanakshahi calendar',
      ),
    ),
    iOS: DarwinNotificationDetails(subtitle: n.lines.length > 1 ? '${n.lines.length} occasions' : null),
    macOS: const DarwinNotificationDetails(),
  );
}
