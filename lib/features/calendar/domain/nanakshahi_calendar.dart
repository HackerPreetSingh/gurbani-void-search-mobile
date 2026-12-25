/// The Nanakshahi calendar as published by SGPC (Jantri), one Sammat per year.
/// Built from tool/calendar/sammat_*.txt by bin/build_calendar.dart.
///
/// All dates are plain local calendar days (`DateTime(y, m, d)`, midnight).
library;

enum OccasionKind {
  gurpurab('Gurpurab', 'ਗੁਰਪੁਰਬ'),
  historic('Historic day', 'ਇਤਿਹਾਸਕ ਦਿਹਾੜਾ'),
  bhagat('Bhagat Sahiban', 'ਭਗਤ ਸਾਹਿਬਾਨ'),
  other('Other day', 'ਹੋਰ ਦਿਹਾੜਾ');

  const OccasionKind(this.label, this.labelPa);
  final String label;
  final String labelPa;

  static OccasionKind parse(String? s) => switch (s) {
    'gurpurab' => gurpurab,
    'historic' => historic,
    'bhagat' => bhagat,
    _ => other,
  };
}

/// A plain day (midnight, local) for [d].
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// [d] plus [n] calendar days (safe across daylight-saving changes).
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Whole days from [a] to [b] (both plain days).
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime _parseDay(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

const _gurmukhiDigits = ['੦', '੧', '੨', '੩', '੪', '੫', '੬', '੭', '੮', '੯'];

/// 13 -> '੧੩'
String gurmukhiNumber(int n) => '$n'.split('').map((c) => _gurmukhiDigits[int.parse(c)]).join();

class CalendarOccasion {
  const CalendarOccasion({
    required this.date,
    required this.days,
    required this.kind,
    required this.pa,
    required this.en,
  });

  /// First day.
  final DateTime date;

  /// Number of days (a Jor Mela can last 2-3 days), usually 1.
  final int days;
  final OccasionKind kind;

  /// Name as in the Jantri (Gurmukhi).
  final String pa;
  final String en;

  DateTime get lastDate => addDays(date, days - 1);

  bool isOn(DateTime day) {
    final d = dayOf(day);
    return !d.isBefore(date) && !d.isAfter(lastDate);
  }

  factory CalendarOccasion.fromJson(Map<String, dynamic> j) => CalendarOccasion(
    date: _parseDay(j['date'] as String),
    days: (j['days'] as num?)?.toInt() ?? 1,
    kind: OccasionKind.parse(j['kind'] as String?),
    pa: j['pa'] as String,
    en: j['en'] as String? ?? '',
  );
}

class NanakshahiMonth {
  const NanakshahiMonth({
    required this.sammat,
    required this.index,
    required this.pa,
    required this.en,
    required this.start,
    required this.days,
    required this.masya,
    required this.puranmashi,
  });

  final int sammat;

  /// 0 = Chet .. 11 = Phagun.
  final int index;
  final String pa;
  final String en;

  /// First day (Sangrand).
  final DateTime start;
  final int days;
  final List<DateTime> masya;
  final List<DateTime> puranmashi;

  DateTime get end => addDays(start, days - 1);

  bool contains(DateTime day) {
    final d = dayOf(day);
    return !d.isBefore(start) && !d.isAfter(end);
  }
}

class NanakshahiYear {
  const NanakshahiYear({required this.sammat, required this.source, required this.months, required this.occasions});

  final int sammat;
  final String source;
  final List<NanakshahiMonth> months;
  final List<CalendarOccasion> occasions;

  factory NanakshahiYear.fromJson(Map<String, dynamic> j) {
    final sammat = (j['sammat'] as num).toInt();
    final months = <NanakshahiMonth>[];
    final list = (j['months'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < list.length; i++) {
      final m = list[i];
      months.add(
        NanakshahiMonth(
          sammat: sammat,
          index: i,
          pa: m['pa'] as String,
          en: m['en'] as String,
          start: _parseDay(m['start'] as String),
          days: (m['days'] as num).toInt(),
          masya: [for (final d in (m['masya'] as List? ?? const [])) _parseDay(d as String)],
          puranmashi: [for (final d in (m['puranmashi'] as List? ?? const [])) _parseDay(d as String)],
        ),
      );
    }
    return NanakshahiYear(
      sammat: sammat,
      source: j['source'] as String? ?? '',
      months: months,
      occasions: [for (final e in (j['events'] as List).cast<Map<String, dynamic>>()) CalendarOccasion.fromJson(e)]
        ..sort((a, b) => a.date.compareTo(b.date)),
    );
  }
}

/// A day in the Nanakshahi calendar: 13 Poh 558.
class NanakshahiDate {
  const NanakshahiDate(this.month, this.day);
  final NanakshahiMonth month;
  final int day;

  int get sammat => month.sammat;

  /// '੧੩ ਪੋਹ'
  String get pa => '${gurmukhiNumber(day)} ${month.pa}';

  /// '13 Poh'
  String get en => '$day ${month.en}';
}

class NanakshahiCalendar {
  NanakshahiCalendar({required this.version, required this.years});

  final int version;
  final List<NanakshahiYear> years;

  factory NanakshahiCalendar.fromJson(Map<String, dynamic> j) {
    final years = [for (final y in (j['years'] as List).cast<Map<String, dynamic>>()) NanakshahiYear.fromJson(y)]
      ..sort((a, b) => a.sammat.compareTo(b.sammat));
    if (years.isEmpty || years.any((y) => y.months.length != 12)) {
      throw const FormatException('Calendar: every Sammat needs 12 months');
    }
    return NanakshahiCalendar(version: (j['version'] as num).toInt(), years: years);
  }

  // Worked out once (the Calendar tab asks for every day of the year).
  late final List<NanakshahiMonth> months = List.unmodifiable([for (final y in years) ...y.months]);

  late final List<CalendarOccasion> occasions = List.unmodifiable([for (final y in years) ...y.occasions]);

  late final Map<DateTime, List<CalendarOccasion>> _byDay = () {
    final map = <DateTime, List<CalendarOccasion>>{};
    for (final o in occasions) {
      for (var d = 0; d < o.days; d++) {
        (map[addDays(o.date, d)] ??= []).add(o);
      }
    }
    return map;
  }();

  late final Map<NanakshahiMonth, List<CalendarOccasion>> _byMonth = {
    for (final m in months)
      m: [
        for (final o in occasions)
          if (m.contains(o.date)) o,
      ],
  };

  /// Occasions whose first day is in [month].
  List<CalendarOccasion> occasionsStartingIn(NanakshahiMonth month) => _byMonth[month] ?? const [];

  DateTime get firstDay => years.first.months.first.start;
  DateTime get lastDay => years.last.months.last.end;

  bool covers(DateTime day) {
    final d = dayOf(day);
    return !d.isBefore(firstDay) && !d.isAfter(lastDay);
  }

  NanakshahiMonth? monthOf(DateTime day) {
    for (final m in months) {
      if (m.contains(day)) return m;
    }
    return null;
  }

  /// The Nanakshahi date of [day], or null outside the published years.
  NanakshahiDate? dateOf(DateTime day) {
    final m = monthOf(day);
    return m == null ? null : NanakshahiDate(m, daysBetween(m.start, dayOf(day)) + 1);
  }

  /// Occasions on [day] (also the 2nd/3rd day of a longer Jor Mela).
  List<CalendarOccasion> occasionsOn(DateTime day) => _byDay[dayOf(day)] ?? const [];

  /// Occasions starting from [from] (inclusive) up to [days] days later (exclusive).
  List<CalendarOccasion> startingBetween(DateTime from, int days) {
    final a = dayOf(from), b = addDays(a, days);
    return [
      for (final o in occasions)
        if (!o.date.isBefore(a) && o.date.isBefore(b)) o,
    ];
  }

  /// The next occasions from [from] on (today's included), up to [count].
  List<CalendarOccasion> upcoming(DateTime from, {int count = 3, Set<OccasionKind>? kinds}) {
    final a = dayOf(from);
    return occasions
        .where((o) => !o.lastDate.isBefore(a) && (kinds == null || kinds.contains(o.kind)))
        .take(count)
        .toList();
  }
}
