import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/data/web_speech_text.dart';
import 'package:gurbani_voice_search/features/search/data/web_voice_index.dart';
import 'package:gurbani_voice_search/features/search/data/web_voice_search.dart';
import 'package:gurbani_voice_search/features/search/domain/services/voice_match/voice_text.dart';

/// A tiny index file in the format bin/build_web_voice_index.dart writes.
String _file({String? header}) => [
      header ?? WebVoiceIndex.header(VoiceText.version),
      'S\tG\tSri Guru Granth Sahib Ji',
      'S\tD\tDasam Bani',
      'W\t5\tGuru Arjan Dev Ji',
      'R\t30\tRaag Kaanraa',
      'A\t4725',
      '55612\t4725\tG\t1301\t5\t30\tਨਾਰਾਇਨ ਨਰਪਤਿ ਨਮਸਕਾਰੈ ॥',
      '55613\t4725\tG\t1301\t5\t30\tਐਸੇ ਗੁਰ ਕਉ ਬਲਿ ਬਲਿ ਜਾਈਐ ਆਪਿ ਮੁਕਤੁ ਮੋਹਿ ਤਾਰੈ ॥੧॥ ਰਹਾਉ ॥',
      '70001\t6001\tG\t262\t5\t\tਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ ਪ੍ਰਭ ਨਾਮੁ ॥',
      '70002\t6001\tG\t262\t5\t\tਭਗਤ ਜਨਾ ਕੈ ਮਨਿ ਬਿਸ੍ਰਾਮ ॥',
      '90001\t9001\tD\t\t\t\tਦੇਹ ਸਿਵਾ ਬਰੁ ਮੋਹਿ ਇਹੈ ਸੁਭ ਕਰਮਨ ਤੇ ਕਬਹੂੰ ਨ ਟਰੋ ॥',
      '',
    ].join('\n');

void main() {
  group('WebVoiceIndex', () {
    late WebVoiceIndex index;
    setUpAll(() async => index = await WebVoiceIndex.parse(_file()));

    test('reads every Tukk', () => expect(index.length, 5));

    test('a spoken Tukk in modern spelling is #1, with what the result list shows', () {
      final r = index.search('ਐਸੇ ਗੁਰ ਕੋ ਬਲ ਬਲ ਜਾਈਏ');
      expect(r.first.stableId, '55613');
      expect(r.first.shabadId, '4725');
      expect(r.first.sourceName, 'Sri Guru Granth Sahib Ji');
      expect(r.first.writerName, 'Guru Arjan Dev Ji');
      expect(r.first.raagName, 'Raag Kaanraa');
      expect(r.first.ang, 1301);
    });

    test('Dasam Bani (from the Hindi recognizer) without Ang or writer', () {
      final r = index.search('ਦੇਹ ਸ਼ਿਵਾ ਬਰਮੋਹਿ ਇਹੈ ਸ਼ੁਭ ਕਰਮਨ ਤੇ ਕਬਹੂ ਨ ਡਰੋ');
      expect(r.first.stableId, '90001');
      expect(r.first.ang, isNull);
      expect(r.first.writerName, isNull);
    });

    test('words running into the next Tukk still find the first one', () {
      expect(index.search('ਪ੍ਰਭ ਨਾਮੁ ਭਗਤ ਜਨਾ ਕੈ ਮਨ').first.stableId, '70001');
    });

    test('a better alternate guess wins', () {
      final r = index.search('ਕੁਝ ਹੋਰ ਸ਼ਬਦ', alternates: ['ਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ']);
      expect(r.first.stableId, '70001');
    });

    test('source filter, Amrit Keertan included', () {
      expect(index.search('ਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ', sourceId: 'D').map((r) => r.stableId), isNot(contains('70001')));
      expect(index.search('ਐਸੇ ਗੁਰ ਕਉ ਬਲਿ', sourceId: 'A').first.stableId, '55613');
      expect(index.search('ਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ', sourceId: 'A').map((r) => r.stableId), isNot(contains('70001')));
    });

    test('nothing for empty or non-Gurmukhi words', () {
      expect(index.search(''), isEmpty);
      expect(index.search('hello world'), isEmpty);
    });

    test('a file for another VoiceText version is refused', () {
      expect(WebVoiceIndex.parse(_file(header: 'GVI\t1\t999')), throwsFormatException);
    });
  });

  group('WebVoiceSearch', () {
    test('uses the second address when the first fails', () async {
      final asked = <String>[];
      final search = WebVoiceSearch(fetch: (url) async {
        asked.add(url);
        if (asked.length == 1) throw StateError('HTTP 503');
        return _file();
      });
      final r = await search.search('ਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ');
      expect(asked, hasLength(2));
      expect(r!.first.stableId, '70001');
    });

    test('null when the file cannot be loaded, and tries again next time', () async {
      var calls = 0;
      var fail = true;
      final search = WebVoiceSearch(fetch: (url) async {
        calls++;
        if (fail) throw StateError('offline');
        return _file();
      });
      expect(await search.search('ਸੁਖਮਨੀ'), isNull);
      fail = false;
      expect(await search.search('ਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ'), isNotNull);
      final before = calls;
      await search.search('ਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ');
      expect(calls, before, reason: 'kept in memory after the first load');
    });
  });

  group('WebSpeechText.combine', () {
    test('joins the results; alternates cover the whole Tukk', () {
      final heard = WebSpeechText.combine([
        (isFinal: true, guesses: ['ਸੁਖਮਨੀ ਸੁਖ', 'ਸੁਖਮਣੀ ਸੁਖ']),
        (isFinal: false, guesses: [' ਅੰਮ੍ਰਿਤ ਪ੍ਰਭ ']),
      ]);
      expect(heard.text, 'ਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ ਪ੍ਰਭ');
      expect(heard.alternates, ['ਸੁਖਮਣੀ ਸੁਖ ਅੰਮ੍ਰਿਤ ਪ੍ਰਭ']);
      expect(heard.allFinal, isFalse);
    });

    test('an empty first guess is skipped (seen in Chrome)', () {
      final heard = WebSpeechText.combine([
        (isFinal: true, guesses: ['', 'ਮਿਤ੍ਰ ਪਿਆਰੇ']),
        (isFinal: true, guesses: ['ਮੁਰੀਦਾਂ ਦਾ ਕਹਣਾ']),
      ]);
      expect(heard.text, 'ਮਿਤ੍ਰ ਪਿਆਰੇ ਮੁਰੀਦਾਂ ਦਾ ਕਹਣਾ');
      expect(heard.alternates, isEmpty);
    });

    test('final only when every result is final; same guesses are not repeated', () {
      final heard = WebSpeechText.combine([
        (isFinal: true, guesses: ['ਨਮਸਤੰ ਅਕਾਲੇ', 'ਨਮਸਤੰ ਅਕਾਲੇ']),
      ]);
      expect(heard.allFinal, isTrue);
      expect(heard.alternates, isEmpty);
      expect(WebSpeechText.combine(const []).allFinal, isFalse);
    });
  });
}
