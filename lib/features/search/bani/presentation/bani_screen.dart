import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:super_sliver_list/super_sliver_list.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../../../core/constants/app_constants.dart';
import '../../domain/models/bani.dart';
import '../../domain/providers/bani_providers.dart';
import '../../../settings/domain/models/display_settings.dart';
import '../../../settings/presentation/display_settings_notifier.dart';
import '../../../settings/data/sources/settings_data_source.dart';
import '../../shared/presentation/widgets/gurbani_header.dart';
import '../../shared/presentation/widgets/gurbani_verse_view.dart';
import '../../shared/presentation/widgets/pinch_to_zoom_wrapper.dart';
import '../../shared/presentation/widgets/display_settings_dialog.dart';
import '../../shared/presentation/widgets/share_verses_button.dart';
import '../domain/bani_outline.dart';
import 'widgets/bani_jump_sheet.dart';
import 'widgets/bani_paragraph_view.dart';

const _sukhmaniSahibId = 31;
const _jaapSahibId = 4;

/// The Banis before and after [baniId] in the Banis tab, in the user's own
/// (dragged) order. Sri Guru Granth Sahib Ji (Ang reader) is skipped.
({Bani? previous, Bani? next}) _neighbours(List<Bani>? banis, int baniId) {
  final list = [for (final b in banis ?? const <Bani>[]) if (b.id != AppConstants.sggsVirtualId) b];
  final i = list.indexWhere((b) => b.id == baniId);
  if (i < 0) return (previous: null, next: null);
  return (previous: i > 0 ? list[i - 1] : null, next: i + 1 < list.length ? list[i + 1] : null);
}

/// One Bani as a single scrolling list, titled with the Bani's name. The list icon
/// opens "Jump to": every section and Pauri, built from the Nitnem DB by
/// [buildBaniOutline]. Sukhmani Sahib reopens at the last Ashtapadi read.
class BaniScreen extends ConsumerStatefulWidget {
  final int baniId;
  final String? highlightVerseId;

  const BaniScreen({super.key, required this.baniId, this.highlightVerseId});

  @override
  ConsumerState<BaniScreen> createState() => _BaniScreenState();
}

/// Everything derived from the loaded verses, rebuilt only when they or the Maryada /
/// paragraph setting change (not on every frame).
class _Prepared {
  _Prepared(this.verses, {required bool paragraphs, required bool sukhmani, required bool isDark})
      : outline = buildBaniOutline(verses) {
    if (paragraphs) {
      for (var i = 0; i < verses.length; i++) {
        if (i == 0 || verses[i].paragraph != verses[i - 1].paragraph) {
          rowStarts.add(i);
          rowsOfParagraphs.add([]);
        }
        rowsOfParagraphs.last.add(verses[i]);
        rowOfVerse.add(rowStarts.length - 1);
      }
    }
    // Sukhmani Sahib: Saloks in blue.
    colors = List.filled(verses.length, null);
    if (sukhmani) {
      var inSalok = false;
      for (var i = 0; i < verses.length; i++) {
        final bv = verses[i];
        if (bv.header > 0) {
          if (bv.verse.gurmukhi.contains('ਸਲੋਕੁ')) {
            inSalok = true;
          } else if (bv.verse.gurmukhi.contains('ਅਸਟਪਦੀ')) {
            inSalok = false;
          }
        }
        if (inSalok) colors[i] = isDark ? Colors.lightBlueAccent.shade100 : const Color(0xFF0D47A1);
      }
    }
  }

  final List<BaniVerse> verses;
  final List<BaniSection> outline;
  late final List<Color?> colors;

  /// Paragraph view (Jaap Sahib): one row per paragraph.
  final rowsOfParagraphs = <List<BaniVerse>>[];
  final rowStarts = <int>[]; // first verse index of each row
  final rowOfVerse = <int>[];
  bool get paragraphs => rowStarts.isNotEmpty;

  int rowCount() => paragraphs ? rowsOfParagraphs.length : verses.length;
  int rowFor(int verseIndex) => paragraphs ? rowOfVerse[verseIndex] : verseIndex;
  int verseFor(int row) => paragraphs ? rowStarts[row] : row;

  /// Index of the section holding [verseIndex] (the last one starting at or before it).
  int sectionAt(int verseIndex) {
    var lo = 0, hi = outline.length - 1, found = 0;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (outline[mid].index <= verseIndex) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return found;
  }
}

class _BaniScreenState extends ConsumerState<BaniScreen> {
  final _scrollController = ScrollController();
  final _listController = ListController();
  final _captureKey = GlobalKey(); // reading area, for "Share as image"
  late final SettingsDataSource _settingsSource;

