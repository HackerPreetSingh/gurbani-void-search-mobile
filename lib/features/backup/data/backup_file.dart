import 'dart:convert';

import 'package:file_selector/file_selector.dart';

// Saving the file differs per platform: share menu (Android, iPhone), Save dialog
// (macOS), download (web). Picking it is the same everywhere (file_selector).
export 'backup_file_io.dart' if (dart.library.js_interop) 'backup_file_web.dart';

enum BackupSaveResult {
  /// Handed to the share menu (the user chose Drive, WhatsApp, Files, …).
  shared,

  /// Written to a file the user chose (macOS) or downloaded (web).
  saved,

  /// The user closed the share menu / Save dialog.
  cancelled,
}

/// A backup is about 1-2 MB; anything much bigger is not one of ours.
const _maxBytes = 50 * 1000 * 1000;

/// Lets the user pick a backup file; its text, or null if they cancelled.
/// Any file can be picked (phones often label a JSON file differently): the
/// content is checked afterwards ([UserBackup.parse]).
Future<String?> pickBackupFile() async {
  final file = await openFile();
  if (file == null) return null;
  if (await file.length() > _maxBytes) return '';
  return utf8.decode(await file.readAsBytes(), allowMalformed: true);
}

/// "GurbaniSagar-backup-2026-12-30.json"
String backupFileName(DateTime now) =>
    'GurbaniSagar-backup-${now.year}-${_two(now.month)}-${_two(now.day)}.json';

String _two(int n) => n.toString().padLeft(2, '0');
