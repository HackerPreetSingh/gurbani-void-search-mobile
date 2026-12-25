import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/calendar/data/calendar_builtin.g.dart';
import 'package:gurbani_voice_search/features/calendar/domain/calendar_reminders.dart';
import 'package:gurbani_voice_search/features/calendar/domain/nanakshahi_calendar.dart';

void main() {
  final calendar = NanakshahiCalendar.fromJson(jsonDecode(builtInCalendarJson) as Map<String, dynamic>);

  test('built-in calendar: Sammat 558, 12 months without gaps', () {
    expect(calendar.years.first.sammat, 558);
    expect(calendar.firstDay, DateTime(2026, 3, 14));
    expect(calendar.lastDay, DateTime(2027, 3, 14));
    final months = calendar.months;
    for (var i = 1; i < months.length; i++) {
      expect(months[i].start, addDays(months[i - 1].end, 1), reason: months[i].en);
    }
  });

  test('Nanakshahi dates (SGPC Jantri 558)', () {
    expect(calendar.dateOf(DateTime(2026, 3, 14))!.en, '1 Chet');
    expect(calendar.dateOf(DateTime(2026, 4, 13))!.en, '31 Chet');
    expect(calendar.dateOf(DateTime(2026, 8, 16))!.en, '32 Sawan');
    expect(calendar.dateOf(DateTime(2026, 12, 28))!.pa, '੧੩ ਪੋਹ');
    expect(calendar.dateOf(DateTime(2027, 3, 14))!.en, '30 Phagun');
    expect(calendar.dateOf(DateTime(2027, 3, 15)), isNull);
    expect(gurmukhiNumber(558), '੫੫੮');
  });

  test('known occasions fall on the right days', () {
    String? on(DateTime d, String en) => calendar.occasionsOn(d).where((o) => o.en.contains(en)).firstOrNull?.en;
    expect(on(DateTime(2026, 11, 24), 'Sri Guru Nanak Dev Ji'), isNotNull); // Parkash Gurpurab
    expect(on(DateTime(2026, 12, 28), 'Chhote Sahibzade'), isNotNull);
    expect(on(DateTime(2027, 1, 15), 'Parkash Gurpurab, Sri Guru Gobind Singh'), isNotNull);
    expect(on(DateTime(2026, 11, 8), 'Bandi Chhor'), isNotNull);
    // A 2-day Jor Mela is on both days.
    expect(on(DateTime(2026, 10, 7), 'Bir Baba Buddha'), isNotNull);
    expect(on(DateTime(2026, 10, 8), 'Bir Baba Buddha'), isNotNull);
  });

  test('reminders: the 2 days before and the day itself, one notification per day', () {
    final notices = CalendarReminders.plan(calendar, DateTime(2026, 12, 20), CalendarReminderMode.all, window: 10);
    final dec26 = notices.firstWhere((n) => n.day == DateTime(2026, 12, 26));
    expect(dec26.lines.any((l) => l.startsWith('In 2 days') && l.contains('ਛੋਟੇ ਸਾਹਿਬਜ਼ਾਦੇ')), isTrue);
    final dec28 = notices.firstWhere((n) => n.day == DateTime(2026, 12, 28));
    expect(dec28.title, startsWith('Today: Shaheedi Dihara, Chhote Sahibzade'));
    expect(notices.map((n) => n.day).toSet().length, notices.length);

    final gurpurabs = CalendarReminders.plan(
      calendar,
      DateTime(2026, 11, 20),
      CalendarReminderMode.gurpurabs,
      window: 6,
    );
    expect(gurpurabs.map((n) => n.day.day), [22, 23, 24]); // Guru Nanak Dev Ji, 24 Nov
    expect(CalendarReminders.plan(calendar, DateTime(2026, 11, 20), CalendarReminderMode.off), isEmpty);
  });
}
