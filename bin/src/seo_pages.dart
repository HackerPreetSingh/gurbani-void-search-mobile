// HTML for the search-engine pages of the Banis (see bin/build_seo_pages.dart).
// Pure Dart (no database, no files), so it can be tested.
import 'dart:convert';

const siteUrl = 'https://gurbani-voice-searcher.web.app';

/// Gurmukhi font of the web build (same file the app uses).
const _fontPath = '/assets/assets/fonts/NotoSansGurmukhi';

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
  final _nitnemIds = const {2, 4, 6, 9, 10, 21, 23};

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

  // ------------------------------------------------------------------ pages

  String _baniPage(SeoBani b, {SeoBani? previous, SeoBani? next}) {
    final name = _name(b);
    final url = '$siteUrl/banis/${slugOf(b.id)}/';
    final other = {if (name != b.nameEn) b.nameEn, ...?_otherNames[b.id]}.toList();
    final tukkCount = b.tukks.where((t) => !t.isHeading).length;
    final description = 'Read $name (${b.namePa}) path in Gurmukhi with Hindi and English '
        'transliteration and Vishrams (pauses). $tukkCount Tukks, free in the Gurbani Sagar app.';
    final body = StringBuffer();
    for (final t in b.tukks) {
      body.write(_tukk(t));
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
    return _page(
      title: '$name Path – ${b.namePa} | Gurbani Sagar',
      description: description,
      url: url,
      jsonLd: breadcrumb,
      main: '''
<nav class="crumbs"><a href="/">Gurbani Sagar</a> › <a href="/banis/">Banis</a></nav>
<h1><span class="pa" lang="pa">${_e(b.namePa)}</span><span class="en">${_e(name)} Path</span></h1>
${other.isEmpty ? '' : '<p class="aka">Also called: ${_e(other.join(', '))}</p>'}
<p class="intro">${_e(description)}</p>
<p class="actions"><a class="button" href="/#/nitnem/${b.id}">Open in Gurbani Sagar</a></p>
<div class="options" hidden>
  <label><input type="checkbox" data-hide="hi" checked> Hindi</label>
  <label><input type="checkbox" data-hide="en" checked> English</label>
  <label><input type="checkbox" data-hide="vishram" checked> Vishrams</label>
  <span class="legend"><b class="v">Orange</b>: main pause, <b class="y">green</b>: short pause</span>
</div>
<article class="bani">
$body</article>
<nav class="pager">
${previous == null ? '<span></span>' : '<a href="/banis/${slugOf(previous.id)}/">‹ ${_e(_name(previous))}</a>'}
${next == null ? '<span></span>' : '<a href="/banis/${slugOf(next.id)}/">${_e(_name(next))} ›</a>'}
</nav>
<p class="actions"><a class="button" href="/#/nitnem/${b.id}">Open in Gurbani Sagar</a></p>
${_nitnemLinks()}''',
    );
  }

  String _listPage() {
    String item(SeoBani b) => '<li><a href="/banis/${slugOf(b.id)}/"><span class="pa" lang="pa">'
        '${_e(b.namePa)}</span> <span class="en">${_e(_name(b))}</span></a></li>';
    final nitnem = banis.where((b) => _nitnemIds.contains(b.id)).toList();
    final rest = banis.where((b) => !_nitnemIds.contains(b.id)).toList();
    const description = 'Read Nitnem Banis and more Gurbani: Japji Sahib, Jaap Sahib, Tav Prasad Savaiye, '
        'Chaupai Sahib, Anand Sahib, Rehras Sahib, Kirtan Sohila, Sukhmani Sahib and more, '
        'in Gurmukhi with Hindi and English transliteration and Vishrams.';
    return _page(
      title: 'Nitnem Banis and Gurbani Path – Gurmukhi, Hindi, English | Gurbani Sagar',
      description: description,
      url: '$siteUrl/banis/',
      main: '''
<nav class="crumbs"><a href="/">Gurbani Sagar</a></nav>
<h1><span class="pa" lang="pa">ਬਾਣੀਆਂ</span><span class="en">Nitnem Banis and Gurbani Path</span></h1>
<p class="intro">${_e(description)}</p>
<p class="actions"><a class="button" href="/">Open Gurbani Sagar</a></p>
<h2>Nitnem</h2>
<ul class="list">${nitnem.map(item).join()}</ul>
<h2>More Banis</h2>
<ul class="list">${rest.map(item).join()}</ul>''',
    );
  }

  String _nitnemLinks() {
    final links = banis
        .where((b) => _nitnemIds.contains(b.id))
        .map((b) => '<a href="/banis/${slugOf(b.id)}/">${_e(_name(b))}</a>')
        .join(' · ');
    return '<nav class="more"><h2>Nitnem Banis</h2><p>$links · <a href="/banis/">All Banis</a></p></nav>';
  }

  String _sitemap() {
    final urls = ['$siteUrl/', '$siteUrl/banis/', for (final b in banis) '$siteUrl/banis/${slugOf(b.id)}/'];
    final entries = urls.map((u) => '  <url><loc>$u</loc></url>').join('\n');
    return '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n$entries\n</urlset>\n';
  }

  // ------------------------------------------------------------------ Tukks

  String _tukk(SeoTukk t) {
    final cls = t.isHeading ? 't head' : 't';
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

  static String _e(String s) => const HtmlEscape().convert(s);

  // ------------------------------------------------------------------ frame

  String _page({
    required String title,
    required String description,
    required String url,
    String? jsonLd,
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
<meta name="theme-color" content="#1F3A5F">
<link rel="icon" type="image/png" sizes="32x32" href="/favicon.png">
<link rel="apple-touch-icon" sizes="180x180" href="/icons/apple-touch-icon.png">
${jsonLd == null ? '' : '<script type="application/ld+json">$jsonLd</script>'}
<style>$_css</style>
</head>
<body>
<header class="top"><a href="/" class="brand"><img src="/icons/Icon-192.png" alt="" width="28" height="28">Gurbani Sagar</a></header>
<main>
$main
</main>
<footer>
<p>Gurbani text, transliterations and Vishrams: BaniDB (Khalis Foundation). Vishrams of Sri Dasam Granth: Shabad OS.</p>
<p><a href="/">Gurbani Sagar</a>: free Gurbani search by voice or first letters, Nitnem Banis, Hukamnama, Nanakshahi calendar.</p>
</footer>
<script>$_script</script>
</body>
</html>
''';
  }

  /// Vishram colours as in the app; the orange is one shade darker (deepOrange 900 instead
  /// of 800) so it passes the text contrast check on white.
  static const _css = '''
@font-face{font-family:"Noto Sans Gurmukhi";src:url("$_fontPath-Regular.ttf") format("truetype");font-weight:400;font-display:swap}
@font-face{font-family:"Noto Sans Gurmukhi";src:url("$_fontPath-Bold.ttf") format("truetype");font-weight:700;font-display:swap}
:root{--fg:#1b2430;--muted:#5b6775;--accent:#1F3A5F;--bg:#fff;--card:#f4f6f9;--v:#BF360C;--y:#2E7D32}
@media (prefers-color-scheme:dark){:root{--fg:#e6e9ee;--muted:#a3adb9;--accent:#9cc3f0;--bg:#121212;--card:#1e2329;--v:#FF8A65;--y:#81C784}}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--fg);font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;line-height:1.5}
a{color:var(--accent)}
.top{position:sticky;top:0;background:#1F3A5F;padding:.6rem 1rem;z-index:1}
.brand{color:#fff;text-decoration:none;font-weight:700;display:inline-flex;align-items:center;gap:.5rem}
.brand img{border-radius:6px}
main{max-width:46rem;margin:0 auto;padding:1rem 1.1rem 2rem}
.crumbs{font-size:.85rem;color:var(--muted)}
h1{margin:.6rem 0 .2rem;line-height:1.3}
h1 .pa{display:block;font-family:"Noto Sans Gurmukhi",sans-serif;font-size:1.9rem}
h1 .en{display:block;font-size:1.25rem;color:var(--muted);font-weight:600}
h2{font-size:1.15rem;margin:1.6rem 0 .6rem}
.aka{margin:.1rem 0;color:var(--muted);font-size:.9rem}
.intro{color:var(--muted);font-size:.95rem}
.actions{margin:1rem 0}
.button{display:inline-block;background:var(--accent);color:#fff;text-decoration:none;padding:.6rem 1.1rem;border-radius:999px;font-weight:600}
@media (prefers-color-scheme:dark){.button{color:#0d1b2a}}
.options{display:flex;flex-wrap:wrap;gap:.4rem 1rem;align-items:center;font-size:.9rem;background:var(--card);padding:.5rem .8rem;border-radius:10px;margin:0 0 1rem}
.legend{color:var(--muted)}
.bani .t{padding:.55rem 0;border-bottom:1px solid var(--card)}
.bani p{margin:0}
.bani .g{font-family:"Noto Sans Gurmukhi",sans-serif;font-size:1.45rem;line-height:1.6}
.bani .hi,.bani .en{color:var(--muted);font-size:1rem}
.bani .head{text-align:center}
.bani .head .g{font-weight:700}
b.v,b.y{font-weight:inherit}
b.v,.legend .v{color:var(--v)}
b.y,.legend .y{color:var(--y)}
body.no-hi .bani .hi,body.no-en .bani .en{display:none}
body.no-vishram b.v,body.no-vishram b.y{color:inherit}
.pager{display:flex;justify-content:space-between;gap:1rem;margin:1.5rem 0 .5rem}
.list{list-style:none;padding:0;margin:0;display:grid;grid-template-columns:repeat(auto-fill,minmax(15rem,1fr));gap:.5rem}
.list a{display:block;background:var(--card);padding:.6rem .8rem;border-radius:10px;text-decoration:none;color:var(--fg)}
.list .pa{font-family:"Noto Sans Gurmukhi",sans-serif;font-size:1.1rem;display:block}
.list .en{color:var(--muted);font-size:.9rem}
.more p{line-height:1.9}
footer{max-width:46rem;margin:0 auto;padding:1rem 1.1rem 2rem;color:var(--muted);font-size:.85rem;border-top:1px solid var(--card)}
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
