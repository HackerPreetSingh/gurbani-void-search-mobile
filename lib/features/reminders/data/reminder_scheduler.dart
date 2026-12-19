import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/constants/app_constants.dart';
import '../domain/daily_reminders.dart';

/// Schedules the daily Path reminders (Android, iOS, macOS).
///
/// Each reminder is a one-off notification for one day (so the text can change
/// every day), [DailyReminders.daysAhead] days ahead. Android restores them after
/// a restart (ScheduledNotificationBootReceiver in AndroidManifest.xml).
class ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _init;

  /// Called when a reminder is tapped while the app runs.
  void Function(int baniId)? onOpenBani;

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  static bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<void> init() => _init ??= _doInit();

  Future<void> _doInit() async {
    tzdata.initializeTimeZones();
    await _setLocalTimeZone();
    // Permissions are asked only when the user turns reminders on.
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_reminder'),
        iOS: darwin,
        macOS: darwin,
      ),
      onDidReceiveNotificationResponse: (response) {
        final id = DailyReminders.baniIdFromPayload(response.payload);
        if (id != null) onOpenBani?.call(id);
      },
    );
  }

  Future<void> _setLocalTimeZone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
      return;
    } catch (e) {
      print('${AppConstants.logTag} REMINDERS: time zone lookup failed: $e');
    }
    // Fallback: any zone with today's offset, so reminders still ring at local time.
    final offset = DateTime.now().timeZoneOffset;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.timeZone(now).offset == offset) {
        tz.setLocalLocation(loc);
        return;
      }
    }
  }

  /// The Bani to open if the app was started by tapping a reminder.
  Future<int?> launchBaniId() async {
    await init();
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return DailyReminders.baniIdFromPayload(details!.notificationResponse?.payload);
  }

  /// Asks for notification permission (Android 13+, iOS, macOS). True if allowed.
  Future<bool> requestPermission() async {
    await init();
    if (_isAndroid) {
      // Below Android 13 there is no prompt: check the app's notification setting.
      return await _android?.requestNotificationsPermission() ?? await _android?.areNotificationsEnabled() ?? true;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final mac = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
    final granted = await ios?.requestPermissions(alert: true, sound: true, badge: false) ??
        await mac?.requestPermissions(alert: true, sound: true, badge: false);
    return granted ?? false;
  }

  /// Android 12+: whether reminders can ring at the exact minute. Without the
  /// "Alarms & reminders" permission Android may deliver them a few minutes late.
  Future<bool> canBeExact() async {
    if (!_isAndroid) return true;
    await init();
    return await _android?.canScheduleExactNotifications() ?? true;
  }

  /// Opens Android's "Alarms & reminders" setting for this app.
  Future<void> requestExact() async {
    if (!_isAndroid) return;
    await init();
    await _android?.requestExactAlarmsPermission();
  }

  /// Replaces all scheduled reminders with the next [DailyReminders.daysAhead] days.
  Future<void> scheduleAll() async {
    await init();
    await cancelAll();
    final mode = await canBeExact() ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = tz.TZDateTime.now(tz.local);
    var count = 0;
    for (var s = 0; s < DailyReminders.slots.length; s++) {
      final slot = DailyReminders.slots[s];
      var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, slot.hour, slot.minute);
      if (!at.isAfter(now)) at = _nextDay(at, slot);
      for (var offset = 0; offset < DailyReminders.daysAhead; offset++) {
        final text = slot.textFor(DailyReminders.dayNumber(at.year, at.month, at.day));
        await _plugin.zonedSchedule(
          id: DailyReminders.notificationId(s, offset),
          scheduledDate: at,
          title: slot.title,
          body: text.line,
          payload: '${DailyReminders.payloadPrefix}${slot.baniId}',
          androidScheduleMode: mode,
          notificationDetails: _details(slot, text.line, text.nudge),
        );
        count++;
        at = _nextDay(at, slot);
      }
    }
    print('${AppConstants.logTag} REMINDERS: scheduled $count (${mode.name}, ${tz.local.name})');
  }

  /// Same time on the next calendar day (correct across daylight-saving changes).
  tz.TZDateTime _nextDay(tz.TZDateTime at, ReminderSlot slot) =>
      tz.TZDateTime(tz.local, at.year, at.month, at.day + 1, slot.hour, slot.minute);

  Future<void> cancelAll() async {
    await init();
    for (var s = 0; s < DailyReminders.slots.length; s++) {
      for (var offset = 0; offset < DailyReminders.daysAhead; offset++) {
        await _plugin.cancel(id: DailyReminders.notificationId(s, offset));
      }
    }
  }

  /// TEMP (test builds only, see About): shows reminder [slotIndex] after [delay]
  /// with the text of [day], so its look and tap can be checked without waiting.
  Future<void> showTest(int slotIndex, int day, {Duration delay = const Duration(seconds: 10)}) async {
    await init();
    final slot = DailyReminders.slots[slotIndex];
    final text = slot.textFor(day);
    await Future<void>.delayed(delay);
    await _plugin.show(
      id: 7999,
      title: slot.title,
      body: text.line,
      payload: '${DailyReminders.payloadPrefix}${slot.baniId}',
      notificationDetails: _details(slot, text.line, text.nudge),
    );
  }

  NotificationDetails _details(ReminderSlot slot, String line, String nudge) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'daily_path_reminders',
        'Daily Path reminders',
        channelDescription: 'Amritvela, Sukhmani Sahib, Rehras Sahib and Sohila Sahib',
        icon: 'ic_stat_reminder',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        color: slot.color,
        subText: slot.baniName,
        ticker: slot.title,
        // Expanded: the Gurbani line, then the nudge.
        styleInformation: BigTextStyleInformation(
          '<b>$line</b><br><br>$nudge',
          htmlFormatBigText: true,
          contentTitle: slot.title,
          summaryText: slot.baniName,
        ),
        actions: [
          AndroidNotificationAction('open', '📖 Start ${slot.baniName}', showsUserInterface: true),
        ],
      ),
      iOS: DarwinNotificationDetails(subtitle: nudge, threadIdentifier: slot.key),
      macOS: DarwinNotificationDetails(subtitle: nudge, threadIdentifier: slot.key),
    );
  }
}
