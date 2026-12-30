import 'package:flutter_test/flutter_test.dart';

import '../../bin/src/shabados_vishrams.dart';

/// Shabad OS pause marks (';' main, ',' / '.' short, written after a word) become our
/// `visraams` JSON with the word index the app colours.
void main() {
  test('same Vishrams as BaniDB for a Tukk both have', () {
    // BaniDB: [{"p":6,"t":"v"},{"p":3,"t":"y"}]
    expect(
      visraamsFor(
        'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ ਸੋ ਘਰੁ ਕੇਹਾ ਜਿਤੁ ਬਹਿ ਸਰਬ ਸਮਾਲੇ ॥',
        'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ, ਸੋ ਘਰੁ ਕੇਹਾ; ਜਿਤੁ ਬਹਿ ਸਰਬ ਸਮੑਾਲੇ ॥',
      ),
      '[{"p":3,"t":"y"},{"p":6,"t":"v"}]',
    );
  });

  test('a Tukk with only commas: the comma is the main Vishram (as BaniDB marks it)', () {
    // BaniDB: ਤਵ ਸਰਬ ਨਾਮ ਕਥੈ ਕਵਨ[main] ਕਰਮ ਨਾਮ ਬਰਨਤ ਸੁਮਤਿ ॥੧॥
    expect(visraamsFor('ਤਵ ਸਰਬ ਨਾਮ ਕਥੈ ਕਵਨ ਕਰਮ ਨਾਮ ਬਰਨਤ ਸੁਮਤਿ ॥੧॥', 'ਤਵ ਸਰਬ ਨਾਮ ਕਥੈ ਕਵਨ, ਕਰਮ ਨਾਮ ਬਰਨਤ ਸੁਮਤਿ ॥੧॥'),
        '[{"p":4,"t":"v"}]');
    expect(visraamsFor('ਹੁਜਰੇ ਕੁਲਫ ਕਲੀਦ ਜੁਹਦ ਕਮਾਵਹੀ।', 'ਹੁਜਰੇ ਕੁਲਫ ਕਲੀਦ, ਜੁਹਦ ਕਮਾਵਹੀ ।'), '[{"p":2,"t":"v"}]');
  });

  test('commas next to a main Vishram stay short pauses', () {
    // BaniDB: ਆਦਿ ਦੇਵ[short] ਅਨਾਦਿ ਮੂਰਤਿ[main] ਥਾਪਿਓ ਸਬੈ ਜਿਂਹ ਥਾਪਿ ॥
    expect(visraamsFor('ਆਦਿ ਦੇਵ ਅਨਾਦਿ ਮੂਰਤਿ ਥਾਪਿਓ ਸਬੈ ਜਿਂਹ ਥਾਪਿ ॥', 'ਆਦਿ ਦੇਵ, ਅਨਾਦਿ ਮੂਰਤਿ; ਥਾਪਿਓ ਸਬੈ ਜਿਂਹ ਥਾਪਿ ॥'),
        '[{"p":1,"t":"y"},{"p":3,"t":"v"}]');
  });

  test('danda written with or without a space', () {
    expect(visraamsFor('ਅਖੀ ਅੰਦਰਿ ਦੇਖਦਾ ਸਭ ਚੋਜ ਵਿਡਾਣਾ।', 'ਅਖੀ ਅੰਦਰਿ ਦੇਖਦਾ; ਸਭ ਚੋਜ ਵਿਡਾਣਾ ।'), '[{"p":2,"t":"v"}]');
  });

  test('a danda inside the Tukk does not shift the word index', () {
    // Ours: "ਕਹਿ ॥" has the danda as its own word; Shabad OS joins it.
    expect(
      visraamsFor(
        'ਰੰਗ ਅਰੁ ਰੇਖ ਭੇਖ ਕੋਊ ਕਹਿ ਨ ਸਕਤਿ ਕਿਹ ॥ ਅਚਲ ਮੂਰਤਿ ਅਨਭਉ ਪ੍ਰਕਾਸ',
        'ਰੰਗ ਅਰੁ ਰੇਖ ਭੇਖ, ਕੋਊ ਕਹਿ ਨ ਸਕਤਿ ਕਿਹ॥ ਅਚਲ ਮੂਰਤਿ; ਅਨਭਉ ਪ੍ਰਕਾਸ',
      ),
      '[{"p":3,"t":"y"},{"p":11,"t":"v"}]',
    );
  });

  test('same words spelt with other vowel signs (Nitnem Gutka / Das Granthi)', () {
    expect(
      visraamsFor(
        'ਦੀਨਨ ਕੀ ਪ੍ਰਤਿਪਾਲ ਕਰੈ ਨਿਤ ਸੰਤ ਉਬਾਰਿ ਗਨੀਮਨ ਗਾਰੈ ॥',
        'ਦੀਨਨ ਕੀ ਪ੍ਰਤਿਪਾਲ ਕਰੈ ਨਿਤ; ਸੰਤ ਉਬਾਰ, ਗਨੀਮਨ ਗਾਰੈ ॥',
      ),
      '[{"p":4,"t":"v"},{"p":6,"t":"y"}]',
    );
  });

  test('different words: no Vishrams rather than wrong ones', () {
    expect(
      visraamsFor('ਕੁਦਰਤਿ ਕੀਮ ਨ ਜਾਣੀਐ ਕਾਦਰੁ ਕਿਨਿ ਪਾਇਆ ॥੧੧॥', 'ਕੁਦਰਤਿ ਕੀਮ ਨ ਜਾਣੀਐ; ਕੇਵਡੁ ਕਾਦਰੁ ਸਿਰਜਣਹਾਰਾ ।'),
      isNull,
    );
  });

  test('a Tukk without marks gives nothing', () {
    expect(pausesOf('ਸਤਿਗੁਰ ਪ੍ਰਸਾਦਿ ॥'), isEmpty);
    expect(visraamsFor('ਸਤਿਗੁਰ ਪ੍ਰਸਾਦਿ ॥', 'ਸਤਿਗੁਰ ਪ੍ਰਸਾਦਿ ॥'), isNull);
  });

  test('only empty visraams count as missing', () {
    for (final v in [null, '', '[]', '{}', 'null']) {
      expect(hasNoVishrams(v), isTrue);
    }
    expect(hasNoVishrams('[{"p":1,"t":"v"}]'), isFalse);
  });
}
