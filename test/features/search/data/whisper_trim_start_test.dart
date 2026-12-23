import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/data/whisper_speech_service_io.dart';

/// 16 kHz mono 16-bit WAV whose sample i has value i (mod 32768).
Uint8List wav(int samples) {
  final b = ByteData(44 + samples * 2);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  b.setUint32(4, 36 + samples * 2, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, 16000, Endian.little);
  b.setUint32(28, 32000, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  b.setUint32(40, samples * 2, Endian.little);
  for (var i = 0; i < samples; i++) {
    b.setInt16(44 + i * 2, i % 32768, Endian.little);
  }
  return b.buffer.asUint8List();
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('trim_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('drops the first 300 ms and fixes the header sizes', () async {
    final f = File('${dir.path}/a.wav')..writeAsBytesSync(wav(32000)); // 2 s
    await WhisperSpeechService.trimStart(f.path);
    final out = ByteData.sublistView(f.readAsBytesSync());
    const kept = 32000 - 4800; // 300 ms at 16 kHz
    expect(out.lengthInBytes, 44 + kept * 2);
    expect(out.getUint32(4, Endian.little), 36 + kept * 2); // RIFF size
    expect(out.getUint32(40, Endian.little), kept * 2); // data size
    expect(out.getInt16(44, Endian.little), 4800); // first kept sample
  });

  test('plainWav strips extra chunks (macOS say adds FLLR)', () {
    final src = wav(100);
    // Insert an 8-byte-header 'FLLR' chunk (12 bytes payload) before 'data'.
    final fllr = BytesBuilder()
      ..add('FLLR'.codeUnits)
      ..add((ByteData(4)..setUint32(0, 12, Endian.little)).buffer.asUint8List())
      ..add(List.filled(12, 0));
    final withFiller = BytesBuilder()
      ..add(src.sublist(0, 36))
      ..add(fllr.toBytes())
      ..add(src.sublist(36));
    final out = WhisperSpeechService.plainWav(withFiller.toBytes())!;
    expect(out, src); // identical to the plain original
  });

  test('leaves very short recordings untouched', () async {
    final bytes = wav(8000); // 0.5 s
    final f = File('${dir.path}/b.wav')..writeAsBytesSync(bytes);
    await WhisperSpeechService.trimStart(f.path);
    expect(f.readAsBytesSync(), bytes);
  });
}
