import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router/app_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../calendar/domain/calendar_reminders.dart';
import '../../../core/di/core_providers.dart';
import '../../settings/data/sources/settings_data_source.dart';
import '../data/reminder_scheduler.dart';
import 'reminders_prompt_dialog.dart';

/// Tapping a reminder opens its Bani; a Calendar reminder opens the Calendar tab.
final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => ReminderScheduler()
    ..onOpenBani = (baniId) {
      ref.read(appRouterProvider).push('/nitnem/$baniId');
    }
    ..onOpenPayload = (payload) {
      if (payload == CalendarReminders.payload) ref.read(appRouterProvider).go(AppRoute.calendar);
    },
);

/// The single "Daily Path reminders" switch (About page).
class DailyRemindersNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    if (!ReminderScheduler.isSupported) return false;
    // Off until the user said yes (first start asks, see startDailyReminders).
    return await ref.watch(settingsDataSourceProvider).getDailyRemindersChoice() ?? false;
  }

  /// Turns reminders on (asks for permission first) or off. Returns a message
  /// for the user when that did not work, else null.
  Future<String?> setEnabled(bool on) async {
    final scheduler = ref.read(reminderSchedulerProvider);
    final settings = ref.read(settingsDataSourceProvider);
    try {
      if (on) {
        if (!await scheduler.requestPermission()) {
          return 'Notifications are turned off for Gurbani Sagar. Allow them in your phone Settings, then try again.';
        }
        await settings.saveDailyRemindersEnabled(true);
        await scheduler.scheduleAll();
        await settings.saveRemindersScheduledOn(await _stamp(scheduler));
        state = const AsyncData(true);
      } else {
        await settings.saveDailyRemindersEnabled(false);
        state = const AsyncData(false);
        await scheduler.cancelAll();
      }
      return null;
    } catch (e) {
      print('${AppConstants.logTag} REMINDERS: setEnabled($on) failed: $e');
      ref.invalidateSelf(); // show what is really saved
      return 'Could not change the reminders. Please try again.';
    }
  }

  /// Android: after the user allowed exact timing, schedule again with exact times.
  Future<void> requestExactTiming() async {
    final scheduler = ref.read(reminderSchedulerProvider);
    try {
      await scheduler.requestExact();
      ref.invalidate(reminderExactProvider);
      if (state.value == true) {
        await scheduler.scheduleAll();
        await ref.read(settingsDataSourceProvider).saveRemindersScheduledOn(await _stamp(scheduler));
      }
    } catch (e) {
      print('${AppConstants.logTag} REMINDERS: exact timing failed: $e');
    }
  }
}

final dailyRemindersProvider = AsyncNotifierProvider<DailyRemindersNotifier, bool>(DailyRemindersNotifier.new);

/// Android 12+: false when reminders may arrive a few minutes late.
final reminderExactProvider = FutureProvider<bool>((ref) => ref.watch(reminderSchedulerProvider).canBeExact());

/// At app start: opens the Bani of a tapped reminder, and tops the reminders up
/// (they are scheduled 14 days ahead). Scheduled again at most once a day, or
/// at once when exact timing or the time zone changed (Android drops exact
/// reminders when "Alarms & reminders" is turned off).
/// First start: after the welcome screen, a dialog asks whether the user wants
/// them. Yes asks for notification permission (refused = off); No = off.
Future<void> startDailyReminders(WidgetRef ref) async {
  if (!ReminderScheduler.isSupported) return _questionsDone();
  var waitForNote = false; // the note after the question marks the end itself
  try {
    final settings = ref.read(settingsDataSourceProvider);
    final scheduler = ref.read(reminderSchedulerProvider);
    // Also when reminders are off: a reminder still showing opens its Bani.
    final launchBani = await scheduler.launchBaniId();
    if (launchBani != null) ref.read(appRouterProvider).push('/nitnem/$launchBani');

    final choice = await settings.getDailyRemindersChoice();
    if (choice != null) _questionsDone(); // nothing to ask
    if (choice == false) return;
    if (choice == null) {
      // After the welcome screen (~4 s) has gone.
      await Future<void>.delayed(const Duration(seconds: 5));
      // The user may have used the About switch meanwhile: that choice wins.
      if (await settings.getDailyRemindersChoice() != null) return;
      final context = ref.read(appRouterProvider).routerDelegate.navigatorKey.currentContext;
      if (context == null || !context.mounted) return; // asked again next start
      final yes = await showRemindersPromptDialog(context);
      if (yes == null || await settings.getDailyRemindersChoice() != null) return;
      if (!yes) {
        await settings.saveDailyRemindersEnabled(false);
        ref.invalidate(dailyRemindersProvider);
        return;
      }
      final messenger = context.mounted ? ScaffoldMessenger.maybeOf(context) : null;
      final allowed = await scheduler.requestPermission();
      await settings.saveDailyRemindersEnabled(allowed);
      ref.invalidate(dailyRemindersProvider);
      final note = messenger?.showSnackBar(
        SnackBar(
          content: Text(
            allowed
                ? 'Daily Path reminders are on 🙏'
                : 'Notifications are turned off for Gurbani Sagar, so reminders stay off. '
                      'You can turn them on later in About → Settings.',
          ),
        ),
      );
      if (note != null) {
        waitForNote = true;
        note.closed.whenComplete(_questionsDone);
      }
      if (!allowed) return;
    } else {
      await Future<void>.delayed(const Duration(seconds: 3)); // let the app finish loading first
      if (await settings.getRemindersScheduledOn() == await _stamp(scheduler)) return;
      // Turned on before, maybe on another phone (backup restored): this phone may not
      // allow notifications yet. Asks once if needed (no window when already allowed);
      // refused = off, so About shows the truth.
      if (!await scheduler.requestPermission()) {
        await settings.saveDailyRemindersEnabled(false);
        ref.invalidate(dailyRemindersProvider);
        return;
      }
    }
    await scheduler.scheduleAll();
    if (await settings.getDailyRemindersChoice() == false) {
      await scheduler.cancelAll(); // switched off while scheduling
      return;
    }
    await settings.saveRemindersScheduledOn(await _stamp(scheduler));
  } catch (e) {
    print('${AppConstants.logTag} REMINDERS: start failed: $e');
  } finally {
    if (!waitForNote) _questionsDone();
  }
}

final _startQuestions = Completer<void>();

/// Completes when the first-start reminders question is over (the dialog, Android's
/// notification permission window and the note after it), or at once when there is
/// nothing to ask. The bottom bar's one-time slide hint waits for it, so it isn't hidden.
Future<void> get startQuestionsDone => _startQuestions.future;

void _questionsDone() {
  if (!_startQuestions.isCompleted) _startQuestions.complete();
}

/// Today's date plus what the schedule depended on, e.g. '2026-12-19|true|Asia/Kolkata'.
Future<String> _stamp(ReminderScheduler scheduler) async {
  final d = DateTime.now();
  final date = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  return '$date|${await scheduler.conditions()}';
}
