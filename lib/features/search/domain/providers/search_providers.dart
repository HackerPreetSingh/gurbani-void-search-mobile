import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurbani_voice_search/core/database/user_data_migration.dart';
import 'package:gurbani_voice_search/core/di/core_providers.dart';
import '../../data/local_search_data_source.dart';
import '../../data/metadata_data_source.dart';
import '../../data/remote_search_data_source.dart';
import '../../data/search_result_mapper.dart';
import '../../data/sqlite_punjabi_search_repository.dart';
import '../../data/voice_search_repository.dart';
import '../../data/web_voice_search.dart';
import '../repositories/punjabi_search_repository.dart';
import '../services/vishram_service.dart';

final localSearchDataSourceProvider = Provider<LocalSearchDataSource>((ref) {
  // Rebuilt (fresh database checks) when the database is downloaded or removed.
  ref.watch(databaseStatusProvider);
  final shabadDb = ref.watch(shabadDatabaseProvider);
  final nitnemDb = ref.watch(nitnemDatabaseProvider);
  return LocalSearchDataSource(
    shabadDb,
    nitnemDb,
    ref.watch(userTrackerDatabaseProvider),
    ref.watch(userDataReadyProvider.future),
  );
});

final remoteSearchDataSourceProvider = Provider<RemoteSearchDataSource>((ref) {
  return RemoteSearchDataSource(Dio());
});

final metadataDataSourceProvider = Provider<MetadataDataSource>((ref) {
  // Rebuilt (fresh cache) when the database is downloaded or removed.
  ref.watch(databaseStatusProvider);
  final database = ref.watch(shabadDatabaseProvider);
  return MetadataDataSource(database);
});

final searchResultMapperProvider = Provider<SearchResultMapper>((ref) {
  final metadataDataSource = ref.watch(metadataDataSourceProvider);
  return SearchResultMapper(metadataDataSource);
});

final punjabiSearchRepositoryProvider = Provider<PunjabiSearchRepository>((ref) {
  return SqlitePunjabiSearchRepository(
    ref.watch(localSearchDataSourceProvider),
    ref.watch(remoteSearchDataSourceProvider),
    ref.watch(metadataDataSourceProvider),
    ref.watch(searchResultMapperProvider),
  );
});

/// Website only: voice index downloaded at the first mic tap (see [WebVoiceSearch]).
final webVoiceSearchProvider = Provider<WebVoiceSearch>((ref) => WebVoiceSearch());

final voiceSearchRepositoryProvider = Provider<VoiceSearchRepository>((ref) {
  // Rebuilt (re-checks the voice index) when the database is downloaded or removed.
  ref.watch(databaseStatusProvider);
  return VoiceSearchRepository(
    ref.watch(shabadDatabaseProvider),
    ref.watch(metadataDataSourceProvider),
    ref.watch(searchResultMapperProvider),
  );
});

final vishramServiceProvider = Provider<VishramService>((ref) {
  return VishramService();
});
