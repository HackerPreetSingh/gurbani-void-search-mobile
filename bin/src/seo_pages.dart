// HTML for the search-engine pages of the Banis (see bin/build_seo_pages.dart).
// Pure Dart (no database, no files, no Flutter), so it can be tested.
//
// Looks like the app: the Banis tab (groups with coloured tiles) and the Bani
// screen (header band, centred Gurmukhi, Hindi in red, English in blue-grey,
// Vishram colours, Saloks of Sukhmani Sahib in blue, arrows to the next Bani).
// Colours from lib/app/theme/app_theme.dart and gurbani_verse_view.dart.
import 'dart:convert';

const siteUrl = 'https://gurbani-voice-searcher.web.app';

/// Gurmukhi font of the web build (same file the app uses).
const _fontPath = '/assets/assets/fonts/NotoSansGurmukhi';

/// Sri Guru Granth Sahib Ji in the Banis tab (`AppConstants.sggsVirtualId`): opens the Ang reader.
const sggsVirtualId = 9999999;

class SeoTukk {
  const SeoTukk({
    required this.gurmukhi,
    required this.hindi,
    required this.english,
    required this.vishrams,
    required this.isHeading,
  });

  final String gurmukhi;
  final String hindi;
  final String english;

  /// `visraams` JSON of the Tukk: `[{"p": word index, "t": "v" | "y"}]`.
  final String? vishrams;
  final bool isHeading;
}

class SeoBani {
  const SeoBani({required this.id, required this.namePa, required this.nameEn, required this.tukks});

  final int id;
  final String namePa;

  /// The app's English name ([BaniNamesEn]).
  final String nameEn;
  final List<SeoTukk> tukks;
}

/// A group of the app's Banis tab (copy of `BaniGroups.all`, which needs Flutter;
/// `test/tool/seo_pages_test.dart` checks that both stay the same).
class SeoGroup {
  const SeoGroup(this.titlePa, this.titleEn, this.icon, this.colors, this.baniIds);

  final String titlePa;
  final String titleEn;

  /// Key of [_icons].
  final String icon;

  /// Gradient (top-left to bottom-right), ARGB.
  final List<int> colors;
  final List<int> baniIds;
}

class SeoPages {
  SeoPages(this.banis) {
    final used = <String>{};
    for (final b in banis) {
      var slug = _slugOverride[b.id] ?? slugify(b.nameEn);
      if (slug.isEmpty || !used.add(slug)) {
        slug = '${slug.isEmpty ? 'bani' : slug}-${b.id}';
        used.add(slug);
      }
      _slugs[b.id] = slug;
    }
  }