  _Prepared? _prepared;
  Object? _preparedKey;
  bool _didFirstJump = false;
  int _currentSection = 0;

  bool get _isSukhmani => widget.baniId == _sukhmaniSahibId;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _settingsSource = ref.read(settingsDataSourceProvider);
    _scrollController.addListener(_trackSection);
  }

  @override
  void dispose() {
    // Sukhmani Sahib: remember the Ashtapadi being read.
    if (_isSukhmani && _prepared != null && _didFirstJump) {
      _settingsSource.saveSukhmaniAshtapadiIndex(_currentSection);
    }
    _scrollController.dispose();
    _listController.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  /// Keeps [_currentSection] = the section being read: the one at the row a third down
  /// the screen (the top row may be the end of the previous part). Marked in "Jump to",
  /// saved for Sukhmani Sahib. No rebuild while scrolling.
  void _trackSection() {
    final prepared = _prepared;
    if (prepared == null || prepared.outline.length < 2 || !_listController.isAttached) return;
    final range = _listController.visibleRange;
    if (range == null) return;
    _currentSection = prepared.sectionAt(prepared.verseFor(range.$1 + (range.$2 - range.$1) ~/ 3));
  }

  _Prepared _prepare(List<BaniVerse> rawVerses, DisplaySettings settings, bool isDark) {
    final paragraphs = widget.baniId == _jaapSahibId && settings.showJaapSahibParagraphView;
    final key = (rawVerses, settings.maryada, paragraphs, isDark);
    if (_prepared != null && _preparedKey == key) return _prepared!;

    // Maryada filter (SGPC default, Taksal, Budha Dal, Medium).
    final filtered = switch (settings.maryada) {
      BaniMaryada.taksal => rawVerses.where((v) => v.existsTaksal).toList(),
      BaniMaryada.budhaDal => rawVerses.where((v) => v.existsBudhaDal).toList(),
      BaniMaryada.medium => rawVerses.where((v) => v.existsMedium).toList(),
      _ => rawVerses.where((v) => v.existsSGPC).toList(),
    };
    _preparedKey = key;
    return _prepared = _Prepared(
      filtered.isNotEmpty ? filtered : rawVerses,
      paragraphs: paragraphs,
      sukhmani: _isSukhmani,
      isDark: isDark,
    );
  }

  /// First open: go to the searched line, or (Sukhmani Sahib) to the saved Ashtapadi.
  void _firstJump(_Prepared prepared) {
    if (_didFirstJump) return;
    _didFirstJump = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final highlight = widget.highlightVerseId;
      if (highlight != null) {
        final i = prepared.verses.indexWhere((v) => v.verse.stableId == highlight);
        if (i >= 0) _jumpTo(i, alignment: 0.3);
      } else if (_isSukhmani && prepared.outline.length > 1) {
        final saved = await _settingsSource.getSukhmaniAshtapadiIndex();
        if (mounted && saved > 0) {
          final section = saved.clamp(0, prepared.outline.length - 1);
          _jumpTo(prepared.outline[section].index);
        }
      }
    });
  }

  void _jumpTo(int verseIndex, {double alignment = 0}) {
    final prepared = _prepared;
    if (prepared == null || !_listController.isAttached || !_scrollController.hasClients) return;
    _listController.jumpToItem(
      index: prepared.rowFor(verseIndex),
      scrollController: _scrollController,
      alignment: alignment,
    );
    final section = prepared.sectionAt(verseIndex);
    _currentSection = section;
    if (_isSukhmani) _settingsSource.saveSukhmaniAshtapadiIndex(section);
  }

  Future<void> _openJumpSheet() async {
    final prepared = _prepared;
    if (prepared == null) return;
    final target = await showBaniJumpSheet(context, prepared.outline, currentSection: _currentSection);
    if (target != null && mounted) _jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final baniDetailsAsync = ref.watch(baniDetailsProvider(widget.baniId));
    final settingsAsync = ref.watch(baniSettingsProvider);
    final settings = settingsAsync.value ?? DisplaySettings.defaults();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final nav = ref.watch(banisListProvider.select((banis) => _neighbours(banis.value, widget.baniId)));
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: nav.previous == null && nav.next == null
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (nav.previous case final prev?)
                    FloatingActionButton.small(
                      heroTag: 'prev_bani',
                      tooltip: prev.namePa,
                      onPressed: () => _openBani(prev),
                      backgroundColor: cs.primary,
                      foregroundColor: cs.onPrimary,
                      child: const Icon(Icons.arrow_back_ios_new),
                    )
                  else
                    const SizedBox.shrink(),
                  if (nav.next case final next?)
                    FloatingActionButton.small(
                      heroTag: 'next_bani',
                      tooltip: next.namePa,
                      onPressed: () => _openBani(next),
                      backgroundColor: cs.primary,
                      foregroundColor: cs.onPrimary,
                      child: const Icon(Icons.arrow_forward_ios),
                    ),
                ],
              ),
            ),
      body: PinchToZoomWrapper(
        currentSize: settings.fontSizeGurmukhi,
        onSizeChanged: (newSize) => ref.read(baniSettingsProvider.notifier).updateFontSizeGurmukhi(newSize),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: baniDetailsAsync.when(
            data: (rawVerses) {
              if (rawVerses.isEmpty) {
                return Scaffold(
                  key: const ValueKey('empty'),
                  appBar: AppBar(title: const Text('Bani View')),
                  body: const Center(child: Text('Bani content not found.')),
                );
              }
              final prepared = _prepare(rawVerses, settings, isDark);
              _firstJump(prepared);
              final firstVerse = prepared.verses.first.verse;
              final outline = prepared.outline;
              final canJump = outline.fold(0, (n, s) => n + s.stanzas.length) > 1;
              final baniName = ref.watch(banisListProvider.select(
                  (banis) => banis.value?.where((b) => b.id == widget.baniId).firstOrNull?.namePa));

              return KeyedSubtree(
                key: ValueKey('data_${widget.baniId}'),
                child: RepaintBoundary(
                key: _captureKey,
                child: CustomScrollView(
                controller: _scrollController,
                // ignore: deprecated_member_use
                cacheExtent: 2000.0,
                slivers: [
                  SliverAppBar(
                    title: Text(
                      baniName ?? (firstVerse.gurmukhi.length > 20 ? 'Bani View' : firstVerse.gurmukhi),
                      overflow: TextOverflow.ellipsis,
                    ),
                    floating: true,
                    snap: true,
                    pinned: false,
                    actions: [
                      if (canJump)
                        IconButton(
                          icon: const Icon(Icons.format_list_bulleted),
                          tooltip: 'Jump to',
                          onPressed: _openJumpSheet,
                        ),
                      ShareVersesButton(
                        verses: () => [for (final bv in prepared.verses) bv.verse],
                        captureKey: _captureKey,
                        what: 'Bani',
                        title: baniName ?? 'Gurbani',
                      ),
                      IconButton(
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: () => _showSettingsDialog(context, settings),
                      ),
                    ],
                  ),
                  SliverToBoxAdapter(child: GurbaniHeader(firstVerse: firstVerse, settings: settings)),
                  SliverPadding(
                    padding: EdgeInsets.all(prepared.paragraphs ? 24 : 0),
                    sliver: SuperSliverList.builder(
                      listController: _listController,
                      itemCount: prepared.rowCount(),
                      itemBuilder: (context, row) {
                        if (prepared.paragraphs) {
                          return BaniParagraphView(
                            verses: prepared.rowsOfParagraphs[row],
                            settings: settings,
                            highlightVerseId: widget.highlightVerseId,
                            verseKeys: const {},
                          );
                        }
                        final verse = prepared.verses[row].verse;
                        return GurbaniVerseView(
                          verse: verse,
                          settings: settings,
                          isHighlighted: widget.highlightVerseId != null && verse.stableId == widget.highlightVerseId,
                          gurmukhiColor: prepared.colors[row],
                        );
                      },
                    ),
                  ),
                  // End of the Bani: the next one in the user's order, by name.
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 96),
                      child: nav.next == null
                          ? const SizedBox.shrink()
                          : Center(
                              child: FilledButton.tonalIcon(
                                onPressed: () => _openBani(nav.next!),
                                icon: const Icon(Icons.arrow_forward),
                                iconAlignment: IconAlignment.end,
                                label: Text('Next: ${nav.next!.namePa}', style: const TextStyle(fontSize: 18)),
                              ),
                            ),
                    ),
                  ),
                ],
                ),
                ),
              );
            },
            loading: () => const Center(
              key: ValueKey('loading'),
              child: Hero(tag: 'bani_loader', child: CircularProgressIndicator()),
            ),
            error: (err, stack) => Center(key: const ValueKey('error'), child: Text('Error: $err')),
          ),
        ),
      ),
    );
  }

  /// Replaces this Bani with [bani] (back still returns to the Banis list).
  void _openBani(Bani bani) => context.pushReplacement('/nitnem/${bani.id}');

  void _showSettingsDialog(BuildContext context, DisplaySettings settings) {
    showDialog(
      context: context,
      builder: (context) => DisplaySettingsDialog(
        initialSettings: settings,
        isBani: true,
        baniId: widget.baniId,
      ),
    );
  }
}
