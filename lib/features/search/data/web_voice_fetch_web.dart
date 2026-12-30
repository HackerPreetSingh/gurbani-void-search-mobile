import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Fetches [url] and returns its text. A gzip file is unpacked by the browser
/// (`DecompressionStream`: Chrome 80+, Safari 16.4+). A server that already
/// unpacked it (Content-Encoding) is fine too: the gzip header is checked.
Future<String> fetchVoiceIndexText(String url) async {
  final res = await web.window.fetch(url.toJS).toDart;
  if (!res.ok) throw StateError('HTTP ${res.status} for $url');
  final buffer = await res.arrayBuffer().toDart;
  final bytes = buffer.toDart.asUint8List();
  if (!_isGzip(bytes)) return utf8.decode(bytes);
  final unzip = web.DecompressionStream('gzip');
  final stream = web.Blob(<web.BlobPart>[buffer].toJS)
      .stream()
      .pipeThrough(web.ReadableWritablePair(readable: unzip.readable, writable: unzip.writable));
  return (await web.Response(stream).text().toDart).toDart;
}

bool _isGzip(Uint8List b) => b.length > 2 && b[0] == 0x1f && b[1] == 0x8b;
