import 'package:intl/intl.dart';

import 'nanakshahi_calendar.dart';

/// Calendar reminders: which occasions (Calendar tab, bell button).
enum CalendarReminderMode {
  off('Off'),
  gurpurabs('Gurpurabs only'),
  all('Gurpurabs, historic days and Bhagat Sahiban');

  const CalendarReminderMode(this.label);
  final String label;

  static CalendarReminderMode parse(String? s) => values.firstWhere((m) => m.name == s, orElse: () => off);

  Set<OccasionKind> get kinds => switch (this) {
    off => const {},
    gurpurabs => const {OccasionKind.gurpurab},
    all => const {OccasionKind.gurpurab, OccasionKind.historic, OccasionKind.bhagat},
  };
}

/// One notification (one per day; it lists every occasion of the next days).
class CalendarNotice {
  const CalendarNotice({
    required this.offset,
    required this.day,
    required this.title,
    required this.body,
    required this.lines,
  });

  /// Days after the first scheduled day (part of the notification id).
  final int offset;

  /// The day it rings (at [CalendarReminders.hour]).
  final DateTime day;
  final String title;

  /// Short text (one occasion, Gurmukhi).
  final String body;

  /// Expanded text: one line per occasion.
  final List<String> lines;
}

abstract final class CalendarReminders {
  /// Reminders ring on the 2 days before an occasion and on the day itself.
  static const daysBefore = 2;

  /// Local time they ring.
  static const hour = 7;
  static const minute = 0;

  /// How far ahead they are scheduled (topped up when the app is opened).
  static const windowDays = 45;

  /// Notification ids 8000.. (daily Path reminders use 7000..7999).
  static const baseId = 8000;

  /// Tapping one opens the Calendar tab.
  static const payload = 'calendar';

  static final _dayFormat = DateFormat('EEE d MMM');

  static String when(DateTime ringDay, DateTime occasionDay) => switch (daysBetween(ringDay, occasionDay)) {
    0 => 'Today',
    1 => 'Tomorrow',
    final n => 'In $n days',
  };

  /// The notifications for [windowDays] days from [today] (today's only if [hour] has not passed:
  /// the scheduler skips times in the past).
  static List<CalendarNotice> plan(
    NanakshahiCalendar calendar,
    DateTime today,
    CalendarReminderMode mode, {
    int window = windowDays,
  }) {
    final kinds = mode.kinds;
    if (kinds.isEmpty) return const [];
    final notices = <CalendarNotice>[];
    final first = dayOf(today);
    for (var offset = 0; offset < window; offset++) {
      final day = addDays(first, offset);
      final coming = calendar.startingBetween(day, daysBefore + 1).where((o) => kinds.contains(o.kind)).toList();
      if (coming.isEmpty) continue;
      final lead = coming.first;
      final more = coming.length > 1 ? ' (+${coming.length - 1} more)' : '';
      notices.add(
        CalendarNotice(
          offset: offset,
          day: day,
          title: '${when(day, lead.date)}: ${lead.en}$more',
          body: lead.pa,
          lines: [
            for (final o in coming)
              '${when(day, o.date)}, ${_dayFormat.format(o.date)}'
                  '${calendar.dateOf(o.date) == null ? '' : ' (${calendar.dateOf(o.date)!.pa})'}: ${o.pa}',
          ],
        ),
      );
    }
    return notices;
  }
}
