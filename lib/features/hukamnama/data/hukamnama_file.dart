// The small Hukamnama file (date -> Shabad IDs). Phones: `hukamnama.json`
// next to the databases. Web: kept in memory only (nothing to save to).
export 'hukamnama_file_stub.dart' if (dart.library.io) 'hukamnama_file_io.dart';