  /// Banis in the app's default order ([defaultOrder], ids), the others after them by id.
  static List<SeoBani> order(List<SeoBani> banis, List<int> defaultOrder) {
    int rank(SeoBani b) {
      final i = defaultOrder.indexOf(b.id);
      return i == -1 ? 100000 + b.id : i;
    }

    return [...banis]..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  final List<SeoBani> banis;
  final _slugs = <int, String>{};

  static const groups = <SeoGroup>[
    SeoGroup('ਨਿਤਨੇਮ · ਅੰਮ੍ਰਿਤ ਵੇਲਾ', 'Nitnem: Amritvela', 'twilight', [0xFFFFB74D, 0xFFF4511E], [2, 4, 6, 7, 9, 10]),
    SeoGroup('ਨਿਤਨੇਮ · ਸ਼ਾਮ ਅਤੇ ਰਾਤ', 'Nitnem: Evening & Night', 'night', [0xFF5C6BC0, 0xFF1A237E], [21, 23, 22, 24]),
    SeoGroup('ਪ੍ਰਮੁੱਖ ਬਾਣੀਆਂ', 'Popular Banis', 'star', [0xFF26A69A, 0xFF00695C],
        [31, 90, sggsVirtualId, 3, 5, 36, 30, 32, 104, 1]),
    SeoGroup('ਦਸਮ ਬਾਣੀ', 'Dasam Bani', 'shield', [0xFF1E88E5, 0xFF0D47A1], [29, 8, 12, 13, 19, 53, 25, 26]),
    SeoGroup('ਜੀਵਨ ਸੰਸਕਾਰ', 'Life events', 'heart', [0xFFEC407A, 0xFFAD1457], [11, 40, 46, 30]),
    SeoGroup('ਰੁੱਤਾਂ, ਥਿਤੀਆਂ ਤੇ ਵਾਰ', 'Seasons, dates & weekdays', 'leaf', [0xFF66BB6A, 0xFF2E7D32],
        [27, 28, 45, 47, 48, 49, 50, 51]),
    SeoGroup('ਹੋਰ ਬਾਣੀਆਂ (ਸ੍ਰੀ ਗੁਰੂ ਗ੍ਰੰਥ ਸਾਹਿਬ)', 'More Banis from Sri Guru Granth Sahib', 'book',
        [0xFFFFCA28, 0xFFF57F17], [33, 39, 34, 35, 43, 44, 14, 15, 16, 17, 18, 41, 42, 52, 38, 79, 80, 81, 82, 83, 84, 85]),
    SeoGroup('ਵਾਰਾਂ', 'Vaaran', 'books', [0xFF8D6E63, 0xFF4E342E],
        [86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107]),
    SeoGroup('ਭਗਤ ਬਾਣੀ', 'Bhagat Bani', 'meditate', [0xFFAB47BC, 0xFF6A1B9A],
        [55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78]),
  ];

  static const otherGroup = SeoGroup('ਹੋਰ', 'Other', 'more', [0xFF78909C, 0xFF37474F], []);

  /// The two Nitnem groups (links under every Bani page).
  static final _nitnemIds = [...groups[0].baniIds, ...groups[1].baniIds];

  /// Sukhmani Sahib: its Saloks are blue in the app.
  static const _sukhmaniId = 31;

  /// Shorter or better known addresses for some Banis.
  static const _slugOverride = {6: 'tav-prasad-savaiye', 9: 'chaupai-sahib', 23: 'kirtan-sohila'};

  /// The name people search for, when it differs from the app's name.
  static const _searchName = {6: 'Tav Prasad Savaiye', 9: 'Chaupai Sahib', 23: 'Kirtan Sohila'};

  /// Other names people search with (shown under the title).
  static const _otherNames = {
    2: ['Japji', 'Jap Ji Sahib'],
    4: ['Jaap', 'Jap Sahib'],
    6: ['Sawaiye', 'Swaiye', 'Sravag Sudh'],
    9: ['Benti Chaupai', 'Kabyo Bach Benti Chaupai'],
    10: ['Anand Sahib Path'],
    21: ['Rehraas', 'So Dar Rehras'],
    23: ['Sohila Sahib', 'Kirtan Sohila Path'],
    24: ['Sikh Ardaas'],
    31: ['Sukhmani', 'Sukhmani Sahib Path'],
    36: ['Dukh Bhanjani'],
    90: ['Asa Ki Vaar', 'Aasa Di Vaar'],
  };

  String slugOf(int id) => _slugs[id]!;
  String _name(SeoBani b) => _searchName[b.id] ?? b.nameEn;
  SeoBani? _byId(int id) => banis.where((b) => b.id == id).firstOrNull;

  /// "Tav Prasad Savaiye (Sravag Sudh)" -> "tav-prasad-savaiye-sravag-sudh".
  static String slugify(String name) =>
      name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');

  /// Every file to write, by its path in the web build.
  Map<String, String> build() {
    final files = <String, String>{'banis/index.html': _listPage()};
    for (var i = 0; i < banis.length; i++) {
      files['banis/${slugOf(banis[i].id)}/index.html'] = _baniPage(
        banis[i],
        previous: i > 0 ? banis[i - 1] : null,
        next: i < banis.length - 1 ? banis[i + 1] : null,
      );
    }
    files['sitemap.xml'] = _sitemap();
    files['robots.txt'] = 'User-agent: *\nAllow: /\n\nSitemap: $siteUrl/sitemap.xml\n';
    return files;
  }

  // ------------------------------------------------------------------ Bani page

  String _baniPage(SeoBani b, {SeoBani? previous, SeoBani? next}) {
    final name = _name(b);
    final url = '$siteUrl/banis/${slugOf(b.id)}/';
    final other = {if (name != b.nameEn) b.nameEn, ...?_otherNames[b.id]}.toList();
    final tukkCount = b.tukks.where((t) => !t.isHeading).length;
    final description = 'Read $name (${b.namePa}) path in Gurmukhi with Hindi and English '
        'transliteration and Vishrams (pauses). $tukkCount Tukks, free in the Gurbani Sagar app.';
    final body = StringBuffer();
    var inSalok = false;
    for (final t in b.tukks) {
      if (b.id == _sukhmaniId && t.isHeading) {
        if (t.gurmukhi.contains('ਸਲੋਕੁ')) {
          inSalok = true;
        } else if (t.gurmukhi.contains('ਅਸਟਪਦੀ')) {
          inSalok = false;
        }
      }
      body.write(_tukk(t, salok: inSalok));
    }
    final breadcrumb = jsonEncode({
      '@context': 'https://schema.org',
      '@type': 'BreadcrumbList',
      'itemListElement': [
        {'@type': 'ListItem', 'position': 1, 'name': 'Gurbani Sagar', 'item': '$siteUrl/'},
        {'@type': 'ListItem', 'position': 2, 'name': 'Banis', 'item': '$siteUrl/banis/'},
        {'@type': 'ListItem', 'position': 3, 'name': name, 'item': url},
      ],
    });
    final appLink = '/#/nitnem/${b.id}';
    String fab(SeoBani? to, String cls, String icon, String label) => to == null
        ? ''
        : '<a class="fab $cls" href="/banis/${slugOf(to.id)}/" aria-label="$label: ${_e(_name(to))}" '
            'title="${_e(_name(to))}">${_svg(icon)}</a>';
    String pagerCard(SeoBani? to, String cls, String label) => to == null
        ? '<span></span>'
        : '<a class="pcard $cls" href="/banis/${slugOf(to.id)}/"><small>$label</small>'
            '<span class="pa" lang="pa">${_e(to.namePa)}</span><span class="en">${_e(_name(to))}</span></a>';
    return _page(
      title: '$name Path – ${b.namePa} | Gurbani Sagar',
      description: description,
      url: url,
      jsonLd: breadcrumb,
      bar: '''
<a class="icon-btn" href="/banis/" aria-label="All Banis">${_svg('back')}</a>
<span class="bar-title pa" lang="pa">${_e(b.namePa)}</span>
<a class="open-app" href="$appLink">${_svg('open')}<span>Open in app</span></a>''',
      band: '''
<h1><span class="pa" lang="pa">${_e(b.namePa)}</span><span class="en">${_e(name)} Path</span></h1>
${other.isEmpty ? '' : '<p class="aka">Also called: ${_e(other.join(', '))}</p>'}
<p class="intro">${_e(description)}</p>''',
      main: '''
<div class="options" hidden>
<label class="chip"><input type="checkbox" data-hide="hi" checked><span>ਹਿੰ Hindi</span></label>
<label class="chip"><input type="checkbox" data-hide="en" checked><span>Aa English</span></label>
<label class="chip"><input type="checkbox" data-hide="vishram" checked><span>Vishrams</span></label>
</div>
<p class="legend"><b class="v">Orange</b>: main pause · <b class="y">Green</b>: short pause</p>
<article class="bani">
$body</article>
<p class="center"><a class="cta" href="$appLink">${_svg('open')}<span>Open $name in Gurbani Sagar</span></a></p>
<nav class="pager">${pagerCard(previous, 'prev', '‹ Previous')}${pagerCard(next, 'next', 'Next ›')}</nav>
${_nitnemLinks()}
${fab(previous, 'left', 'left', 'Previous Bani')}${fab(next, 'right', 'right', 'Next Bani')}''',
    );
  }

  String _tukk(SeoTukk t, {required bool salok}) {
    final cls = ['t', if (t.isHeading) 'head', if (salok) 'salok'].join(' ');
    final hindi = t.hindi.isEmpty
        ? ''
        : '<p class="hi" lang="hi">${_wordCount(t.hindi) == _wordCount(t.gurmukhi) ? withVishrams(t.hindi, t.vishrams) : _e(t.hindi)}</p>';
    final english = t.english.isEmpty ? '' : '<p class="en">${_e(t.english)}</p>';
    return '<div class="$cls"><p class="g" lang="pa">${withVishrams(t.gurmukhi, t.vishrams)}</p>$hindi$english</div>\n';
  }

  static int _wordCount(String s) => s.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

  /// [text] with the Vishram words marked, like the app's VishramService:
  /// `<b class="v">` main pause (orange), `<b class="y">` short pause (green).
  /// Positions are word numbers; unreadable JSON leaves the text plain.
  static String withVishrams(String text, String? vishramsJson) {
    final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final marks = <int, String>{};
    if (vishramsJson != null && vishramsJson.isNotEmpty && vishramsJson != '[]') {
      try {
        for (final v in jsonDecode(vishramsJson) as List) {
          final p = v['p'];
          final i = p is int ? p : int.tryParse('$p');
          final t = v['t'];
          if (i != null && (t == 'v' || t == 'y')) marks.putIfAbsent(i, () => t as String);
        }
      } catch (_) {
        marks.clear();
      }
    }
    return [
      for (var i = 0; i < words.length; i++)
        marks[i] == null ? _e(words[i]) : '<b class="${marks[i]}">${_e(words[i])}</b>',
    ].join(' ');
  }

  // ------------------------------------------------------------------ list page

  /// The app's groups with the Banis there are pages for; Banis in no group go to "Other".
  List<(SeoGroup, List<int>)> _arranged() {
    final rank = {for (var i = 0; i < banis.length; i++) banis[i].id: i};
    final placed = <int>{};
    final result = <(SeoGroup, List<int>)>[];
    for (final g in groups) {
      final ids = [for (final id in g.baniIds) if (rank.containsKey(id) || id == sggsVirtualId) id]
        ..sort((a, b) => (rank[a] ?? _sggsRank).compareTo(rank[b] ?? _sggsRank));
      placed.addAll(ids);
      if (ids.isNotEmpty) result.add((g, ids));
    }
    final rest = [for (final b in banis) if (!placed.contains(b.id)) b.id];
    if (rest.isNotEmpty) result.add((otherGroup, rest));
    return result;
  }

  /// Where Sri Guru Granth Sahib Ji sits in the default order (after Aasa Di Vaar).
  int get _sggsRank {
    final asa = banis.indexWhere((b) => b.id == 90);
    return asa == -1 ? banis.length : asa;
  }

  String _listPage() {
    const description = 'Read Nitnem Banis and more Gurbani: Japji Sahib, Jaap Sahib, Tav Prasad Savaiye, '
        'Chaupai Sahib, Anand Sahib, Rehras Sahib, Kirtan Sohila, Sukhmani Sahib and more, '
        'in Gurmukhi with Hindi and English transliteration and Vishrams.';
    final sections = StringBuffer();
    for (final (g, ids) in _arranged()) {
      final grad = 'linear-gradient(135deg,${_css(g.colors[0])},${_css(g.colors[1])})';
      final rows = StringBuffer();
      for (final id in ids) {
        final String href, pa, en;
        if (id == sggsVirtualId) {
          (href, pa, en) = ('/#/sggs/1', 'ਸ੍ਰੀ ਗੁਰੂ ਗ੍ਰੰਥ ਸਾਹਿਬ ਜੀ', 'Sri Guru Granth Sahib Ji (opens in the app)');
        } else {
          final b = _byId(id)!;
          (href, pa, en) = ('/banis/${slugOf(id)}/', b.namePa, _name(b));
        }
        rows.write('<li><a class="row" href="$href"><i class="bar" style="background:$grad"></i>'
            '<span class="names"><span class="pa" lang="pa">${_e(pa)}</span><span class="en">${_e(en)}</span></span>'
            '${_svg('chevron')}</a></li>');
      }
      sections.write('''
<section class="group">
<h2><i class="tile" style="background:$grad">${_svg(g.icon)}</i><span><span class="pa" lang="pa">${_e(g.titlePa)}</span>
<span class="sub">${_e(g.titleEn)} · ${ids.length}</span></span></h2>
<ul>$rows</ul>
</section>''');
    }
    return _page(
      title: 'Nitnem Banis and Gurbani Path – Gurmukhi, Hindi, English | Gurbani Sagar',
      description: description,
      url: '$siteUrl/banis/',
      bar: '''
<a class="brand" href="/"><img src="/icons/Icon-192.png" alt="" width="28" height="28"><span>Gurbani Sagar</span></a>
<a class="open-app" href="/#/nitnem">${_svg('open')}<span>Open in app</span></a>''',
      band: '''
<h1><span class="pa" lang="pa">ਬਾਣੀਆਂ</span><span class="en">Nitnem Banis and Gurbani Path</span></h1>
<p class="intro">${_e(description)}</p>''',
      main: '''
<div class="groups">$sections
</div>''',
    );
  }

  String _nitnemLinks() {
    final links = [
      for (final id in _nitnemIds)
        if (_byId(id) case final b?) '<a class="pill" href="/banis/${slugOf(id)}/">${_e(_name(b))}</a>',
      '<a class="pill" href="/banis/">All Banis</a>',
    ].join();
    return '<nav class="more"><h2>Nitnem Banis</h2><p>$links</p></nav>';
  }

  String _sitemap() {
    final urls = ['$siteUrl/', '$siteUrl/banis/', for (final b in banis) '$siteUrl/banis/${slugOf(b.id)}/'];
    final entries = urls.map((u) => '  <url><loc>$u</loc></url>').join('\n');
    return '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n$entries\n</urlset>\n';
  }

  static String _e(String s) => const HtmlEscape().convert(s);
  static String _css(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  // ------------------------------------------------------------------ frame

  String _page({
    required String title,
    required String description,
    required String url,
    String? jsonLd,
    required String bar,
    required String band,
    required String main,
  }) {
    return '''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${_e(title)}</title>
<meta name="description" content="${_e(description)}">
<link rel="canonical" href="$url">
<meta property="og:type" content="article">
<meta property="og:site_name" content="Gurbani Sagar">
<meta property="og:title" content="${_e(title)}">
<meta property="og:description" content="${_e(description)}">
<meta property="og:url" content="$url">
<meta property="og:image" content="$siteUrl/icons/Icon-512.png">
<meta name="twitter:card" content="summary">
<meta name="theme-color" content="#FBF8F1" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#0E1420" media="(prefers-color-scheme: dark)">
<link rel="icon" type="image/png" sizes="32x32" href="/favicon.png">
<link rel="apple-touch-icon" sizes="180x180" href="/icons/apple-touch-icon.png">
<link rel="preload" href="$_fontPath-Bold.ttf" as="font" type="font/ttf" crossorigin>
${jsonLd == null ? '' : '<script type="application/ld+json">$jsonLd</script>'}
<style>$_style</style>
</head>
<body>
<div class="appbar">$bar</div>
<header class="band"><div class="band-in">$band</div></header>
<main>
$main
</main>
<footer>
<p><a href="/">Gurbani Sagar</a>: free Gurbani search by voice or first letters, Nitnem Banis with Vishrams,
today's Hukamnama, Nanakshahi calendar and path tracker. On the web and for Android.</p>
<p>Gurbani text, transliterations and Vishrams: BaniDB (Khalis Foundation). Vishrams of Sri Dasam Granth: Shabad OS.</p>
</footer>
<script>$_script</script>
</body>
</html>
''';
  }

  /// Small Material icons (24 × 24) as inline pictures.
  static String _svg(String name) =>
      '<svg viewBox="0 0 24 24" aria-hidden="true" class="ic"><path d="${_icons[name]}"/></svg>';

  static const _icons = {
    'twilight': 'M6.76 4.84l-1.8-1.79-1.41 1.41 1.79 1.79 1.42-1.41zM4 10.5H1v2h3v-2zm9-9.95h-2V3.5h2V.55zm7.45 '
        '3.91l-1.41-1.41-1.79 1.79 1.41 1.41 1.79-1.79zm-3.21 13.7l1.79 1.8 1.41-1.41-1.8-1.79-1.4 1.4zM20 '
        '10.5v2h3v-2h-3zm-8-5c-3.31 0-6 2.69-6 6s2.69 6 6 6 6-2.69 6-6-2.69-6-6-6zm-1 16.95h2V19.5h-2v2.95zm-7.45-3.91l1.41 '
        '1.41 1.79-1.8-1.41-1.41-1.79 1.8z',
    'night': 'M12 3a9 9 0 1 0 9 9c0-.46-.04-.92-.1-1.36a5.389 5.389 0 0 1-4.4 2.26 5.403 5.403 0 0 1-3.14-9.8c-.44-.06-.9-.1-1.36-.1z',
    'star': 'M12 17.27L18.18 21l-1.64-7.03L22 9.24l-7.19-.61L12 2 9.19 8.63 2 9.24l5.46 4.73L5.82 21z',
    'shield': 'M12 1L3 5v6c0 5.55 3.84 10.74 9 12 5.16-1.26 9-6.45 9-12V5l-9-4z',
    'heart': 'M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 '
        '14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z',
    'leaf': 'M6.05 8.05a7.007 7.007 0 0 0-.02 9.88c1.47-3.4 4.09-6.24 7.36-7.93A15.952 15.952 0 0 0 8.58 19.4c2.6 '
        '1.23 5.8.78 7.95-1.37C19.99 14.56 20 4 20 4S9.44 4.01 6.05 8.05z',
    'book': 'M18 2H6c-1.1 0-2 .9-2 2v16c0 1.1.9 2 2 2h12c1.1 0 2-.9 2-2V4c0-1.1-.9-2-2-2zM6 4h5v8l-2.5-1.5L6 12V4z',
    'books': 'M4 6H2v14c0 1.1.9 2 2 2h14v-2H4V6zm16-4H8c-1.1 0-2 .9-2 2v12c0 1.1.9 2 2 2h12c1.1 0 2-.9 2-2V4c0-1.1-.9-2-2-2zm-1 '
        '9H9V9h10v2zm-4 4H9v-2h6v2zm4-8H9V5h10v2z',
    'meditate': 'M12 2a2 2 0 1 1 0 4 2 2 0 0 1 0-4zm9 14v-2c-2.24 0-4.16-.96-5.6-2.68l-1.34-1.6A1.98 1.98 0 0 0 12.53 '
        '9h-1.05c-.59 0-1.15.26-1.53.72l-1.34 1.6C7.16 13.04 5.24 14 3 14v2c2.77 0 5.19-1.17 7-3.25V15l-3.88 '
        '1.55c-.67.27-1.12.93-1.12 1.66C5 19.2 5.8 20 6.79 20H9v-.5a2.5 2.5 0 0 1 2.5-2.5h3c.28 0 .5.22.5.5s-.22.5-.5.5h-3c-.83 '
        '0-1.5.67-1.5 1.5v.5h7.21c.99 0 1.79-.8 1.79-1.79 0-.73-.45-1.39-1.12-1.66L14 15v-2.25c1.81 2.08 4.23 3.25 7 3.25z',
    'more': 'M6 10c-1.1 0-2 .9-2 2s.9 2 2 2 2-.9 2-2-.9-2-2-2zm12 0c-1.1 0-2 .9-2 2s.9 2 2 2 2-.9 2-2-.9-2-2-2zm-6 '
        '0c-1.1 0-2 .9-2 2s.9 2 2 2 2-.9 2-2-.9-2-2-2z',
    'chevron': 'M10 6L8.59 7.41 13.17 12l-4.58 4.59L10 18l6-6z',
    'left': 'M15.41 7.41L14 6l-6 6 6 6 1.41-1.41L10.83 12z',
    'right': 'M10 6L8.59 7.41 13.17 12l-4.58 4.59L10 18l6-6z',
    'back': 'M20 11H7.83l5.59-5.59L12 4l-8 8 8 8 1.41-1.41L7.83 13H20v-2z',
    'open': 'M19 19H5V5h7V3H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14c1.1 0 2-.9 2-2v-7h-2v7zM14 3v2h3.59l-9.83 9.83 1.41 '
        '1.41L19 6.41V10h2V3h-7z',
  };

  /// Colours of the app (AppPalette, GurbaniVerseView, GurbaniHeader); day and night follow the
  /// phone's or computer's setting. The Vishram orange (deepOrange 900 instead of 800) and the
  /// blue-grey (600 instead of 500) are one shade darker than the app's, for the text contrast check.
  static const _style = '''
@font-face{font-family:"Noto Sans Gurmukhi";src:url("$_fontPath-Regular.ttf") format("truetype");font-weight:400;font-display:swap}
@font-face{font-family:"Noto Sans Gurmukhi";src:url("$_fontPath-Bold.ttf") format("truetype");font-weight:700;font-display:swap}
:root{--bg:#FBF8F1;--fg:#1C1B1F;--muted:#4F5B6B;--primary:#1F3A5F;--on-primary:#fff;--band:#EFF1F1;--card:#fff;
--outline:#E2D9C6;--chip:#FBE9C2;--on-chip:#4A3300;--g:#000;--hi:#B71C1C;--en:#546E7A;--salok:#0D47A1;
--v:#BF360C;--y:#2E7D32;--sub:#546E7A}
@media (prefers-color-scheme:dark){:root{--bg:#0E1420;--fg:#F3EEE3;--muted:#A9B4C6;--primary:#9DB4D6;--on-primary:#0E1F36;
--band:#172033;--card:#172033;--outline:#2A3549;--chip:#4A3A10;--on-chip:#FBE3A6;--g:#fff;--hi:#EF9A9A;--en:#B0BEC5;
--salok:#80D8FF;--v:#FF8A65;--y:#81C784;--sub:#B0BEC5}}
*{box-sizing:border-box}
html{-webkit-text-size-adjust:100%}
body{margin:0;background:var(--bg);color:var(--fg);font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;line-height:1.5}
a{color:var(--primary)}
.pa{font-family:"Noto Sans Gurmukhi",system-ui,sans-serif}
.ic{width:24px;height:24px;fill:currentColor;flex:none}
.appbar{position:sticky;top:0;z-index:2;display:flex;align-items:center;gap:.5rem;min-height:56px;padding:.25rem .75rem;
background:var(--bg);border-bottom:1px solid var(--outline)}
.icon-btn{display:inline-flex;padding:.5rem;border-radius:50%;color:var(--primary)}
.icon-btn:hover{background:var(--band)}
.bar-title{font-size:1.35rem;font-weight:700;flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.brand{display:inline-flex;align-items:center;gap:.6rem;flex:1;color:var(--fg);text-decoration:none;font-weight:700;font-size:1.3rem}
.brand img{border-radius:7px}
.open-app,.cta{display:inline-flex;align-items:center;gap:.4rem;background:var(--primary);color:var(--on-primary);
text-decoration:none;font-weight:600;border-radius:999px;white-space:nowrap}
.open-app{padding:.45rem .9rem .45rem .7rem;font-size:.9rem}
.open-app .ic{width:18px;height:18px}
.cta{padding:.75rem 1.3rem;margin:1.5rem 0 .5rem}
main{max-width:1000px;margin:0 auto;padding:0 0 2rem}
.band{background:var(--band);text-align:center;padding:1.5rem 1rem 1.25rem}
.band-in{max-width:1000px;margin:0 auto}
h1{margin:0;line-height:1.3}
h1 .pa{display:block;font-size:1.75rem;font-weight:700;color:var(--g)}
h1 .en{display:block;font-size:1.05rem;font-weight:600;color:var(--sub);margin-top:.15rem}
.aka{margin:.35rem 0 0;color:var(--muted);font-size:.85rem}
.intro{margin:.6rem auto 0;max-width:40rem;color:var(--muted);font-size:.85rem}
.options{display:flex;flex-wrap:wrap;justify-content:center;gap:.5rem;padding:1rem 1rem 0}
.chip{display:inline-flex;align-items:center;border:1px solid var(--outline);border-radius:8px;padding:.35rem .8rem;
font-size:.9rem;font-weight:600;color:var(--muted);cursor:pointer;user-select:none;background:var(--card)}
.chip input{position:absolute;opacity:0;width:1px;height:1px}
.chip:has(input:checked){background:var(--chip);color:var(--on-chip);border-color:transparent}
.chip:has(input:focus-visible){outline:2px solid var(--primary);outline-offset:2px}
.legend{text-align:center;font-size:.8rem;color:var(--muted);margin:.6rem 0 .25rem}
.legend b{font-weight:600}
.bani{padding:.5rem 1.25rem 0;text-align:center}
.bani .t{padding:.3rem 0 .55rem}
.bani p{margin:0}
.bani .g{font-family:"Noto Sans Gurmukhi",system-ui,sans-serif;font-weight:700;font-size:1.65rem;line-height:1.55;color:var(--g)}
.bani .hi{color:var(--hi);font-size:1.15rem;font-weight:600;margin-top:.15rem}
.bani .en{color:var(--en);font-size:1rem;font-weight:600;margin-top:.1rem}
.bani .salok .g,.bani .salok .hi,.bani .salok .en{color:var(--salok)}
.bani .salok .en{opacity:.82}
@media (min-width:700px){.bani .g{font-size:1.9rem}.bani .hi{font-size:1.3rem}.bani .en{font-size:1.1rem}}
b.v,b.y{font-weight:inherit}
b.v{color:var(--v)}
b.y{color:var(--y)}
body.no-hi .bani .hi,body.no-en .bani .en,body.no-vishram .legend{display:none}
body.no-vishram b.v,body.no-vishram b.y{color:inherit}
.center{text-align:center}
.pager{display:grid;grid-template-columns:1fr 1fr;gap:.75rem;padding:1rem 1rem 0}
.pcard{display:flex;flex-direction:column;gap:.1rem;padding:.75rem 1rem;border:1px solid var(--outline);border-radius:20px;
background:var(--card);text-decoration:none;color:var(--fg)}
.pcard.next{text-align:right}
.pcard small{color:var(--muted);font-weight:600}
.pcard .pa{font-size:1.15rem;font-weight:700}
.pcard .en{font-size:.85rem;color:var(--muted)}
.more{padding:1rem}
.more h2{font-size:1rem;margin:.5rem 0 .6rem;text-align:center}
.more p{display:flex;flex-wrap:wrap;justify-content:center;gap:.4rem;margin:0}
.pill{border:1px solid var(--outline);background:var(--card);border-radius:999px;padding:.3rem .8rem;font-size:.85rem;
text-decoration:none;color:var(--fg)}
.fab{position:fixed;bottom:16px;z-index:2;display:inline-flex;align-items:center;justify-content:center;width:40px;height:40px;
border-radius:10px;background:#1F3A5F;color:#fff;box-shadow:0 2px 6px rgba(0,0,0,.3)}
.fab.left{left:8px}.fab.right{right:8px}
.groups{padding:.5rem .5rem 0}
.group h2{display:flex;align-items:center;gap:.75rem;margin:1rem .5rem .25rem;font-size:1.1rem}
.group h2 .pa{display:block;font-weight:700}
.group h2 .sub{display:block;font-size:.78rem;font-weight:600;color:var(--muted)}
.tile{display:inline-flex;align-items:center;justify-content:center;width:40px;height:40px;border-radius:10px;color:#fff;flex:none}
.group ul{list-style:none;margin:0;padding:0}
.row{display:flex;align-items:center;gap:1rem;padding:.55rem .75rem .55rem 1rem;text-decoration:none;color:var(--fg);border-radius:12px}
.row:hover{background:var(--band)}
.row .bar{width:6px;height:32px;border-radius:3px;flex:none}
.names{flex:1;min-width:0}
.names .pa{display:block;font-size:1.3rem;font-weight:700;line-height:1.35}
.names .en{display:block;font-size:.85rem;color:var(--muted)}
.row .ic{color:var(--muted)}
@media (min-width:900px){.group ul{display:grid;grid-template-columns:1fr 1fr;column-gap:.5rem}}
footer{max-width:1000px;margin:1rem auto 0;padding:1rem 1.25rem 4.5rem;color:var(--muted);font-size:.82rem;
border-top:1px solid var(--outline)}
footer p{margin:.3rem 0}
''';

  /// Hindi / English / Vishram switches (remembered in the browser).
  static const _script = '''
(function(){var o=document.querySelector('.options');if(!o)return;o.hidden=false;
o.querySelectorAll('input').forEach(function(c){var k='seo-hide-'+c.dataset.hide;
var off=false;try{off=localStorage.getItem(k)==='1'}catch(e){}
c.checked=!off;document.body.classList.toggle('no-'+c.dataset.hide,off);
c.addEventListener('change',function(){document.body.classList.toggle('no-'+c.dataset.hide,!c.checked);
try{localStorage.setItem(k,c.checked?'0':'1')}catch(e){}});});})();
''';
}
