import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../constants/app_constants.dart';
import 'schema/metadata_schema.dart';
import 'schema/production_schema.dart';
import 'schema/tracker_schema.dart';

class LocalDatabase {
  LocalDatabase({required this.dbName, this.createIfMissing = true, this._connection})
      : _connectionUser = _LocalDatabaseConnectionUser(downloaded: !createIfMissing);

  /// false for the downloaded databases (Shabad, Nitnem): opening one whose file
  /// is missing throws [DatabaseNotFoundException] instead of silently creating
  /// an empty file, which would make the app think the database is there.
  final bool createIfMissing;
// ... (rest of the class)

  final String dbName;
  static final Map<String, String?> _cachedPaths = {};

  DatabaseConnection? _connection;
  final _LocalDatabaseConnectionUser _connectionUser;
  Future<DatabaseStatus>? _initialization;

  Future<DatabaseStatus> initialize() async {
    print('${AppConstants.logTag} [${DateTime.now()}] DB_INIT: initialize($dbName) called');
    if (_initialization != null) {
      print('${AppConstants.logTag} [${DateTime.now()}] DB_INIT: Returning existing initialization Future for $dbName');
      return _initialization!;
    }
    print('${AppConstants.logTag} [${DateTime.now()}] DB_INIT: Creating new initialization Future for $dbName');
    return _initialization = _initialize();
  }

  Future<void> hardReset() async {
    print('${AppConstants.logTag} [${DateTime.now()}] DB_RESET: hardReset($dbName) requested. Purging all state.');
    _initialization = null;
    print('${AppConstants.logTag} [${DateTime.now()}] DB_RESET: Closing existing connection for $dbName...');
    await _connection?.close();
    _connection = null;
    if (!kIsWeb) {
      final path = await getDatabasePath();
      // The database plus SQLite's side files and any unfinished (compressed) download.
      for (final f in [
        path, '$path-wal', '$path-shm', '$path-journal', '$path.part',
        '$path.gz', '$path.gz.part', '$path.unpack',
      ]) {
        final file = File(f);
        if (await file.exists()) {
          print('${AppConstants.logTag} [${DateTime.now()}] DB_RESET: Deleting file at $f');
          await file.delete();
        }
      }
    }
  }

  void close() {
    print('${AppConstants.logTag} [${DateTime.now()}] DB_CLOSE: Closing connection for $dbName');
    _connection?.close();
    _connection = null;
    _initialization = null;
  }

  Future<T> read<T>(Future<T> Function(QueryExecutor executor) action) async {
    await initialize();
    if (_connection == null) throw const DatabaseNotFoundException();
    return action(_connection!);
  }

  Future<T> transaction<T>(
    Future<T> Function(QueryExecutor executor) action,
  ) async {
    await initialize();
    if (_connection == null) throw const DatabaseNotFoundException();
    final trans = _connection!.beginTransaction();
    try {
      // Starts the transaction (BEGIN). Without it the statements ran one by one outside
      // any transaction: not atomic, and each write synced to disk on its own (~1 ms
      // each on a phone: the Collections sync took minutes).
      await trans.ensureOpen(_connectionUser);
      final result = await action(trans);
      await trans.send();
      return result;
    } catch (e) {
      await trans.rollback();
      rethrow;
    }
  }

  Future<String> getDatabasePath() async {
    if (kIsWeb) return dbName;
    if (_cachedPaths[dbName] == null) {
      final directory = await getApplicationDocumentsDirectory();
      _cachedPaths[dbName] = directory.path;
    }
    return p.join(_cachedPaths[dbName]!, dbName);
  }

  Future<bool> databaseFileExists() async {
    if (kIsWeb) return true;
    final path = await getDatabasePath();
    return File(path).existsSync();
  }

  /// False when the file is there but is not an SQLite database at all (e.g. a web
  /// page saved instead of the download). Opening such a file can hang or fail.
  Future<bool> looksLikeSqlite() async {
    if (kIsWeb) return true;
    return sqliteHeaderOk(File(await getDatabasePath()));
  }

  /// Opens a downloaded database. If its file is damaged (not a database, or
  /// "malformed"), the file is removed and false is returned, so the app shows the
  /// download card again instead of an error that only a reinstall would fix.
  Future<bool> openOrRemoveIfDamaged() async {
    try {
      if (!await looksLikeSqlite()) throw const DamagedDatabaseException();
      await initialize();
      return true;
    } catch (e) {
      if (e is! DamagedDatabaseException && !isDamagedDatabaseError(e)) rethrow;
      print('${AppConstants.logTag} [${DateTime.now()}] DB_DAMAGED: $dbName could not be opened ($e). Removing it.');
      await hardReset();
      return false;
    }
  }

