/// Web: the saved Hukamnamas live only as long as the page.
class HukamnamaFile {
  /// [directory] is only used on phones (same call as `hukamnama_file_io.dart`).
  HukamnamaFile({Object? directory});

  String? _text;

  Future<String?> read() async => _text;

  Future<void> write(String text) async => _text = text;
}
