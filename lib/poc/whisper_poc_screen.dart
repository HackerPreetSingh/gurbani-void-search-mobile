// POC ONLY (branch poc/whisper) — not part of the shipped app.
//
// Runs on-device Whisper models (whisper.cpp via whisper_ggml) on the test
// recordings, then feeds each transcript into the app's real fuzzy voice search
// and shows where the correct line ranks, plus timings.
//
// Files are read from <app documents>/whisper_poc/:
//   models/*.bin   ggml Whisper models (e.g. surt-small-v3, large-v3-turbo)
//   clips/*.wav    16 kHz mono test recordings (file name = what was recited)
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../features/search/domain/providers/search_providers.dart';
import '../features/search/presentation/providers/voice_search_provider.dart';

/// Recording file name -> acceptable correct lines (same answer key as Phase 0).
const _expected = <String, List<String>>{
  'balihari kudrat vasya tera ant naa jaai': ['ਬਲਿਹਾਰੀ ਕੁਦਰਤਿ ਵਸਿਆ ॥', 'ਤੇਰਾ ਅੰਤੁ ਨ ਜਾਈ ਲਖਿਆ ॥੧॥ ਰਹਾਉ ॥'],
  'charan sharan gur ek painda jaaye chal satgur kot painda aage hoye let hai': [
    'ਚਰਨ ਸਰਨ ਗੁਰੁ ਏਕ ਪੈਂਡਾ ਜਾਇ ਚਲ ਸਤਿਗੁਰ ਕੋਟਿ ਪੈਂਡਾ ਆਗੇ ਹੋਇ ਲੇਤ ਹੈ ॥',
  ],
  'dukh daaru sukh rog paya jaa sukh taam naa hoi': ['ਦੁਖੁ ਦਾਰੂ ਸੁਖੁ ਰੋਗੁ ਭਇਆ ਜਾ ਸੁਖੁ ਤਾਮਿ ਨ ਹੋਈ ॥'],
  'hamri karo hath dai racha': ['ਹਮਰੀ ਕਰੋ ਹਾਥ ਦੈ ਰੱਛਾ ॥'],
  'maango ram te ek daan': ['ਮਾਂਗਉ ਰਾਮ ਤੇ ਇਕੁ ਦਾਨੁ ॥'],
  'mein mann teri tek pyare': ['ਮੈ ਮਨਿ ਤੇਰੀ ਟੇਕ ਮੇਰੇ ਪਿਆਰੇ ਮੈ ਮਨਿ ਤੇਰੀ ਟੇਕ ॥'],
  'mere mann ekas syo chit laaye': ['ਮੇਰੇ ਮਨ ਏਕਸ ਸਿਉ ਚਿਤੁ ਲਾਇ ॥'],
  'namastwang akaale': ['ਨਮਸਤ੍ਵੰ ਅਕਾਲੇ ॥'],
  'sochai soch na hovai je sochi lakh vaar': ['ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ ਜੇ ਸੋਚੀ ਲਖ ਵਾਰ ॥'],
  'taati vaao na lagai': ['ਤਾਤੀ ਵਾਉ ਨ ਲਗਈ ਪਾਰਬ੍ਰਹਮ ਸਰਣਾਈ ॥'],
  'vah vah gobind singh aape gur chela': ['ਵਾਹ ਵਾਹ ਗੋਬਿੰਦ ਸਿੰਘ ਆਪੇ ਗੁਰ ਚੇਲਾ ॥੧੮॥'],
};

/// Gurmukhi letters only (drops dandas, verse numbers, spaces) for "same line" checks.
String _canon(String s) => String.fromCharCodes(
      s.runes.where((r) => r >= 0x0A00 && r <= 0x0A7F && !(r >= 0x0A66 && r <= 0x0A6F) && r != 0x0A64 && r != 0x0A65),
    );

class _Row {
  _Row(this.clip, this.transcript, this.ms, this.rank, this.top);
  final String clip;
  final String transcript;
  final int ms;
  final int rank; // 0 = not in top 20
  final String top;
}

class WhisperPocScreen extends ConsumerStatefulWidget {
  const WhisperPocScreen({super.key, this.autorun = false});

  /// POC: run every model on every clip at start and print results (for desktop runs).
  final bool autorun;

  @override
  ConsumerState<WhisperPocScreen> createState() => _WhisperPocScreenState();
}

class _WhisperPocScreenState extends ConsumerState<WhisperPocScreen> {
  String? _baseDir;
  List<File> _models = [];
  List<File> _clips = [];
  File? _model;
  bool _running = false;
  String _status = '';
  final List<_Row> _rows = [];
  final _whisper = const Whisper(model: WhisperModel.small); // model enum unused: we pass modelPath

  @override
  void initState() {
    super.initState();
    _scan().then((_) => widget.autorun ? _runEveryModel() : null);
  }

