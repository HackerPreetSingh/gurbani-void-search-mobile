import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/di/core_providers.dart';
import '../../settings/data/sources/settings_data_source.dart';
import '../data/reminder_scheduler.dart';

/// Tapping a reminder opens its Bani.
final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => ReminderScheduler()..onOpenBani = (baniId) => ref.read(appRouterProvider).push('/nitnem/$baniId'),
);

/// The single "Daily Path reminders" switch (About page).
class DailyRemindersNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    if (!ReminderScheduler.isSupported) return false;
    return await ref.watch(settingsDataSourceProvider).getDailyRemindersChoice() ?? true; // on by default
  }

  /// Turns reminders on (asks for permission first) or off. Returns a message
  /// for the user when they could not be turned on, else null.
  Future<String?> setEnabled(bool on) async {
    final scheduler = ref.read(reminderSchedulerProvider);
    final settings = ref.read(settingsDataSourceProvider);
    if (on) {
      if (!await scheduler.requestPermission()) {
        return 'Notifications are turned off for Gurbani Sagar. Allow them in your phone Settings, then try again.';
      }
      state = const AsyncData(true);
      await settings.saveDailyRemindersEnabled(true);
      await scheduler.scheduleAll();
      await settings.saveRemindersScheduledOn(_today());
    } else {
      state = const AsyncData(false);
      await settings.saveDailyRemindersEnabled(false);
      await scheduler.cancelAll();
    }
    return null;
  }

  /// Android: after the user allowed exact timing, schedule again with exact times.
  Future<void> requestExactTiming() async {
    final scheduler = ref.read(reminderSchedulerProvider);
    await scheduler.requestExact();
    ref.invalidate(reminderExactProvider);
    if (state.value == true) await scheduler.scheduleAll();
  }
}

final dailyRemindersProvider = AsyncNotifierProvider<DailyRemindersNotifier, bool>(DailyRemindersNotifier.new);

/// Android 12+: false when reminders may arrive a few minutes late.
final reminderExactProvider = FutureProvider<bool>((ref) => ref.watch(reminderSchedulerProvider).canBeExact());

/// At app start: opens the Bani of a tapped reminder, and tops the reminders up
/// (they are scheduled 14 days ahead; done at most once a day, after startup).
/// Reminders are on by default: the first start asks for notification
/// permission once; if it is refused, they are switched off.
Future<void> startDailyReminders(WidgetRef ref) async {
  if (!ReminderScheduler.isSupported) return;
  try {
    final settings = ref.read(settingsDataSourceProvider);
    final choice = await settings.getDailyRemindersChoice();
    if (choice == false) return;
    final scheduler = ref.read(reminderSchedulerProvider);
    if (choice == null) {
      await Future<void>.delayed(const Duration(seconds: 3)); // let the app finish loading first
      final allowed = await scheduler.requestPermission();
      await settings.saveDailyRemindersEnabled(allowed);
      ref.invalidate(dailyRemindersProvider);
      if (!allowed) return;
    } else {
      final launchBani = await scheduler.launchBaniId();
      if (launchBani != null) ref.read(appRouterProvider).push('/nitnem/$launchBani');
      if (await settings.getRemindersScheduledOn() == _today()) return;
      await Future<void>.delayed(const Duration(seconds: 3)); // let the app finish loading first
    }
    await scheduler.scheduleAll();
    await settings.saveRemindersScheduledOn(_today());
  } catch (e) {
    print('${AppConstants.logTag} REMINDERS: start failed: $e');
  }
}

String _today() {
  final d = DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
