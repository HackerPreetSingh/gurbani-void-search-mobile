import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/core/database/local_database.dart';
import 'package:gurbani_voice_search/core/database/schema/metadata_schema.dart';
import 'package:gurbani_voice_search/features/search/domain/models/bani.dart';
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
  Future<List<Bani>> build() async => [
    for (final (i, n) in ['A', 'B', 'C', 'D'].indexed) Bani(id: i + 1, namePa: n, nameEn: n, userOrder: i),
  ];
}

/// My order: `onReorderItem` gives the Bani's place in the new list, so it lands
/// exactly where it was dropped (down and up), and the order is saved.
void main() {
  late ProviderContainer container;
  late SettingsDataSource settings;

  setUp(() async {
    final userDb = NativeDatabase.memory();
    await userDb.ensureOpen(_User());
    await MetadataSchema.create(userDb);
    settings = SettingsDataSource(_MemDb(userDb), Future.value());
    container = ProviderContainer(
      overrides: [banisListProvider.overrideWith(_Banis.new), settingsDataSourceProvider.overrideWithValue(settings)],
    );
    await container.read(banisListProvider.future);
  });

  tearDown(() => container.dispose());

  List<String> names() => [for (final b in container.read(banisListProvider).value!) b.nameEn];

  test('dragging down: B dropped below D', () async {
    await container.read(banisListProvider.notifier).reorder(1, 3);
    expect(names(), ['A', 'C', 'D', 'B']);
    expect(await settings.getBaniOrder(), [1, 3, 4, 2]);
  });

  test('dragging down by one: B dropped below C', () async {
    await container.read(banisListProvider.notifier).reorder(1, 2);
    expect(names(), ['A', 'C', 'B', 'D']);
  });

  test('dragging up: D dropped above B', () async {
    await container.read(banisListProvider.notifier).reorder(3, 1);
    expect(names(), ['A', 'D', 'B', 'C']);
  });
}
