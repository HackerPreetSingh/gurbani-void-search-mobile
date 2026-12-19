// Runs real recognizer transcripts through the app's voice matcher (same classes,
// same SQL) against a built database and reports where the correct line ranks.
//
//   dart run bin/check_voice_index.dart [path/to/shabads_offline.sqlite]
import 'dart:io';
import 'dart:typed_data';

import 'package:gurbani_voice_search/features/search/domain/services/roman_to_gurmukhi.dart';
import 'package:gurbani_voice_search/features/search/domain/services/voice_match/voice_candidates.dart';
import 'package:gurbani_voice_search/features/search/domain/services/voice_match/voice_scorer.dart';
import 'package:gurbani_voice_search/features/search/domain/services/voice_match/voice_text.dart';
import 'package:sqlite3/sqlite3.dart';

/// [what the recognizer wrote, expected line(s) separated by |]
/// Collected from the Android phone (Punjabi) and the Mac (Hindi -> Gurmukhi), 2026-12-12.
const _cases = [
  ['ਸੁਣੀ ਪੁਕਾਰ ਦਾਤਾਰ', 'ਸੁਣੀ ਪੁਕਾਰਿ ਦਾਤਾਰ ਪ੍ਰਭੁ ਗੁਰੁ ਨਾਨਕ ਜਗ ਮਾਹਿ ਪਠਾਇਆ।'],
  ['ਮਿੱਤਰ ਪਿਆਰੇ ਨੂੰ ਹਾਲ ਮੁਰੀਦਾ ਦਾ ਕਹਿਣਾ', 'ਮਿਤ੍ਰ ਪਿਆਰੇ ਨੂੰ ਹਾਲੁ ਮੁਰੀਦਾਂ ਦਾ ਕਹਣਾ ॥'],
  ['ਦੇਹ ਸ਼ਿਵਾ ਬਰਮੋਹਿ ਇਹੈ ਸ਼ੁਭ ਕਰਮਨ ਤੇ ਕਬਹੂ ਨ ਡਰੋ', 'ਦੇਹ ਸਿਵਾ ਬਰੁ ਮੋਹਿ ਇਹੈ ਸੁਭ ਕਰਮਨ ਤੇ ਕਬਹੂੰ ਨ ਟਰੋ ॥'],
  ['ਨਮਸਤੂੰ ਅਕਾਲੇ', 'ਨਮਸਤ੍ਵੰ ਅਕਾਲੇ ॥'],
  ['ਹਮਰੀ ਕਰੋ ਹਾਥ ਦੈ ਰਛਾ', 'ਹਮਰੀ ਕਰੋ ਹਾਥ ਦੈ ਰੱਛਾ ॥'],
  ['ਸਭੇ ਸਾਝੀਵਾਲ ਸਦਾਇ', 'ਸਭੇ ਸਾਝੀਵਾਲ ਸਦਾਇਨਿ ਤੂੰ ਕਿਸੈ ਨ ਦਿਸਹਿ ਬਾਹਰਾ ਜੀਉ ॥੩॥'],
  ['ਵਾਹੋ ਵਾਹੋ ਬਾਣੀ ਨਿਰੰਕਾਰ ਹੈ', 'ਵਾਹੁ ਵਾਹੁ ਬਾਣੀ ਨਿਰੰਕਾਰ ਹੈ ਤਿਸੁ ਜੇਵਡੁ ਅਵਰੁ ਨ ਕੋਇ ॥'],
  ['ਤੂੰ ਠਾਕੁਰ ਤੁਮ ਪਹਿ ਅਰਦਾਸ', 'ਤੂ ਠਾਕੁਰੁ ਤੁਮ ਪਹਿ ਅਰਦਾਸਿ ॥'],
  ['ਪਵਣ ਗੁਰੂ ਪਾਣੀ ਪਿਤ', 'ਪਵਣੁ ਗੁਰੂ ਪਾਣੀ ਪਿਤਾ ਮਾਤਾ ਧਰਤਿ ਮਹਤੁ ॥|ਪਉਣੁ ਗੁਰੂ ਪਾਣੀ ਪਿਤਾ ਮਾਤਾ ਧਰਤਿ ਮਹਤੁ ॥'],
  ['ਜੋ ਮਾਂਗੈ ਠਾਕੁਰ ਅਪਨੇ ਤੇ ਸੋਈ ਸੋਈ ਦੇਵੈ', 'ਜੋ ਮਾਗਹਿ ਠਾਕੁਰ ਅਪੁਨੇ ਤੇ ਸੋਈ ਸੋਈ ਦੇਵੈ ॥'],
  ['ਮਾਂਗਉ ਰਾਮ ਤੇ ਇੱਕ', 'ਮਾਂਗਉ ਰਾਮ ਤੇ ਇਕੁ ਦਾਨੁ ॥'],
  ['ਸਤਿਗੁਰ ਆਇਓ ਸਰ', 'ਸਤਿਗੁਰ ਆਇਓ ਸਰਣਿ ਤੁਹਾਰੀ ॥'],
  ['ਤਾਤੀ ਵਾਉ ਨਾ ਲਗਈ ਪਾਰਬ੍ਰਹਮ ਸਰਣਾਈ', 'ਤਾਤੀ ਵਾਉ ਨ ਲਗਈ ਪਾਰਬ੍ਰਹਮ ਸਰਣਾਈ ॥'],
  [
    'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ ਸੋ',
    'ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ ਸੋ ਘਰੁ ਕੇਹਾ ਜਿਤੁ ਬਹਿ ਸਰਬ ਸਮਾਲੇ ॥|ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ ਸੋ ਘਰੁ ਕੇਹਾ ਜਿਤੁ ਬਹਿ ਸਰਬ ਸਮ੍ਹਾਲੇ ॥|ਸੋ ਦਰੁ ਤੇਰਾ ਕੇਹਾ ਸੋ ਘਰੁ ਕੇਹਾ ਜਿਤੁ ਬਹਿ ਸਰਬ ਸਮੑਾਲੇ ॥',
  ],
  ['ਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ', 'ਸੁਖਮਨੀ ਸੁਖ ਅੰਮ੍ਰਿਤ ਪ੍ਰਭ ਨਾਮੁ ॥'],
  ['ਅਨੰਦੁ ਭਇਆ ਮੇਰੀ', 'ਅਨੰਦੁ ਭਇਆ ਮੇਰੀ ਮਾਏ ਸਤਿਗੁਰੂ ਮੈ ਪਾਇਆ ॥'],
  // Mac, Hindi recognizer converted to Gurmukhi ("सांस सांस समारोह गोविंद")
  ['ਸਾਂਸ ਸਾਂਸ ਸਮਾਰੋਹ ਗੋਵਿੰਦ', 'ਸਾਸਿ ਸਾਸਿ ਸਿਮਰਹੁ ਗੋਬਿੰਦ ॥'],
  // Phrases running across two lines (expected: the first line; the app opens there)
  ['ਜੇ ਸੋਚੀ ਲਖ ਵਾਰ ਚੁਪੈ ਚੁਪ ਨ ਹੋਵਈ', 'ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ ਜੇ ਸੋਚੀ ਲਖ ਵਾਰ ॥'],
  ['ਪਾਰਬ੍ਰਹਮ ਸਰਣਾਈ ਚਉਗਿਰਦ ਹਮਾਰੈ ਰਾਮ ਕਾਰ', 'ਤਾਤੀ ਵਾਉ ਨ ਲਗਈ ਪਾਰਬ੍ਰਹਮ ਸਰਣਾਈ ॥'],
  // Galaxy S23 FE, Google Punjabi online, 2026-12-14 (words dropped / misheard by Google)
  ['ਸਾ ਸਾ ਸਿਮਰਹੁ ਗੋਬਿੰਦ', 'ਸਾਸਿ ਸਾਸਿ ਸਿਮਰਹੁ ਗੋਬਿੰਦ ॥'],
  ['ਏਕਸ ਸਪੀਚ ਲਾਏ', 'ਮੇਰੇ ਮਨ ਏਕਸ ਸਿਉ ਚਿਤੁ ਲਾਇ ॥|ਹੁਕਮੁ ਬੁਝੈ ਸੋ ਜੋਗੀ ਕਹੀਐ ਏਕਸ ਸਿਉ ਚਿਤੁ ਲਾਏ ॥'],
  ['ਮੈਂ ਤੇਰੀ ਟੇਕ', 'ਮੈ ਮਨਿ ਤੇਰੀ ਟੇਕ ਮੇਰੇ ਪਿਆਰੇ ਮੈ ਮਨਿ ਤੇਰੀ ਟੇਕ ॥'],
  ['ਮੈਂ ਤੇਰੀ ਟੇਕ ਕੇ', 'ਮੈ ਮਨਿ ਤੇਰੀ ਟੇਕ ਮੇਰੇ ਪਿਆਰੇ ਮੈ ਮਨਿ ਤੇਰੀ ਟੇਕ ॥'],
];

