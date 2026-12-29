import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../database/local_database.dart';
import '../constants/app_constants.dart';

final dioProvider = Provider<Dio>((Ref ref) {
  // Without a connect timeout a request on a dead or unstable connection can
  // hang for minutes (the download then looked stuck with no retry button).
  return Dio(BaseOptions(connectTimeout: const Duration(seconds: 20)));
});

final shabadDatabaseProvider = Provider<LocalDatabase>((Ref ref) {
  final database = LocalDatabase(dbName: AppConstants.shabadDbFile, createIfMissing: false);
  ref.onDispose(() => database.close());
  return database;
});

final nitnemDatabaseProvider = Provider<LocalDatabase>((Ref ref) {
  final database = LocalDatabase(dbName: AppConstants.nitnemDbFile, createIfMissing: false);
  ref.onDispose(() => database.close());
  return database;
});

final userTrackerDatabaseProvider = Provider<LocalDatabase>((Ref ref) {
  final database = LocalDatabase(dbName: AppConstants.userTrackerDbFile);
  ref.onDispose(() => database.close());
  return database;
});

final databaseStatusProvider = FutureProvider<DatabaseStatus>((Ref ref) async {
  final start = DateTime.now();
  print('${AppConstants.logTag} [$start] START: databaseStatusProvider check (Multi-DB)');
  
  final shabadDb = ref.watch(shabadDatabaseProvider);
  final nitnemDb = ref.watch(nitnemDatabaseProvider);
  final trackerDb = ref.watch(userTrackerDatabaseProvider);
  
  if (kIsWeb) {
    await shabadDb.initialize();
    await nitnemDb.initialize();
    await trackerDb.initialize();
    return DatabaseStatus(initializedAtUtc: DateTime.now().toUtc(), isAvailable: true);
  }

  // Check if BOTH essential databases exist
  final shabadExists = await shabadDb.databaseFileExists();
  final nitnemExists = await nitnemDb.databaseFileExists();

  if (!shabadExists || !nitnemExists) {
    print('${AppConstants.logTag} [${DateTime.now()}] DB MISSING: shabad=$shabadExists, nitnem=$nitnemExists');
    return DatabaseStatus(initializedAtUtc: DateTime.now().toUtc(), isAvailable: false);
  }
  
  // Open them. A damaged file (e.g. from a broken download) is removed, and the
  // download card is shown again instead of an error that only a reinstall fixes.
  final shabadOk = await shabadDb.openOrRemoveIfDamaged();
  final nitnemOk = await nitnemDb.openOrRemoveIfDamaged();
  if (!shabadOk || !nitnemOk) {
    return DatabaseStatus(initializedAtUtc: DateTime.now().toUtc(), isAvailable: false);
  }
  await trackerDb.initialize();

  final end = DateTime.now();
  print('${AppConstants.logTag} [$end] END: databaseStatusProvider READY.');
  return DatabaseStatus(initializedAtUtc: DateTime.now().toUtc(), isAvailable: true);
});

final appRouterProvider = Provider<GoRouter>((Ref ref) {
  final router = createAppRouter(ref);
  ref.onDispose(router.dispose);
  return router;
});