  Future<void> _runEveryModel() async {
    for (final m in List<File>.of(_models)) {
      setState(() => _model = m);
      await _runAll();
    }
    debugPrint('POC\tALL DONE');
  }

  Future<void> _scan() async {
    final docs = await getApplicationDocumentsDirectory();
    final base = '${docs.path}/whisper_poc';
    await Directory('$base/models').create(recursive: true);
    await Directory('$base/clips').create(recursive: true);
    List<File> list(String dir, String ext) =>
        Directory(dir).listSync().whereType<File>().where((f) => f.path.endsWith(ext)).toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    setState(() {
      _baseDir = base;
      _models = list('$base/models', '.bin');
      _clips = list('$base/clips', '.wav');
      _model ??= _models.isNotEmpty ? _models.first : null;
    });
  }

  String _name(File f) => f.uri.pathSegments.last.replaceAll(RegExp(r'\.(wav|bin)$'), '');

  Future<void> _runAll() async {
    final model = _model;
    if (model == null || _clips.isEmpty) return;
    setState(() {
      _running = true;
      _rows.clear();
    });
    final repo = ref.read(voiceSearchRepositoryProvider);
    final threads = Platform.numberOfProcessors.clamp(1, 8);
    for (final clip in _clips) {
      setState(() => _status = 'Transcribing ${_name(clip)}…');
      final sw = Stopwatch()..start();
      String text;
      try {
        final res = await _whisper.transcribe(
          transcribeRequest: TranscribeRequest(
            audio: clip.path,
            language: 'pa',
            isNoTimestamps: true,
            threads: threads,
            keepModelLoaded: true,
          ),
          modelPath: model.path,
        );
        text = res.text.trim();
      } catch (e) {
        text = 'ERROR: $e';
      }
      final ms = sw.elapsedMilliseconds;
      // Same path as the app: Hindi script -> Gurmukhi, then fuzzy search.
      final transcript = VoiceSearchNotifier.sanitizeTranscript(text);
      final results = transcript.isEmpty ? const [] : await repo.search(transcript);
      final ok = (_expected[_name(clip)] ?? const <String>[]).map(_canon).toSet();
      final idx = results.indexWhere((r) => ok.contains(_canon(r.gurmukhi)));
      debugPrint('POC\t${_name(model)}\t${_name(clip)}\t${ms}ms\trank=${idx + 1}\theard=$text');
      setState(() => _rows.add(_Row(_name(clip), text, ms, idx + 1, results.isEmpty ? '-' : results.first.gurmukhi)));
    }
    await _whisper.releaseModel();
    final top1 = _rows.where((r) => r.rank == 1).length;
    final top5 = _rows.where((r) => r.rank >= 1 && r.rank <= 5).length;
    final avg = _rows.map((r) => r.ms).reduce((a, b) => a + b) ~/ _rows.length;
    debugPrint('POC\tSUMMARY\t${_name(model)}\t#1=$top1/${_rows.length}\ttop5=$top5\tavg=${avg}ms\tthreads=$threads');
    setState(() {
      _running = false;
      _status = 'Done';
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final top1 = _rows.where((r) => r.rank == 1).length;
    final top5 = _rows.where((r) => r.rank >= 1 && r.rank <= 5).length;
    final avg = _rows.isEmpty ? 0 : _rows.map((r) => r.ms).reduce((a, b) => a + b) ~/ _rows.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Whisper POC')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Folder: ${_baseDir ?? '…'}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          const SizedBox(height: 8),
          if (_models.isEmpty)
            const Text('No models found. Copy *.bin files into whisper_poc/models.')
          else
            DropdownButton<File>(
              isExpanded: true,
              value: _model,
              items: [
                for (final m in _models)
                  DropdownMenuItem(
                    value: m,
                    child: Text('${_name(m)}  (${(m.lengthSync() / 1e6).toStringAsFixed(0)} MB)'),
                  ),
              ],
              onChanged: _running ? null : (m) => setState(() => _model = m),
            ),
          Text('${_clips.length} clips'),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton(
              onPressed: _running || _model == null || _clips.isEmpty ? null : _runAll,
              child: const Text('Run all clips'),
            ),
            const SizedBox(width: 12),
            OutlinedButton(onPressed: _running ? null : _scan, child: const Text('Rescan')),
          ]),
          const SizedBox(height: 8),
          Text(_status),
          if (_rows.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '#1: $top1/${_rows.length}   top 5: $top5/${_rows.length}   avg $avg ms/clip',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ],
          for (final r in _rows)
            Card(
              margin: const EdgeInsets.only(top: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    '${r.rank == 1 ? '✅' : r.rank > 0 ? '⚠️ #${r.rank}' : '❌'}  ${r.clip}  ·  ${r.ms} ms',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text('Heard: ${r.transcript}'),
                  Text('Top result: ${r.top}', style: TextStyle(color: cs.primary)),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
