import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/core/database/local_database.dart';
import 'package:gurbani_voice_search/core/database/schema/metadata_schema.dart';
import 'package:gurbani_voice_search/features/search/bani/domain/bani_outline.dart';
import 'package:gurbani_voice_search/features/search/bani/presentation/bani_screen.dart';
import 'package:gurbani_voice_search/features/search/domain/models/bani.dart';
import 'package:gurbani_voice_search/features/search/domain/models/gurbani_search_result.dart';
import 'package:gurbani_voice_search/features/search/domain/providers/bani_providers.dart';
import 'package:gurbani_voice_search/features/settings/data/sources/settings_data_source.dart';

class _User extends QueryExecutorUser {
  @override
  int get schemaVersion => 1;
  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}
}

class _MemDb implements LocalDatabase {
  _MemDb(this.e);
  final QueryExecutor e;
  @override
  Future<T> read<T>(Future<T> Function(QueryExecutor executor) action) => action(e);
  @override
  Future<T> transaction<T>(Future<T> Function(QueryExecutor executor) action) => action(e);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Banis extends BanisNotifier {
  @override
  Future<List<Bani>> build() async => [Bani(id: 31, namePa: 'ਸੁਖਮਨੀ ਸਾਹਿਬ', nameEn: 'Sukhmani Sahib', userOrder: 0)];
}

/// Opens the real Sukhmani Sahib (from the Nitnem DB, when present), uses "Jump to"
/// and checks the chosen Ashtapadi is on screen.
void main() {
  final dbFile = File('assets/database/nitnem_offline.sqlite');

  testWidgets('Sukhmani Sahib: Jump to Ashtapadi 20', (tester) async {
    final verses = await tester.runAsync(() async {
      final db = NativeDatabase(dbFile);
      await db.ensureOpen(_User());
      final rows = await db.runSelect(
          'SELECT bv.header, bv.paragraph, v.id, v.gurmukhi FROM bani_verses bv JOIN verses v ON v.id = bv.verse_id '
          'WHERE bv.bani_id = 31 ORDER BY bv.sequence_order',
          []);
      await db.close();
      return [
        for (final (i, r) in rows.indexed)
          BaniVerse(
            sequenceOrder: i,
            header: r['header'] as int,
            existsSGPC: true,
            existsTaksal: true,
            paragraph: r['paragraph'] as int?,
            verse: GurbaniSearchResult(
                stableId: '${r['id']}',
                gurmukhi: r['gurmukhi'] as String,
                sourceName: '',
                displayOrder: i,
                match: SearchResultMatch.word),
          ),
      ];
    });
    // No wakelock plugin in tests: answer its calls with "done".
    for (final m in ['toggle', 'isEnabled']) {
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.$m',
        (_) async => const StandardMessageCodec().encodeMessage(<Object?>[m == 'isEnabled' ? false : null]),
      );
    }
    final userDb = NativeDatabase.memory();
    await tester.runAsync(() async {
      await userDb.ensureOpen(_User());
      await MetadataSchema.create(userDb);
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [
        baniDetailsProvider(31).overrideWith((ref) async => verses!),
        banisListProvider.overrideWith(_Banis.new),
        settingsDataSourceProvider.overrideWithValue(SettingsDataSource(_MemDb(userDb), Future.value())),
      ],
      child: const MaterialApp(home: BaniScreen(baniId: 31)),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byTooltip('Jump to'), findsOneWidget);
    expect(find.text('ਸੁਖਮਨੀ ਸਾਹਿਬ'), findsOneWidget); // title = the Bani's name

    await tester.tap(find.byTooltip('Jump to'));
    await tester.pumpAndSettle();
    expect(find.text('ਅਸਟਪਦੀ ੧'), findsWidgets);
    await tester.dragUntilVisible(find.text('ਅਸਟਪਦੀ ੨੦'), find.byType(ListView).last, const Offset(0, -300));
    await tester.tap(find.text('ਅਸਟਪਦੀ ੨੦'));
    await tester.pumpAndSettle();

    // Ashtapadi 20's Salok is on screen...
    final salok = buildBaniOutline(verses!)[19].stanzas.first.firstLine.split(' ').take(3).join(' ');
    expect(find.textContaining(salok, findRichText: true), findsWidgets);
    // ...and "Jump to" (its floating app bar shown again by a small scroll up) now
    // marks Ashtapadi 20 as the current one.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 40));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Jump to'));
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'ਅਸਟਪਦੀ ੨੦')).selected, isTrue);
  }, skip: !dbFile.existsSync());
}
