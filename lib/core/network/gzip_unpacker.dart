import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Unpacks a downloaded `.gz` file into [outPath] and returns the unpacked size and
/// SHA-256. Uses the phone's built-in zlib (dart:io), no extra package. Runs off the
/// UI thread ([compute]) so the screen stays smooth while ~330 MB are written.
Future<({int size, String sha256})> gunzipFile(String gzPath, String outPath) async {
  final r = await compute(_gunzip, [gzPath, outPath]);
  return (size: r.$1, sha256: r.$2);
}

Future<(int, String)> _gunzip(List<String> paths) async {
  final out = File(paths[1]).openWrite();
  final digest = _DigestSink();
  final hash = sha256.startChunkedConversion(digest);
  var size = 0;
  try {
    await for (final chunk in File(paths[0]).openRead().transform(gzip.decoder)) {
      out.add(chunk);
      hash.add(chunk);
      size += chunk.length;
    }
  } finally {
    await out.flush();
    await out.close();
  }
  hash.close();
  return (size, digest.value.toString());
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
