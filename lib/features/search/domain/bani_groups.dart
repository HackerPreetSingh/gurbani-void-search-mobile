import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import 'models/bani.dart';

/// One group of the Banis tab (Sundar Gutka style). A Bani may be in more
/// than one group. Inside a group, Banis follow the user's own (dragged) order.
class BaniGroup {
  const BaniGroup({
    required this.key,
    required this.titlePa,
    required this.titleEn,
    required this.icon,
    required this.colors,
    required this.baniIds,
    this.startOpen = false,
  });

  final String key;
  final String titlePa;
  final String titleEn;
  final IconData icon;

  /// Gradient of the group's tiles (top-left to bottom-right).
  final List<Color> colors;
  final List<int> baniIds;

  /// Open when the tab is first shown; the long groups start folded.
  final bool startOpen;
}

abstract final class BaniGroups {
  static const sggs = AppConstants.sggsVirtualId;

  static const all = <BaniGroup>[
    BaniGroup(
      key: 'amritvela',
      titlePa: 'ਨਿਤਨੇਮ · ਅੰਮ੍ਰਿਤ ਵੇਲਾ',
      titleEn: 'Nitnem: Amritvela',
      icon: Icons.wb_twilight,
      colors: [Color(0xFFFFB74D), Color(0xFFF4511E)],
      baniIds: [2, 4, 6, 7, 9, 10],
      startOpen: true,
    ),
    BaniGroup(
      key: 'evening',
      titlePa: 'ਨਿਤਨੇਮ · ਸ਼ਾਮ ਅਤੇ ਰਾਤ',
      titleEn: 'Nitnem: Evening & Night',
      icon: Icons.nights_stay,
      colors: [Color(0xFF5C6BC0), Color(0xFF1A237E)],
      baniIds: [21, 23, 22, 24],
      startOpen: true,
    ),
    BaniGroup(
      key: 'popular',
      titlePa: 'ਪ੍ਰਮੁੱਖ ਬਾਣੀਆਂ',
      titleEn: 'Popular Banis',
      icon: Icons.star_rounded,
      colors: [Color(0xFF26A69A), Color(0xFF00695C)],
      baniIds: [31, 90, sggs, 3, 5, 36, 30, 32, 104, 1],
      startOpen: true,
    ),
    BaniGroup(
      key: 'dasam',
      titlePa: 'ਦਸਮ ਬਾਣੀ',
      titleEn: 'Dasam Bani',
      icon: Icons.shield_outlined,
      colors: [Color(0xFF1E88E5), Color(0xFF0D47A1)],
      baniIds: [29, 8, 12, 13, 19, 53, 25, 26],
    ),
    BaniGroup(
      key: 'life',
      titlePa: 'ਜੀਵਨ ਸੰਸਕਾਰ',
      titleEn: 'Life events',
      icon: Icons.favorite_rounded,
      colors: [Color(0xFFEC407A), Color(0xFFAD1457)],
      baniIds: [11, 40, 46, 30],
    ),
    BaniGroup(
      key: 'seasons',
      titlePa: 'ਰੁੱਤਾਂ, ਥਿਤੀਆਂ ਤੇ ਵਾਰ',
      titleEn: 'Seasons, dates & weekdays',
      icon: Icons.eco_rounded,
      colors: [Color(0xFF66BB6A), Color(0xFF2E7D32)],
      baniIds: [27, 28, 45, 47, 48, 49, 50, 51],
    ),
    BaniGroup(
      key: 'sggs_banis',
      titlePa: 'ਹੋਰ ਬਾਣੀਆਂ (ਸ੍ਰੀ ਗੁਰੂ ਗ੍ਰੰਥ ਸਾਹਿਬ)',
      titleEn: 'More Banis from Sri Guru Granth Sahib',
      icon: Icons.menu_book_rounded,
      colors: [Color(0xFFFFCA28), Color(0xFFF57F17)],
      baniIds: [33, 39, 34, 35, 43, 44, 14, 15, 16, 17, 18, 41, 42, 52, 38, 79, 80, 81, 82, 83, 84, 85],
    ),
    BaniGroup(
      key: 'vaaran',
      titlePa: 'ਵਾਰਾਂ',
      titleEn: 'Vaaran',
      icon: Icons.library_books_rounded,
      colors: [Color(0xFF8D6E63), Color(0xFF4E342E)],
      baniIds: [86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107],
    ),
    BaniGroup(
      key: 'bhagat',
      titlePa: 'ਭਗਤ ਬਾਣੀ',
      titleEn: 'Bhagat Bani',
      icon: Icons.self_improvement,
      colors: [Color(0xFFAB47BC), Color(0xFF6A1B9A)],
      baniIds: [55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78],
    ),
  ];

  static const other = BaniGroup(
    key: 'other',
    titlePa: 'ਹੋਰ',
    titleEn: 'Other',
    icon: Icons.more_horiz,
    colors: [Color(0xFF78909C), Color(0xFF37474F)],
    baniIds: [],
  );

  /// The groups with their Banis, each in the user's order ([ordered] is the
  /// Banis tab list). Banis in no group (e.g. new ones in a database update)
  /// go to "Other". Empty groups are left out.
  static List<(BaniGroup, List<Bani>)> arrange(List<Bani> ordered) {
    final rank = {for (var i = 0; i < ordered.length; i++) ordered[i].id: i};
    final byId = {for (final b in ordered) b.id: b};
    final placed = <int>{};
    final result = <(BaniGroup, List<Bani>)>[];
    for (final g in all) {
      final banis = [for (final id in g.baniIds) ?byId[id]]..sort((a, b) => rank[a.id]!.compareTo(rank[b.id]!));
      placed.addAll(banis.map((b) => b.id));
      if (banis.isNotEmpty) result.add((g, banis));
    }
    final rest = [for (final b in ordered) if (!placed.contains(b.id)) b];
    if (rest.isNotEmpty) result.add((other, rest));
    return result;
  }
}
