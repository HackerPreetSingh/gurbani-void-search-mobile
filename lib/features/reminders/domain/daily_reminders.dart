import 'dart:ui' show Color;

/// One daily reminder: when it rings, which Bani it opens, and the texts it
/// rotates through (a different Gurbani line and nudge each day).
///
/// Every Gurbani line here was checked word for word against
/// shabads_offline.sqlite (2026-12-19).
class ReminderSlot {
  const ReminderSlot({
    required this.key,
    required this.hour,
    required this.minute,
    required this.baniId,
    required this.title,
    required this.baniName,
    required this.color,
    required this.lines,
    required this.nudges,
  });

  final String key;
  final int hour;
  final int minute;

  /// Nitnem DB Bani id opened when the notification is tapped.
  final int baniId;
  final String title;
  final String baniName;

  /// Android accent colour of the notification.
  final Color color;
  final List<String> lines;
  final List<String> nudges;

  /// The text for [day] (days since 1970 in local time): the nudge also skips
  /// ahead after each full round of lines, so the pairs keep changing.
  ({String line, String nudge}) textFor(int day) => (
        line: lines[day % lines.length],
        nudge: nudges[(day + day ~/ lines.length) % nudges.length],
      );
}

abstract final class DailyReminders {
  /// Default times (custom times may come later).
  static const slots = <ReminderSlot>[
    ReminderSlot(
      key: 'amritvela',
      hour: 4,
      minute: 0,
      baniId: 2, // Japji Sahib
      title: '✨ ਅੰਮ੍ਰਿਤ ਵੇਲਾ · Amritvela',
      baniName: 'Japji Sahib',
      color: Color(0xFFFF9933),
      lines: [
        'ਅੰਮ੍ਰਿਤ ਵੇਲਾ ਸਚੁ ਨਾਉ ਵਡਿਆਈ ਵੀਚਾਰੁ ॥',
        'ਗੁਰ ਸਤਿਗੁਰ ਕਾ ਜੋ ਸਿਖੁ ਅਖਾਏ ਸੁ ਭਲਕੇ ਉਠਿ ਹਰਿ ਨਾਮੁ ਧਿਆਵੈ ॥',
        'ਭਿੰਨੀ ਰੈਨੜੀਐ ਚਾਮਕਨਿ ਤਾਰੇ ॥',
        'ਝਾਲਾਘੇ ਉਠਿ ਨਾਮੁ ਜਪਿ ਨਿਸਿ ਬਾਸੁਰ ਆਰਾਧਿ ॥',
        'ਗਾਵੀਐ ਸੁਣੀਐ ਮਨਿ ਰਖੀਐ ਭਾਉ ॥',
      ],
      nudges: [
        'The stars are still out. Begin the day with Japji Sahib 🙏',
        'The quietest hour is the sweetest. Japji Sahib is ready.',
        'Wake up, wash, sit for a moment. Nitnem is one tap away.',
        'A new day, a fresh start. Begin with Japji Sahib 🌅',
      ],
    ),
    ReminderSlot(
      key: 'sukhmani',
      hour: 16,
      minute: 0,
      baniId: 31, // Sukhmani Sahib
      title: '🕊️ ਸੁਖਮਨੀ ਸਾਹਿਬ · Sukhmani Sahib',
      baniName: 'Sukhmani Sahib',
      color: Color(0xFF26A69A),
      lines: [
        'ਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ ਪ੍ਰਭ ਨਾਮੁ ॥',
        'ਪ੍ਰਭ ਕਾ ਸਿਮਰਨੁ ਸਭ ਤੇ ਊਚਾ ॥',
        'ਸਿਮਰਉ ਸਿਮਰਿ ਸਿਮਰਿ ਸੁਖੁ ਪਾਵਉ ॥',
        'ਸਗਲ ਪੁਰਖ ਮਹਿ ਪੁਰਖੁ ਪ੍ਰਧਾਨੁ ॥',
      ],
      nudges: [
        'Take a pause from the rush of the day. Sukhmani Sahib brings peace 🕊️',
        'Even one Ashtapadi makes a difference. The app remembers where you stopped.',
        'Afternoon calm: sit with Sukhmani Sahib for a while.',
        'The Bani of peace is waiting for you.',
      ],
    ),
    ReminderSlot(
      key: 'rehras',
      hour: 19,
      minute: 0,
      baniId: 21, // Rehras Sahib
      title: '🌇 ਰਹਰਾਸਿ ਸਾਹਿਬ · Rehras Sahib',
      baniName: 'Rehras Sahib',
      color: Color(0xFFE65100),
      lines: [
        'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ ਸੋ ਘਰੁ ਕੇਹਾ ਜਿਤੁ ਬਹਿ ਸਰਬ ਸਮਾਲੇ ॥',
        'ਹਰਿ ਕੇ ਜਨ ਸਤਿਗੁਰ ਸਤਪੁਰਖਾ ਬਿਨਉ ਕਰਉ ਗੁਰ ਪਾਸਿ ॥',
        'ਕਾਹੇ ਰੇ ਮਨ ਚਿਤਵਹਿ ਉਦਮੁ ਜਾ ਆਹਰਿ ਹਰਿ ਜੀਉ ਪਰਿਆ ॥',
        'ਤੂੰ ਕਰਤਾ ਸਚਿਆਰੁ ਮੈਡਾ ਸਾਂਈ ॥',
        'ਸਰਣਿ ਪਰੇ ਕੀ ਰਾਖਹੁ ਸਰਮਾ ॥',
      ],
      nudges: [
        'The sun is setting. Time to give thanks with Rehras Sahib 🙏',
        'Evening has come. Close the day with Rehras Sahib.',
        'Light a diya in the heart: Rehras Sahib is ready 🪔',
        'Pause, breathe, and join the evening prayer.',
      ],
    ),
    ReminderSlot(
      key: 'sohila',
      hour: 22,
      minute: 0,
      baniId: 23, // Sohila Sahib
      title: '🌙 ਸੋਹਿਲਾ ਸਾਹਿਬ · Sohila Sahib',
      baniName: 'Sohila Sahib',
      color: Color(0xFF3949AB),
      lines: [
        'ਜੈ ਘਰਿ ਕੀਰਤਿ ਆਖੀਐ ਕਰਤੇ ਕਾ ਹੋਇ ਬੀਚਾਰੋ ॥',
        'ਗਗਨ ਮੈ ਥਾਲੁ ਰਵਿ ਚੰਦੁ ਦੀਪਕ ਬਨੇ ਤਾਰਿਕਾ ਮੰਡਲ ਜਨਕ ਮੋਤੀ ॥',
        'ਛਿਅ ਘਰ ਛਿਅ ਗੁਰ ਛਿਅ ਉਪਦੇਸ ॥',
        'ਸਭ ਮਹਿ ਜੋਤਿ ਜੋਤਿ ਹੈ ਸੋਇ ॥',
        'ਕਰਿ ਸਾਧੂ ਅੰਜੁਲੀ ਪੁਨੁ ਵਡਾ ਹੇ ॥',
      ],
      nudges: [
        'Before sleep, rest the mind in Sohila Sahib 🌙',
        'End the day the way it began: with Gurbani.',
        'Lights off soon? Read Sohila Sahib first ✨',
        'A peaceful night starts with Sohila Sahib.',
      ],
    ),
  ];

  /// How many days ahead are scheduled. Each day has its own text, so they
  /// are one-off notifications; opening the app tops them up. 4 x 14 = 56
  /// stays under iOS's limit of 64 pending notifications.
  static const daysAhead = 14;

  /// Notification id for [slotIndex] on day [offset] (0 = first scheduled day).
  static int notificationId(int slotIndex, int offset) => 7000 + slotIndex * 100 + offset;

  static const payloadPrefix = 'bani:';

  /// The Bani id in a notification payload ('bani:2'), or null.
  static int? baniIdFromPayload(String? payload) {
    if (payload == null || !payload.startsWith(payloadPrefix)) return null;
    return int.tryParse(payload.substring(payloadPrefix.length));
  }

  /// Days since 1970 for a local calendar date (stable rotation, DST-safe).
  static int dayNumber(int year, int month, int day) =>
      DateTime.utc(year, month, day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
}