  Future<void> reload() async {
    print('${AppConstants.logTag} [${DateTime.now()}] DB_RELOAD: Starting database reload sequence for $dbName...');
    close();
    print('${AppConstants.logTag} [${DateTime.now()}] DB_RELOAD: Re-initializing $dbName...');
    await initialize();
    print('${AppConstants.logTag} [${DateTime.now()}] DB_RELOAD: Reload sequence complete for $dbName');
  }

  Future<DatabaseStatus> _initialize() async {
    final start = DateTime.now();
    print('${AppConstants.logTag} [$start] DB_INIT_INTERNAL: Entering _initialize() for $dbName');
    
    if (!kIsWeb) {
      await getDatabasePath();
      print('${AppConstants.logTag} [${DateTime.now()}] DB_INIT_INTERNAL: Database path resolved to ${_cachedPaths[dbName]}');
      
      final path = p.join(_cachedPaths[dbName]!, dbName);
      final exists = File(path).existsSync();
      print('${AppConstants.logTag} [${DateTime.now()}] DB_INIT_INTERNAL: File exists check = $exists');
      if (!exists && !createIfMissing) {
        _initialization = null; // allow a later attempt once it is downloaded
        throw const DatabaseNotFoundException();
      }
    } else {
      print('${AppConstants.logTag} [${DateTime.now()}] DB_INIT_INTERNAL: Web platform detected, using drift indexedDB');
    }

    print('${AppConstants.logTag} [${DateTime.now()}] DB_INIT_INTERNAL: Creating Drift connection for $dbName...');
    _connection ??= driftDatabase(
      name: dbName.replaceAll('.sqlite', ''),
      native: DriftNativeOptions(
        databaseDirectory: () async {
          if (kIsWeb) throw UnsupportedError('Native directory not used on web');
          print('${AppConstants.logTag} [${DateTime.now()}] DB_CALLBACK: Drift requesting databaseDirectory for $dbName: ${_cachedPaths[dbName]}');
          return Directory(_cachedPaths[dbName]!);
        },
      ),
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );

    print('${AppConstants.logTag} [${DateTime.now()}] DB_INIT_INTERNAL: Ensuring connection is open with user context...');
    try {
      await _connection!.ensureOpen(_connectionUser);
      final end = DateTime.now();
      print('${AppConstants.logTag} [$end] DB_INIT_INTERNAL: Connection opened successfully. Duration: ${end.difference(start).inMilliseconds}ms');
    } catch (e) {
      print('${AppConstants.logTag} [${DateTime.now()}] DB_INIT_INTERNAL: FATAL - Connection failed to open for $dbName: $e');
      rethrow;
    }
    
    return DatabaseStatus(initializedAtUtc: DateTime.now().toUtc());
  }
}

/// The first 16 bytes of every SQLite database file.
const _sqliteHeader = 'SQLite format 3\u0000';

/// True when [file] exists and starts like an SQLite database.
Future<bool> sqliteHeaderOk(File file) async {
  if (!file.existsSync() || file.lengthSync() < 100) return false;
  final raf = await file.open();
  try {
    return String.fromCharCodes(await raf.read(16)) == _sqliteHeader;
  } finally {
    await raf.close();
  }
}

/// SQLite's "not a database" (26) and "database disk image is malformed" (11):
/// the file is broken, opening it again will not help.
bool isDamagedDatabaseError(Object e) => RegExp(
      r'SqliteException\((11|26)\)|not a database|malformed',
      caseSensitive: false,
    ).hasMatch(e.toString());

class DamagedDatabaseException implements Exception {
  const DamagedDatabaseException();
  @override
  String toString() => 'not an SQLite database file';
}

class _LocalDatabaseConnectionUser extends QueryExecutorUser {
  _LocalDatabaseConnectionUser({required this.downloaded});

  /// true: a downloaded Gurbani database (Shabad / Nitnem). false: the user's
  /// own database (settings, history, Tracker, Prakarans).
  final bool downloaded;

  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {
    await executor.ensureOpen(this);
    await executor.runCustom('PRAGMA foreign_keys = ON');

    if (downloaded && !kIsWeb) {
      // Arrives complete (built by bin/sync_*.dart): no tables or extra
      // indexes are created on the phone, only gaps in older files are filled.
      await ProductionSchema.ensureColumns(executor);
      await ProductionSchema.ensureSearchIndexes(executor);
      return;
    }
    if (downloaded) {
      // Web: an empty local store (search uses the BaniDB API).
      await ProductionSchema.create(executor);
      return;
    }
    await MetadataSchema.create(executor);
    await TrackerSchema.create(executor);
    await MetadataSchema.ensureColumns(executor);
    await TrackerSchema.ensureColumns(executor);
  }
}

class DatabaseStatus {
  const DatabaseStatus({required this.initializedAtUtc, this.isAvailable = true});
  final DateTime initializedAtUtc;
  final bool isAvailable;
}

class DatabaseNotFoundException implements Exception {
  const DatabaseNotFoundException();
}
