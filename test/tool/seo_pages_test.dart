import 'package:flutter_test/flutter_test.dart';

import '../../bin/src/seo_pages.dart';

SeoBani _bani(int id, String en, {List<SeoTukk>? tukks}) => SeoBani(
      id: id,
      namePa: 'ਬਾਣੀ $id',
      nameEn: en,
      tukks: tukks ??
          const [SeoTukk(gurmukhi: 'ਆਦਿ ਸਚੁ ॥', hindi: 'आदि सचु ॥', english: 'aadh sach ||', vishrams: null, isHeading: false)],
    );

void main() {
  test('slugify keeps letters and digits only', () {
    expect(SeoPages.slugify('Tav Prasad Savaiye (Sravag Sudh)'), 'tav-prasad-savaiye-sravag-sudh');
    expect(SeoPages.slugify('Phunhe Mahalla 5'), 'phunhe-mahalla-5');
  });

  test('Vishram words are marked like in the app; bad JSON leaves the text plain', () {
    expect(
      SeoPages.withVishrams('ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ', '[{"p":3,"t":"v"},{"p":"0","t":"y"}]'),
      '<b class="y">ਸੋਚੈ</b> ਸੋਚਿ ਨ <b class="v">ਹੋਵਈ</b>',
    );
    expect(SeoPages.withVishrams('ਆਦਿ ਸਚੁ', 'not json'), 'ਆਦਿ ਸਚੁ');
    expect(SeoPages.withVishrams('a <b>', null), 'a &lt;b&gt;');
  });

  test('Banis follow the default order, then by id; slugs are unique', () {
    final banis = SeoPages.order(
      [_bani(5, 'Five'), _bani(9, 'Benti Chaupai Sahib'), _bani(2, 'Japji Sahib'), _bani(7, 'Five')],
      [2, 9],
    );
    expect(banis.map((b) => b.id), [2, 9, 5, 7]);
    final site = SeoPages(banis);
    expect(site.slugOf(9), 'chaupai-sahib');
    expect(site.slugOf(5), 'five');
    expect(site.slugOf(7), 'five-7');
  });

  test('build writes the list, one page per Bani, sitemap and robots.txt', () {
    final site = SeoPages([_bani(2, 'Japji Sahib'), _bani(4, 'Jaap Sahib')]);
    final files = site.build();
    expect(files.keys, containsAll(['banis/index.html', 'banis/japji-sahib/index.html', 'banis/jaap-sahib/index.html']));
    final page = files['banis/japji-sahib/index.html']!;
    expect(page, contains('<title>Japji Sahib Path – ਬਾਣੀ 2 | Gurbani Sagar</title>'));
    expect(page, contains('href="/#/nitnem/2"'));
    expect(page, contains('<link rel="canonical" href="$siteUrl/banis/japji-sahib/">'));
    expect(page, contains('href="/banis/jaap-sahib/">Jaap Sahib ›'));
    expect(files['sitemap.xml'], contains('<loc>$siteUrl/banis/jaap-sahib/</loc>'));
    expect(files['robots.txt'], contains('Sitemap: $siteUrl/sitemap.xml'));
  });

  test('Hindi gets Vishram colours only when its words match the Gurmukhi', () {
    final site = SeoPages([
      _bani(2, 'Japji Sahib', tukks: const [
        SeoTukk(gurmukhi: 'ਆਦਿ ਸਚੁ ॥', hindi: 'आदि सचु ॥', english: 'aadh sach', vishrams: '[{"p":1,"t":"v"}]', isHeading: false),
        SeoTukk(gurmukhi: 'ੴ ਸਤਿ', hindi: 'ੴ सति नामु', english: '', vishrams: '[{"p":1,"t":"v"}]', isHeading: true),
      ]),
    ]);
    final page = site.build()['banis/japji-sahib/index.html']!;
    expect(page, contains('<p class="hi" lang="hi">आदि <b class="v">सचु</b> ॥</p>'));
    expect(page, contains('<p class="hi" lang="hi">ੴ सति नामु</p>'));
    expect(page, contains('<div class="t head">'));
  });
}