/// `--apple`: the 11 test clips (~/whisper_poc/audio) transcribed on the Mac by Apple's
/// SpeechTranscriber (pa-IN, on-device, macOS 26+; writes romanized text), 2026-12-18.
/// Romanized text goes through [RomanToGurmukhi] first, as the app would do.
/// ("charan sharan gur ek painda…" is left out: Kabit Savaiye are not in the database.)
const appleCases = [
  ['balehari kudrat vaseya tera ant na jayi', 'ਬਲਿਹਾਰੀ ਕੁਦਰਤਿ ਵਸਿਆ ॥'],
  ['Dukhdaru, Sukh Rog Paya, Ja Sukhtam na Hui.', 'ਦੁਖੁ ਦਾਰੂ ਸੁਖੁ ਰੋਗੁ ਭਇਆ ਜਾ ਸੁਖੁ ਤਾਮਿ ਨ ਹੋਈ ॥'],
  ['Hamri karo Haath der Raksha', 'ਹਮਰੀ ਕਰੋ ਹਾਥ ਦੈ ਰੱਛਾ ॥'],
  ['Mango Ram te Ikk daan', 'ਮਾਂਗਉ ਰਾਮ ਤੇ ਇਕੁ ਦਾਨੁ ॥'],
  ['Maemon teri Tek pyare', 'ਮੈ ਮਨਿ ਤੇਰੀ ਟੇਕ ਮੇਰੇ ਪਿਆਰੇ ਮੈ ਮਨਿ ਤੇਰੀ ਟੇਕ ॥'],
  ['mere man Ekas seonchit laye', 'ਮੇਰੇ ਮਨ ਏਕਸ ਸਿਉ ਚਿਤੁ ਲਾਇ ॥'],
  ['Namastwang Akaale', 'ਨਮਸਤ੍ਵੰ ਅਕਾਲੇ ॥'],
  ['sochiaa soch na hove je Sochi lakh var', 'ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ ਜੇ ਸੋਚੀ ਲਖ ਵਾਰ ॥'],
  ['taati vaao na lag gayee.', 'ਤਾਤੀ ਵਾਉ ਨ ਲਗਈ ਪਾਰਬ੍ਰਹਮ ਸਰਣਾਈ ॥'],
  [
    'wah wah Gobind Singh aape gurchela.',
    'ਵਾਹ ਵਾਹ ਗੋਬਿੰਦ ਸਿੰਘ ਆਪੇ ਗੁਰੁ ਚੇਲਾ ॥੧॥|ਵਾਹ ਵਾਹ ਗੋਬਿੰਦ ਸਿੰਘ ਆਪੇ ਗੁਰੁ ਚੇਲਾ ॥੨॥',
  ],
];

