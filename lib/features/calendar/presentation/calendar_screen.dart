import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

import '../../reminders/data/reminder_scheduler.dart';
import '../../settings/presentation/display_settings_notifier.dart';
import '../data/calendar_repository.dart';
import '../domain/calendar_reminders.dart';
import '../domain/nanakshahi_calendar.dart';
import 'calendar_reminders_notifier.dart';

/// Colour of each kind of occasion (dot, list stripe, day background).
Color kindColor(OccasionKind kind, ColorScheme cs) => switch (kind) {
  OccasionKind.gurpurab => const Color(0xFFF57C00),
  OccasionKind.historic => cs.primary,
  OccasionKind.bhagat => const Color(0xFF2E7D32),
  OccasionKind.other => cs.outline,
};

/// Calendar tab: the SGPC Nanakshahi calendar (Jantri) month by month, with both dates,
/// every Gurpurab and historic day, Sangrand, Puranmashi and Masya. Opens at this month.
/// The bell sets reminders (3 days before each occasion).
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

/// One row of the (lazy) list: legend, Today card, a month, footer.
sealed class _Row {
  const _Row();
}

class _LegendRow extends _Row {
  const _LegendRow();
}

class _TodayRow extends _Row {
  const _TodayRow();
}

class _MonthRow extends _Row {
  const _MonthRow(this.month);
  final NanakshahiMonth month;
}

class _FooterRow extends _Row {
  const _FooterRow();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  // Only the months on screen are built (all 12 at once lagged on the web and Apple devices).
  final _scrollController = ScrollController();
  final _listController = ListController();
  int _todayRow = 0;
  bool _scrolledOnce = false;

  @override
  void dispose() {
    _scrollController.dispose();
    _listController.dispose();
    super.dispose();
  }

  /// The "Today" card sits just above this month (or at the top outside the published years).
  List<_Row> _rows(NanakshahiCalendar calendar, NanakshahiMonth? thisMonth) => [
    const _LegendRow(),
    if (thisMonth == null) const _TodayRow(),
    for (final month in calendar.months) ...[if (month == thisMonth) const _TodayRow(), _MonthRow(month)],
    const _FooterRow(),
  ];

  void _scrollToToday({bool animate = true}) {
    if (!_listController.isAttached || !_scrollController.hasClients) return;
    if (animate) {
      _listController.animateToItem(
        index: _todayRow,
        scrollController: _scrollController,
        alignment: 0,
        duration: (_) => const Duration(milliseconds: 350),
        curve: (_) => Curves.easeOut,
      );
    } else {
      _listController.jumpToItem(index: _todayRow, scrollController: _scrollController, alignment: 0);
    }
  }

