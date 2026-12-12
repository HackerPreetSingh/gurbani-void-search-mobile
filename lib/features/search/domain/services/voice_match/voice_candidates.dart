// Pure Dart stage-1 of voice matching (shared by the app and bin/check_voice_index.dart).
import 'dart:math';
import 'dart:typed_data';

/// Picks the lines that share the most 3-letter chunks with the query.
class VoiceCandidates {
  /// [triCounts]: Uint16 (LE) per verse id = number of distinct chunks in that line.
  VoiceCandidates(this.triCounts) : _hits = Uint16List(triCounts.lengthInBytes ~/ 2);

  final ByteData triCounts;
  final Uint16List _hits; // reused between searches, always reset to 0

  int _triCount(int id) {
    final o = id * 2;
    return o + 1 < triCounts.lengthInBytes ? triCounts.getUint16(o, Endian.little) : 0;
  }

  /// [postingBlobs]: one Int32 (LE) verse-id list per query chunk.
  /// Returns up to [count] verse ids, best overlap first.
  List<int> select(Iterable<Uint8List> postingBlobs, int queryChunkCount, {int count = 200}) {
    final hits = _hits;
    final touched = <int>[];
    for (final blob in postingBlobs) {
      final view = ByteData.sublistView(blob);
      for (var o = 0; o + 3 < blob.length; o += 4) {
        final id = view.getInt32(o, Endian.little);
        if (id <= 0 || id >= hits.length) continue;
        if (hits[id] == 0) touched.add(id);
        hits[id]++;
      }
    }
    final q = max(1, queryChunkCount);
    final hist = List<int>.filled(q + 1, 0);
    for (final id in touched) {
      hist[min(hits[id], q)]++;
    }
    var cutoff = q, kept = hist[q];
    while (cutoff > 1 && kept < 2 * count) {
      cutoff--;
      kept += hist[cutoff];
    }
    final pool = <int>[];
    final overlap = <int, double>{};
    for (final id in touched) {
      final h = hits[id];
      if (h >= cutoff) {
        pool.add(id);
        overlap[id] = h / q + 0.3 * (2 * h / (q + _triCount(id)));
      }
      hits[id] = 0;
    }
    pool.sort((a, b) => overlap[b]!.compareTo(overlap[a]!));
    return pool.take(count).toList();
  }
}
