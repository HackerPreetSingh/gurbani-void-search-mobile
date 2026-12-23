import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// `hukamnama.json` in the app's documents folder. Its own small file: the
/// Shabads / Nitnem / user databases are never changed by the Hukamnama.
class HukamnamaFile {
  HukamnamaFile({Future<Directory> Function()? directory}) : _directory = directory ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _directory;

  Future<File> get _file async => File('${(await _directory()).path}/hukamnama.json');

  Future<String?> read() async {
    try {
      final f = await _file;
      return await f.exists() ? await f.readAsString() : null;
    } catch (_) {
      return null;
    }
  }

  /// Writes a temporary file first, then renames it, so a half-written file never stays.
  Future<void> write(String text) async {
    final f = await _file;
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(f.path);
  }
}
