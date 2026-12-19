import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/reminders/domain/daily_reminders.dart';

void main() {
  test('opens Japji, Sukhmani, Rehras and Sohila Sahib', () {
    expect([for (final s in DailyReminders.slots) s.baniId], [2, 31, 21, 23]);
  });

  test('notification ids are unique and fit the iOS limit of 64', () {
    final ids = {
      for (var s = 0; s < DailyReminders.slots.length; s++)
        for (var d = 0; d < DailyReminders.daysAhead; d++) DailyReminders.notificationId(s, d),
    };
    expect(ids.length, DailyReminders.slots.length * DailyReminders.daysAhead);
    expect(ids.length, lessThanOrEqualTo(64));
  });

  test('payload round trip', () {
    expect(DailyReminders.baniIdFromPayload('${DailyReminders.payloadPrefix}31'), 31);
    expect(DailyReminders.baniIdFromPayload('other'), isNull);
    expect(DailyReminders.baniIdFromPayload(null), isNull);
  });

  test('text changes from one day to the next', () {
    for (final slot in DailyReminders.slots) {
      final day = DailyReminders.dayNumber(2026, 12, 19);
      final texts = {for (var d = 0; d < 7; d++) slot.textFor(day + d)};
      expect(texts.length, 7, reason: slot.key);
      for (final line in slot.lines) {
        expect(line.endsWith('॥'), isTrue, reason: line);
      }
    }
  });
}
