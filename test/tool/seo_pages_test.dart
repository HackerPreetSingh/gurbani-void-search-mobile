import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/core/constants/app_constants.dart';
import 'package:gurbani_voice_search/features/search/domain/bani_groups.dart';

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
    expect(page, contains('<a class="pcard next" href="/banis/jaap-sahib/">'));
    expect(page, contains('<a class="fab right" href="/banis/jaap-sahib/"'));
    expect(page, isNot(contains('class="fab left"'))); // first Bani: no previous
    expect(files['sitemap.xml'], contains('<loc>$siteUrl/banis/jaap-sahib/</loc>'));
    expect(files['robots.txt'], contains('Sitemap: $siteUrl/sitemap.xml'));
  });

  test('list page: the app groups, Sri Guru Granth Sahib Ji opens the app, the rest under Other', () {
    final list = SeoPages([_bani(2, 'Japji Sahib'), _bani(31, 'Sukhmani Sahib'), _bani(500, 'New One')])
        .build()['banis/index.html']!;
    expect(list, contains('ਨਿਤਨੇਮ · ਅੰਮ੍ਰਿਤ ਵੇਲਾ'));
    expect(list, contains('href="/banis/japji-sahib/"'));
    expect(list, contains('href="/#/sggs/1"'));
    expect(list, contains('Other · 1'));
    expect(list, isNot(contains('ਦਸਮ ਬਾਣੀ'))); // no pages in that group
  });

  test('Hindi gets Vishram colours only when its words match; Sukhmani Saloks are blue', () {
    final site = SeoPages([
      _bani(31, 'Sukhmani Sahib', tukks: const [
        SeoTukk(gurmukhi: 'ਸਲੋਕੁ ॥', hindi: 'सलोकु ॥', english: 'salok', vishrams: null, isHeading: true),
        SeoTukk(gurmukhi: 'ਆਦਿ ਸਚੁ ॥', hindi: 'आदि सचु ॥', english: 'aadh sach', vishrams: '[{"p":1,"t":"v"}]', isHeading: false),
        SeoTukk(gurmukhi: 'ਅਸਟਪਦੀ ॥', hindi: 'असटपदी ॥', english: 'asaTapadhee', vishrams: null, isHeading: true),
        SeoTukk(gurmukhi: 'ੴ ਸਤਿ', hindi: 'ੴ सति नामु', english: '', vishrams: '[{"p":1,"t":"v"}]', isHeading: false),
      ]),
    ]);
    final page = site.build()['banis/sukhmani-sahib/index.html']!;
    expect(page, contains('<div class="t salok"><p class="g" lang="pa">ਆਦਿ <b class="v">ਸਚੁ</b> ॥</p>'
        '<p class="hi" lang="hi">आदि <b class="v">सचु</b> ॥</p>'));
    expect(page, contains('<div class="t head"><p class="g" lang="pa">ਅਸਟਪਦੀ ॥</p>'));
    expect(page, contains('<div class="t"><p class="g" lang="pa">ੴ <b class="v">ਸਤਿ</b></p><p class="hi" lang="hi">ੴ सति नामु</p>'));
  });

  test('page groups are the same as the app Banis tab groups', () {
    expect(SeoPages.groups.length, BaniGroups.all.length);
    for (var i = 0; i < BaniGroups.all.length; i++) {
      final app = BaniGroups.all[i];
      final page = SeoPages.groups[i];
      expect(page.titlePa, app.titlePa);
      expect(page.titleEn, app.titleEn);
      expect(page.baniIds, app.baniIds);
      expect(page.colors, [for (final c in app.colors) c.toARGB32()]);
    }
    expect(SeoPages.otherGroup.titleEn, BaniGroups.other.titleEn);
    expect(sggsVirtualId, AppConstants.sggsVirtualId);
  });
}
