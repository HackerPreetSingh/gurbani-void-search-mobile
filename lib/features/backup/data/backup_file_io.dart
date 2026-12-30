import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:file_selector/file_selector.dart' show getSaveLocation, XTypeGroup;
import 'package:share_plus/share_plus.dart';

import 'backup_file.dart';

/// Android / iPhone: the share menu (Google Drive, WhatsApp, email, Files…).
/// macOS and other desktops: a Save dialog. [origin]: where the share popover
/// points on iPad.
Future<BackupSaveResult> saveBackupFile(String fileName, String text, {Rect? origin}) async {
  final bytes = Uint8List.fromList(utf8.encode(text));
  if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
    final location = await getSaveLocation(
      suggestedName: fileName,
      acceptedTypeGroups: const [XTypeGroup(label: 'Backup', extensions: ['json'])],
    );
    if (location == null) return BackupSaveResult.cancelled;
    await File(location.path).writeAsBytes(bytes, flush: true);
    return BackupSaveResult.saved;
  }
  final result = await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: 'application/json', name: fileName)],
    fileNameOverrides: [fileName],
    subject: 'Gurbani Sagar backup',
    sharePositionOrigin: origin,
  ));
  return result.status == ShareResultStatus.dismissed ? BackupSaveResult.cancelled : BackupSaveResult.shared;
}
