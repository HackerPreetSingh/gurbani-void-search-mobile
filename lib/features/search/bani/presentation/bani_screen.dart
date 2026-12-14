import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../domain/models/bani.dart';
import '../../domain/providers/bani_providers.dart';
import '../../../settings/domain/models/display_settings.dart';
import '../../../settings/presentation/display_settings_notifier.dart';
import '../../../settings/data/sources/settings_data_source.dart';
import '../../shared/presentation/widgets/gurbani_header.dart';
import '../../shared/presentation/widgets/gurbani_verse_view.dart';
import '../../shared/presentation/widgets/pinch_to_zoom_wrapper.dart';
import '../../shared/presentation/widgets/display_settings_dialog.dart';
import 'widgets/bani_paragraph_view.dart';

class BaniScreen extends ConsumerStatefulWidget {
  final int baniId;
  final String? highlightVerseId;

  const BaniScreen({super.key, required this.baniId, this.highlightVerseId});

  @override
  ConsumerState<BaniScreen> createState() => _BaniScreenState();
}

class _BaniScreenState extends ConsumerState<BaniScreen> {
  final Map<String, GlobalKey> _verseKeys = {};
  
  // Pagination for Sukhmani Sahib
  int _currentSectionIndex = 0;
  final List<List<BaniVerse>> _sections = [];
  bool _isBottomNavVisible = true;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    if (widget.baniId == 31 && widget.highlightVerseId == null) {
      _loadSavedSukhmaniAshtapadi();
    }
  }

  Future<void> _loadSavedSukhmaniAshtapadi() async {
    try {
      final savedIndex = await ref.read(settingsDataSourceProvider).getSukhmaniAshtapadiIndex();
      if (mounted && widget.highlightVerseId == null) {
        setState(() {
          _currentSectionIndex = savedIndex.clamp(0, 23);
        });
      }
    } catch (_) {}
  }

  void _onAshtapadiChanged(int newIndex) {
    final clamped = newIndex.clamp(0, _sections.isNotEmpty ? _sections.length - 1 : 23);
    setState(() {
      _currentSectionIndex = clamped;
      _verseKeys.clear(); // Reset keys for new section
    });
    ref.read(settingsDataSourceProvider).saveSukhmaniAshtapadiIndex(clamped);
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  void _prepareSections(List<BaniVerse> allVerses) {
    if (widget.baniId != 31 || _sections.isNotEmpty) return;

    List<BaniVerse> currentGroup = [];
    for (var v in allVerses) {
      if (v.header > 0 && v.verse.gurmukhi.contains('ਸਲੋਕੁ') && currentGroup.length > 5) {
        _sections.add(List.from(currentGroup));
        currentGroup.clear();
      }
      currentGroup.add(v);
    }
    if (currentGroup.isNotEmpty) {
      _sections.add(currentGroup);
    }

    // If highlight is requested, find which section it's in
    if (widget.highlightVerseId != null) {
      for (int i = 0; i < _sections.length; i++) {
        if (_sections[i].any((v) => v.verse.stableId == widget.highlightVerseId)) {
          _currentSectionIndex = i;
          break;
        }
      }
      _scrollToHighlightedVerse();
    }
  }

  void _scrollToHighlightedVerse() {
    if (!mounted || widget.highlightVerseId == null) return;
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 300), () {
        final key = _verseKeys[widget.highlightVerseId];
        if (key != null && key.currentContext != null) {
          Scrollable.ensureVisible(
            key.currentContext!,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOutCubic,
            alignment: 0.1,
          );
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final baniDetailsAsync = ref.watch(baniDetailsProvider(widget.baniId));
    final settingsAsync = ref.watch(baniSettingsProvider);
    final settings = settingsAsync.value ?? DisplaySettings.defaults();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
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

              // Dynamic Maryada filtering (SGPC Default, Taksal, Budha Dal, Medium)
              final List<BaniVerse> allVerses = switch (settings.maryada) {
                BaniMaryada.taksal => rawVerses.where((v) => v.existsTaksal).toList(),
                BaniMaryada.budhaDal => rawVerses.where((v) => v.existsBudhaDal).toList(),
                BaniMaryada.medium => rawVerses.where((v) => v.existsMedium).toList(),
                _ => rawVerses.where((v) => v.existsSGPC).toList(),
              };
              final List<BaniVerse> activeVerses = allVerses.isNotEmpty ? allVerses : rawVerses;

              final bool isSukhmaniSahib = widget.baniId == 31;
              if (isSukhmaniSahib) {
                _prepareSections(activeVerses);
              }

              final verses = isSukhmaniSahib ? _sections[_currentSectionIndex] : activeVerses;
              final firstVerse = activeVerses.first.verse;
              final bool isJaapSahibParagraph = widget.baniId == 4 && settings.showJaapSahibParagraphView;

              // Pre-calculate Salok Body colors for Sukhmani Sahib
              final List<Color?> verseColors = List.filled(verses.length, null);
              if (isSukhmaniSahib) {
                bool inSalokBody = false;
                for (int i = 0; i < verses.length; i++) {
                  final bv = verses[i];
                  if (bv.header > 0) {
                    if (bv.verse.gurmukhi.contains('ਸਲੋਕੁ')) {
                      inSalokBody = true;
                    } else if (bv.verse.gurmukhi.contains('ਅਸਟਪਦੀ')) {
                      inSalokBody = false;
                    }
                  }
                  if (inSalokBody) {
                    verseColors[i] = isDark ? Colors.lightBlueAccent.shade100 : const Color(0xFF0D47A1);
                  }
                }
              }

                return Stack(
                  children: [
                    NotificationListener<UserScrollNotification>(
                      onNotification: (notification) {
                        if (isSukhmaniSahib) {
                          if (notification.direction == ScrollDirection.reverse && _isBottomNavVisible) {
                            setState(() => _isBottomNavVisible = false);
                          } else if (notification.direction == ScrollDirection.forward && !_isBottomNavVisible) {
                            setState(() => _isBottomNavVisible = true);
                          }
                        }
                        return false;
                      },
                      child: CustomScrollView(
                        key: ValueKey('data_${widget.baniId}_$_currentSectionIndex'),
                        // [AI_GUARD:PERMANENT_LOG] Each section section renders independently for better performance
                        // ignore: deprecated_member_use
                        cacheExtent: 2000.0, 
                        slivers: [
                          SliverAppBar(
                            title: isSukhmaniSahib
                                ? InkWell(
                                    onTap: _showAshtapadiJumpDialog,
                                    borderRadius: BorderRadius.circular(8),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text('Ashtapadi ${_currentSectionIndex + 1}'),
                                          const SizedBox(width: 4),
                                          const Icon(Icons.arrow_drop_down, size: 22),
                                        ],
                                      ),
                                    ),
                                  )
                                : Text(firstVerse.gurmukhi.length > 20 ? 'Bani View' : firstVerse.gurmukhi),
                            floating: true, 
                            snap: true,
                            pinned: false,
                            actions: [
                              IconButton(
                                icon: const Icon(Icons.settings_outlined),
                                onPressed: () => _showSettingsDialog(context, settings),
                              ),
                            ],
                          ),
                          // Only show header on page 1 of Sukhmani or for other Banis
                          if (_currentSectionIndex == 0 || !isSukhmaniSahib)
                            SliverToBoxAdapter(
                              child: GurbaniHeader(firstVerse: firstVerse),
                            ),
                          if (isJaapSahibParagraph)
                            SliverPadding(
                              padding: const EdgeInsets.all(24),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, pIndex) {
                                    final List<int> pIds = verses.map((v) => v.paragraph ?? 0).toSet().toList()..sort();
                                    final pId = pIds[pIndex];
                                    final pVerses = verses.where((v) => (v.paragraph ?? 0) == pId).toList();

                                    return BaniParagraphView(
                                      verses: pVerses,
                                      settings: settings,
                                      highlightVerseId: widget.highlightVerseId,
                                      verseKeys: _verseKeys,
                                    );
                                  },
                                  childCount: verses.map((v) => v.paragraph ?? 0).toSet().length,
                                ),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: EdgeInsets.zero,
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    final baniVerse = verses[index];
                                    final verse = baniVerse.verse;
                                    final isHighlighted = widget.highlightVerseId != null && verse.stableId == widget.highlightVerseId;
                                    final key = _verseKeys.putIfAbsent(verse.stableId, () => GlobalKey());

                                    return GurbaniVerseView(
                                      key: key,
                                      verse: verse,
                                      settings: settings,
                                      isHighlighted: isHighlighted,
                                      gurmukhiColor: verseColors[index],
                                    );
                                  },
                                  childCount: verses.length,
                                ),
                              ),
                            ),
                          // Extra space at bottom for floating buttons
                          if (isSukhmaniSahib)
                            const SliverToBoxAdapter(child: SizedBox(height: 100)),
                        ],
                      ),
                    ),
                    if (isSukhmaniSahib)
                      Positioned(
                        bottom: 20,
                        left: 20,
                        right: 20,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (_currentSectionIndex > 0)
                              FloatingActionButton.small(
                                heroTag: 'prev_btn',
                                onPressed: () => _onAshtapadiChanged(_currentSectionIndex - 1),
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                                child: const Icon(Icons.arrow_back_ios_new),
                              )
                            else
                              const SizedBox.shrink(),
                            AnimatedOpacity(
                              opacity: _isBottomNavVisible ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 300),
                              child: IgnorePointer(
                                ignoring: !_isBottomNavVisible,
                                child: TextButton(
                                  onPressed: _showAshtapadiJumpDialog,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).colorScheme.secondaryContainer,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: Theme.of(context).colorScheme.secondary),
                                    ),
                                    child: Text(
                                      'Ashtapadi ${_currentSectionIndex + 1} / ${_sections.isNotEmpty ? _sections.length : 24}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: Theme.of(context).colorScheme.onSecondaryContainer,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (_currentSectionIndex < _sections.length - 1)
                              FloatingActionButton.small(
                                heroTag: 'next_btn',
                                onPressed: () => _onAshtapadiChanged(_currentSectionIndex + 1),
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                                child: const Icon(Icons.arrow_forward_ios),
                              )
                            else
                              const SizedBox.shrink(),
                          ],
                        ),
                      ),
                  ],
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

  void _showAshtapadiJumpDialog() {
    final totalAshtapadis = _sections.isNotEmpty ? _sections.length : 24;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Go to Ashtapadi'),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(context).size.height * 0.6,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: totalAshtapadis,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final isSelected = index == _currentSectionIndex;
              final sectionVerses = index < _sections.length ? _sections[index] : <BaniVerse>[];
              
              String firstTukk = '';
              if (sectionVerses.isNotEmpty) {
                bool afterAshtapadiHeader = false;
                for (final bv in sectionVerses) {
                  final text = bv.verse.gurmukhi.trim();
                  if (text.contains('ਅਸਟਪਦੀ') || text.contains('ਅਸ਼ਟਪਦੀ')) {
                    afterAshtapadiHeader = true;
                    continue;
                  }
                  if (afterAshtapadiHeader && text.length > 5 && !text.contains('ਸਲੋਕੁ')) {
                    firstTukk = text;
                    break;
                  }
                }
                // Fallback if no Ashtapadi header was found in this section
                if (firstTukk.isEmpty) {
                  for (final bv in sectionVerses) {
                    final text = bv.verse.gurmukhi.trim();
                    if (!text.contains('ਸਲੋਕੁ ॥') && !text.contains('ਅਸਟਪਦੀ ॥') && !text.contains('ਅਸ਼ਟਪਦੀ ॥') && text.length > 5) {
                      firstTukk = text;
                      break;
                    }
                  }
                }
                if (firstTukk.isEmpty) {
                  firstTukk = sectionVerses.first.verse.gurmukhi;
                }
              }

              return ListTile(
                selected: isSelected,
                selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                leading: CircleAvatar(
                  backgroundColor: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.primaryContainer,
                  radius: 18,
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? Theme.of(context).colorScheme.onPrimary : Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                title: Text(
                  'Ashtapadi ${index + 1}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Theme.of(context).colorScheme.onSecondaryContainer : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                subtitle: firstTukk.isNotEmpty
                    ? Text(
                        firstTukk,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark ? Colors.grey.shade300 : Colors.grey.shade800,
                        ),
                      )
                    : null,
                onTap: () {
                  Navigator.pop(context);
                  _onAshtapadiChanged(index);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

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
