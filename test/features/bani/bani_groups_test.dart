import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/domain/bani_groups.dart';
import 'package:gurbani_voice_search/features/search/domain/models/bani.dart';

Bani _b(int id) => Bani(id: id, namePa: '$id', nameEn: '$id', userOrder: 0);

void main() {
  test("groups follow the user's order; unknown Banis go to Other", () {
    // User dragged Chaupai (9) above Japji (2); 999 is a new Bani in no group.
    final ordered = [_b(9), _b(2), _b(4), _b(21), _b(23), _b(999)];
    final groups = BaniGroups.arrange(ordered);

    final amritvela = groups.firstWhere((g) => g.$1.key == 'amritvela').$2;
    expect(amritvela.map((b) => b.id), [9, 2, 4]);
    expect(groups.firstWhere((g) => g.$1.key == 'evening').$2.map((b) => b.id), [21, 23]);
    expect(groups.last.$1.key, 'other');
    expect(groups.last.$2.map((b) => b.id), [999]);
    // Groups without any of these Banis are left out.
    expect(groups.any((g) => g.$1.key == 'vaaran'), isFalse);
  });

  test('every group key is unique', () {
    final keys = [for (final g in BaniGroups.all) g.key, BaniGroups.other.key];
    expect(keys.toSet().length, keys.length);
  });
}