  Future<void> _showReminders() async {
    final current = ref.read(calendarRemindersProvider).value ?? CalendarReminderMode.off;
    final picked = await showDialog<CalendarReminderMode>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Calendar reminders'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('A notification at 7 am on the 2 days before an occasion and on the day itself.'),
          ),
          for (final mode in CalendarReminderMode.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, mode),
              child: Row(
                children: [
                  Icon(
                    mode == current ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(mode.label)),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked == null || picked == current || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = await ref.read(calendarRemindersProvider.notifier).setMode(picked);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error ??
              (picked == CalendarReminderMode.off ? 'Calendar reminders are off.' : 'Calendar reminders are on 🙏'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBold = watchAppTextBold(ref);
    final calendarAsync = ref.watch(calendarProvider);
    final reminders = ref.watch(calendarRemindersProvider).value ?? CalendarReminderMode.off;
    final calendar = calendarAsync.value;
    final today = dayOf(DateTime.now());
    final thisMonth = calendar?.monthOf(today);

    final rows = calendar == null ? const <_Row>[] : _rows(calendar, thisMonth);
    _todayRow = rows.indexWhere((r) => r is _TodayRow);
    if (calendar != null && !_scrolledOnce) {
      _scrolledOnce = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToToday(animate: false));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Calendar'),
            Text('Nanakshahi · SGPC Jantri', style: TextStyle(fontSize: 13)),
          ],
        ),
        actions: [
          IconButton(tooltip: 'Today', icon: const Icon(Icons.today), onPressed: _scrollToToday),
          if (ReminderScheduler.isSupported)
            IconButton(
              tooltip: 'Reminders',
              icon: Icon(reminders == CalendarReminderMode.off ? Icons.notifications_none : Icons.notifications_active),
              onPressed: _showReminders,
            ),
        ],
      ),
      body: calendar != null
          ? LayoutBuilder(
              builder: (context, constraints) => Scrollbar(
                controller: _scrollController,
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverPadding(
                      // At most 720 wide, centred.
                      padding: EdgeInsets.fromLTRB(
                        ((constraints.maxWidth - 720) / 2).clamp(0, double.infinity),
                        0,
                        ((constraints.maxWidth - 720) / 2).clamp(0, double.infinity),
                        24,
                      ),
                      sliver: SuperSliverList.builder(
                        listController: _listController,
                        itemCount: rows.length,
                        itemBuilder: (context, i) => switch (rows[i]) {
                          _LegendRow() => const _Legend(),
                          _TodayRow() => _TodayCard(calendar: calendar, today: today, isBold: isBold),
                          _MonthRow(:final month) => RepaintBoundary(
                            child: _MonthSection(calendar: calendar, month: month, today: today, isBold: isBold),
                          ),
                          _FooterRow() => _Footer(calendar: calendar),
                        },
                      ),
                    ),
                  ],
                ),
              ),
            )
          : calendarAsync.hasError
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('The calendar could not be loaded (${calendarAsync.error}).', textAlign: TextAlign.center),
              ),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.calendar, required this.today, required this.isBold});

  final NanakshahiCalendar calendar;
  final DateTime today;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ns = calendar.dateOf(today);
    final todays = calendar.occasionsOn(today);
    final coming = calendar.upcoming(addDays(today, 1), count: 3);
    final small = TextStyle(
      fontSize: 13,
      color: cs.onSurfaceVariant,
      fontWeight: isBold ? boldWeight : FontWeight.normal,
    );
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      color: Theme.of(context).brightness == Brightness.dark
          ? cs.surfaceContainer
          : cs.primaryContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(DateFormat('EEEE, d MMMM yyyy').format(today), style: small),
            const SizedBox(height: 4),
            if (ns != null)
              Text(
                '${ns.pa} ${gurmukhiNumber(ns.sammat)}  ·  ${ns.en} ${ns.sammat}',
                style: TextStyle(fontSize: 22, fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
              )
            else
              Text(
                today.isAfter(calendar.lastDay)
                    ? 'The calendar for the new Sammat (from March) is not published yet.'
                    : 'Today is before the first Sammat in this calendar.',
                style: TextStyle(fontSize: 15, fontWeight: isBold ? boldWeight : FontWeight.w600),
              ),
            for (final o in todays) ...[
              const SizedBox(height: 10),
              _OccasionLine(occasion: o, calendar: calendar, isBold: isBold, prefix: 'Today'),
            ],
            if (coming.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Coming up', style: small),
              for (final o in coming) ...[
                const SizedBox(height: 8),
                _OccasionLine(
                  occasion: o,
                  calendar: calendar,
                  isBold: isBold,
                  prefix: '${CalendarReminders.when(today, o.date)} · ${DateFormat('EEE d MMM').format(o.date)}',
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Coloured dot + Gurmukhi name + English name (and a small prefix line).
class _OccasionLine extends StatelessWidget {
  const _OccasionLine({required this.occasion, required this.calendar, required this.isBold, this.prefix});

  final CalendarOccasion occasion;
  final NanakshahiCalendar calendar;
  final bool isBold;
  final String? prefix;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6, right: 10),
          child: Icon(Icons.circle, size: 10, color: kindColor(occasion.kind, cs)),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (prefix != null)
                Text(
                  prefix!,
                  style: TextStyle(
                    fontSize: 12,
                    color: cs.onSurfaceVariant,
                    fontWeight: isBold ? boldWeight : FontWeight.normal,
                  ),
                ),
              Text(occasion.pa, style: TextStyle(fontSize: 16, fontWeight: isBold ? boldWeight : FontWeight.w600)),
              Text(
                occasion.en,
                style: TextStyle(
                  fontSize: 13,
                  color: cs.onSurfaceVariant,
                  fontWeight: isBold ? boldWeight : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final style = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    Widget item(Widget icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 4),
        Text(text, style: style),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Wrap(
        spacing: 14,
        runSpacing: 4,
        children: [
          for (final k in OccasionKind.values) item(Icon(Icons.circle, size: 10, color: kindColor(k, cs)), k.label),
          item(Icon(Icons.circle, size: 10, color: Colors.amber.shade600), 'Puranmashi'),
          item(Icon(Icons.circle_outlined, size: 10, color: cs.onSurfaceVariant), 'Masya'),
        ],
      ),
    );
  }
}

class _MonthSection extends StatelessWidget {
  const _MonthSection({required this.calendar, required this.month, required this.today, required this.isBold});

  final NanakshahiCalendar calendar;
  final NanakshahiMonth month;
  final DateTime today;
  final bool isBold;

  static final _short = DateFormat('d MMM');
  static final _long = DateFormat('d MMM yyyy');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final occasions = calendar.occasionsStartingIn(month);
    final small = TextStyle(
      fontSize: 12.5,
      color: cs.onSurfaceVariant,
      fontWeight: isBold ? boldWeight : FontWeight.normal,
    );
    String days(List<DateTime> list) => list.map(_short.format).join(', ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${month.pa} · ${month.en}',
                style: TextStyle(fontSize: 22, fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
              ),
              const Spacer(),
              Text('Sammat ${month.sammat}', style: small),
            ],
          ),
          const SizedBox(height: 2),
          Text('${_short.format(month.start)} – ${_long.format(month.end)}  ·  ${month.days} days', style: small),
          Text(
            'Sangrand ${_short.format(month.start)}  ·  Puranmashi ${days(month.puranmashi)}  ·  Masya ${days(month.masya)}',
            style: small,
          ),
          const SizedBox(height: 8),
          _MonthGrid(calendar: calendar, month: month, today: today, isBold: isBold),
          const SizedBox(height: 6),
          for (final o in occasions) _OccasionRow(occasion: o, month: month, today: today, isBold: isBold),
          const Divider(height: 24),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.calendar, required this.month, required this.today, required this.isBold});

  final NanakshahiCalendar calendar;
  final NanakshahiMonth month;
  final DateTime today;
  final bool isBold;

  static const _weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lead = month.start.weekday % 7; // Sunday first
    final cells = <Widget>[
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var d = 0; d < month.days; d++)
        _DayCell(
          calendar: calendar,
          month: month,
          date: addDays(month.start, d),
          day: d + 1,
          isToday: addDays(month.start, d) == today,
          isBold: isBold,
        ),
    ];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox.shrink());
    }
    return Column(
      children: [
        Row(
          children: [
            for (final w in _weekdays)
              Expanded(
                child: Center(
                  child: Text(w, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var r = 0; r < cells.length; r += 7)
          Row(
            children: [
              for (final c in cells.sublist(r, r + 7)) Expanded(child: AspectRatio(aspectRatio: 0.95, child: c)),
            ],
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.calendar,
    required this.month,
    required this.date,
    required this.day,
    required this.isToday,
    required this.isBold,
  });

  final NanakshahiCalendar calendar;
  final NanakshahiMonth month;
  final DateTime date;
  final int day;
  final bool isToday;
  final bool isBold;

  static final _dayMonth = DateFormat('d MMM');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final occasions = calendar.occasionsOn(date);
    final main = occasions.isEmpty ? null : occasions.reduce((a, b) => a.kind.index <= b.kind.index ? a : b);
    final isPuranmashi = month.puranmashi.contains(date);
    final isMasya = month.masya.contains(date);
    final color = main == null ? null : kindColor(main.kind, cs);
    // Plain box + tap (no Material/InkWell per day: lighter on the web and Apple devices).
    return Padding(
      padding: const EdgeInsets.all(2),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _showDay(context),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color?.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(8),
            border: isToday ? Border.all(color: cs.primary, width: 2) : null,
          ),
          // One text block for both numbers (half the text layouts); the moon dot is a plain circle.
          child: Stack(
            children: [
              Center(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: gurmukhiNumber(day),
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.1,
                          color: color,
                          fontWeight: main != null || isToday
                              ? (isBold ? strongBoldWeight : FontWeight.bold)
                              : (isBold ? boldWeight : FontWeight.w500),
                        ),
                      ),
                      TextSpan(
                        text: '\n${date.day == 1 || day == 1 ? _dayMonth.format(date) : '${date.day}'}',
                        style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
              ),
              if (isPuranmashi || isMasya)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isPuranmashi ? Colors.amber.shade600 : null,
                      border: isMasya ? Border.all(color: cs.onSurfaceVariant, width: 1.2) : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDay(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ns = calendar.dateOf(date);
    final occasions = calendar.occasionsOn(date);
    final notes = [
      if (date == month.start) 'Sangrand',
      if (month.puranmashi.contains(date)) 'Puranmashi',
      if (month.masya.contains(date)) 'Masya',
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('EEEE, d MMMM yyyy').format(date),
                style: TextStyle(fontSize: 18, fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
              ),
              if (ns != null)
                Text(
                  '${ns.pa} ${gurmukhiNumber(ns.sammat)}  ·  ${ns.en}, Sammat ${ns.sammat}',
                  style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
                ),
              if (notes.isNotEmpty) Text(notes.join(' · '), style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant)),
              const SizedBox(height: 12),
              if (occasions.isEmpty)
                Text('No Gurpurab or historic day.', style: TextStyle(color: cs.onSurfaceVariant))
              else
                for (final o in occasions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _OccasionLine(occasion: o, calendar: calendar, isBold: isBold, prefix: o.kind.label),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One occasion in the month's list: date column, names, kind colour.
class _OccasionRow extends StatelessWidget {
  const _OccasionRow({required this.occasion, required this.month, required this.today, required this.isBold});

  final CalendarOccasion occasion;
  final NanakshahiMonth month;
  final DateTime today;
  final bool isBold;

  static final _monthDay = DateFormat('MMM, EEE');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final o = occasion;
    final first = daysBetween(month.start, o.date) + 1;
    final nsDay = o.days > 1 ? '${gurmukhiNumber(first)}-${gurmukhiNumber(first + o.days - 1)}' : gurmukhiNumber(first);
    final gregDay = o.days > 1 ? '${o.date.day}-${o.lastDate.day}' : '${o.date.day}';
    final past = o.lastDate.isBefore(today);
    // Colour stripe as a left border (no IntrinsicHeight: it measures every row twice).
    return Opacity(
      opacity: past ? 0.6 : 1,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.only(left: 10),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: kindColor(o.kind, cs), width: 4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 64,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    gregDay,
                    style: TextStyle(fontSize: 17, fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
                  ),
                  Text(_monthDay.format(o.date), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                  Text('$nsDay ${month.pa}', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(o.pa, style: TextStyle(fontSize: 16, fontWeight: isBold ? boldWeight : FontWeight.w600)),
                  Text(
                    o.en,
                    style: TextStyle(
                      fontSize: 13,
                      color: cs.onSurfaceVariant,
                      fontWeight: isBold ? boldWeight : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.calendar});

  final NanakshahiCalendar calendar;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Text(
        'Dates from the Nanakshahi Jantri of the Shiromani Gurdwara Parbandhak Committee '
        '(Sammat ${calendar.years.map((y) => y.sammat).join(', ')}). '
        'The calendar for each new Sammat is added in March.',
        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
      ),
    );
  }
}
