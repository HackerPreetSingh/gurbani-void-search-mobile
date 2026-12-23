import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/core/constants/app_constants.dart';
import 'package:gurbani_voice_search/features/search/domain/bani_names_en.dart';
import 'package:gurbani_voice_search/features/search/domain/models/bani.dart';
import 'package:gurbani_voice_search/features/search/shabad/presentation/sggs_ang_screen.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  Bani bani(int id, String nameEn) => Bani(id: id, namePa: '', nameEn: nameEn, userOrder: 0);

  test('known Banis get their usual English names', () {
    expect(BaniNamesEn.of(bani(2, 'japujee saahib')), 'Japji Sahib');
    expect(BaniNamesEn.of(bani(21, 'raharaas saahib')), 'Rehras Sahib');
    expect(BaniNamesEn.of(bani(AppConstants.sggsVirtualId, '')), 'Sri Guru Granth Sahib Ji');
  });

  test('unknown Banis get the database name, tidied', () {
    expect(BaniNamesEn.of(bani(500, "dhukh bha(n)janee  sava'ye")), 'Dhukh Bhanjanee Savaye');
  });

  test('every Bani of the Nitnem database has a proper English name', () {
    final file = File('assets/database/nitnem_offline.sqlite');
    if (!file.existsSync()) return markTestSkipped('no Nitnem database');
    final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
    addTearDown(db.close);
    for (final r in db.select('SELECT id, name_en FROM banis')) {
      // Without a database name only the written English names are left.
      expect(BaniNamesEn.of(bani(r['id'] as int, '')), isNotEmpty, reason: 'Bani ${r['id']} (${r['name_en']}) has no English name');
    }
  });

  test('Go to Ang accepts only 1 to 1430', () {
    expect(SggsAngScreen.parseAng('1'), 1);
    expect(SggsAngScreen.parseAng(' 1430 '), 1430);
    for (final bad in ['', '0', '1431', '-5', 'abc', '12.5']) {
      expect(SggsAngScreen.parseAng(bad), isNull, reason: bad);
    }
  });
}
