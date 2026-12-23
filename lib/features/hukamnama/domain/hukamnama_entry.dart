/// The Hukamnama of one day at Sri Harmandir Sahib: its date and the
/// Shabad IDs (same IDs as the offline Shabads database / BaniDB).
class HukamnamaEntry {
  const HukamnamaEntry({required this.date, required this.shabadIds});

  /// The day (no time).
  final DateTime date;
  final List<int> shabadIds;

  /// '2026-12-23'.
  String get key => dateKey(date);

  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? parseKey(String key) {
    final d = DateTime.tryParse(key);
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  /// From a BaniDB `/hukamnamas/...` answer, or null if it has no Shabads.
  static HukamnamaEntry? fromApi(Map<String, dynamic> json) {
    final g = (json['date'] as Map?)?['gregorian'] as Map?;
    final ids = [for (final id in (json['shabadIds'] as List?) ?? const []) if (id is num) id.toInt()];
    if (g == null || ids.isEmpty) return null;
    final year = (g['year'] as num?)?.toInt();
    final month = (g['month'] as num?)?.toInt();
    final day = (g['date'] as num?)?.toInt();
    if (year == null || month == null || day == null) return null;
    return HukamnamaEntry(date: DateTime(year, month, day), shabadIds: ids);
  }

  @override
  bool operator ==(Object other) =>
      other is HukamnamaEntry && other.key == key && other.shabadIds.join(',') == shabadIds.join(',');

  @override
  int get hashCode => Object.hash(key, shabadIds.join(','));
}