/// Real failures from the app (test builds write `diag/voice_cases.tsv` in app support):
/// `tool/apple_speech/live_cases.tsv`, one per line: romanized text, TAB, expected line(s)
/// separated by |, optional TAB + Apple's alternatives separated by ||. Lines starting
/// with # are comments. `--no-alts` ignores the alternatives (A/B).
List<List<String>> _liveAppleCases() {
  final f = File('tool/apple_speech/live_cases.tsv');
  if (!f.existsSync()) return const [];
  return [
    for (final line in f.readAsLinesSync())
      if (line.trim().isNotEmpty && !line.startsWith('#') && line.contains('\t')) line.split('\t').take(3).toList(),
  ];
}

void main(List<String> args) {
  final files = args.where((a) => !a.startsWith('--'));
  final cases = args.contains('--apple') ? [...appleCases, ..._liveAppleCases()] : _cases;
  final path = files.isNotEmpty ? files.first : 'assets/database/shabads_offline.sqlite';
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  final blob = db.select("SELECT data FROM voice_blobs WHERE name = 'tri_counts'").first['data'] as Uint8List;
  final selector = VoiceCandidates(ByteData.sublistView(blob));
  final keyOf = db.prepare('SELECT voice_key, gurmukhi, shabad_id FROM verses WHERE id = ?');
  // `pairs` argument: also score each line joined with the next one (as the app does).
  final pairs = !args.contains('--no-pairs');

  var top1 = 0, top5 = 0;
  final times = <int>[];
  final useAlts = !args.contains('--no-alts');
  for (final c in cases) {
    final sw = Stopwatch()..start();
    String toGurmukhi(String s) => RomanToGurmukhi.isRoman(s) ? RomanToGurmukhi.convert(s) : s;
    final heard = toGurmukhi(c[0]);
    final guesses = [
      heard,
      if (useAlts && c.length > 2) ...c[2].split('||').map((s) => toGurmukhi(s.trim())).where((s) => s.isNotEmpty),
    ];
    // Each line keeps its best score over all guesses (as the app's VoiceSearchRepository).
    final best = <int, (int, double, String)>{};
    for (final guess in guesses) {
      final qWords = VoiceText.foldWords(guess);
      final qKey = qWords.join(' ');
      final codes = VoiceText.trigramCodes(qKey);
      final rows = db.select(
        'SELECT ids FROM voice_trigrams WHERE code IN (${List.filled(codes.length, '?').join(',')})',
        codes,
      );
      final cands = selector.select(rows.map((r) => r['ids'] as Uint8List), codes.length);
      for (final id in cands) {
        final r = keyOf.select([id]).first;
        var s = VoiceScorer.score(qKey, qWords, r['voice_key'] as String);
        final n = pairs ? keyOf.select([id + 1]).firstOrNull : null;
        if (n != null && n['shabad_id'] == r['shabad_id']) {
          final p = VoiceScorer.score(qKey, qWords, '${r['voice_key']} ${n['voice_key']}');
          if (p > s) s = p;
        }
        if (s > (best[id]?.$2 ?? -1)) best[id] = (id, s, r['gurmukhi'] as String);
      }
    }
    final scored = best.values.toList();
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    times.add(sw.elapsedMilliseconds);

    final expected = c[1].split('|');
    final rank = scored.take(20).toList().indexWhere((s) => expected.contains(s.$3)) + 1;
    if (rank == 1) top1++;
    if (rank >= 1 && rank <= 5) top5++;
    final mark = rank == 1 ? '✅' : (rank > 0 ? '⚠️ #$rank' : '❌');
    final shown = heard == c[0] ? c[0] : '${c[0]}  →  $heard';
    print('$mark  $shown${rank == 1 ? '' : '\n     got: ${scored.isEmpty ? '-' : scored.first.$3}'}');
  }
  times.sort();
  print(
    '\n#1: $top1/${cases.length}   top5: $top5/${cases.length}   '
    'median ${times[times.length ~/ 2]} ms, max ${times.last} ms (Mac, incl. SQLite reads)',
  );
  db.close();
}
