import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../domain/models/gurbani_search_result.dart';
import '../../domain/providers/shabad_providers.dart';
import '../../../settings/domain/models/display_settings.dart';
import '../../../settings/presentation/display_settings_notifier.dart';
import '../../shared/presentation/widgets/gurbani_header.dart';
import '../../shared/presentation/widgets/gurbani_verse_view.dart';
import '../../shared/presentation/widgets/pinch_to_zoom_wrapper.dart';
import '../../shared/presentation/widgets/share_verses_button.dart';
import '../../../../features/prakaran/presentation/widgets/add_to_prakaran_dialog.dart';
import '../../shared/presentation/widgets/display_settings_dialog.dart';

class ShabadScreen extends ConsumerStatefulWidget {
  final String shabadId;
  final String? highlightVerseId;

  const ShabadScreen({super.key, required this.shabadId, this.highlightVerseId});

  @override
  ConsumerState<ShabadScreen> createState() => _ShabadScreenState();
}

class _ShabadScreenState extends ConsumerState<ShabadScreen> {
  final Map<String, GlobalKey> _verseKeys = {};
  final ScrollController _scrollController = ScrollController();
  final _captureKey = GlobalKey(); // reading area, for "Share as image"
  bool _hasScrolledToHighlight = false;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _scrollToHighlightedVerse(List<GurbaniSearchResult> verses, DisplaySettings settings) async {
    if (!mounted || widget.highlightVerseId == null) return;

    final targetIndex = verses.indexWhere((v) => v.stableId == widget.highlightVerseId);
    if (targetIndex == -1) return;

    // Estimate verse height based on active display settings
    final double estimatedVerseHeight = 70.0 +
        (settings.showPunjabiMeaning ? 50.0 : 0.0) +
        (settings.showEnglishMeaning ? 45.0 : 0.0) +
        (settings.showTransliteration ? 30.0 : 0.0) +
        (settings.showHindi ? 30.0 : 0.0);

    const double headerHeight = 120.0;
    final double targetOffset = headerHeight + (targetIndex * estimatedVerseHeight);

    if (_scrollController.hasClients) {
      final maxExtent = _scrollController.position.maxScrollExtent;
      _scrollController.jumpTo(targetOffset.clamp(0.0, maxExtent));
    }

    // Allow SliverList to mount items around target offset
    await Future.delayed(const Duration(milliseconds: 150));
    if (!mounted) return;

    final key = _verseKeys[widget.highlightVerseId];
    if (key?.currentContext != null) {
      Scrollable.ensureVisible(
        key!.currentContext!,
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeInOutCubic,
        alignment: 0.5,
      );
    } else {
      // Retry refinement jump if initial offset was slightly off
      if (_scrollController.hasClients) {
        final maxExtent = _scrollController.position.maxScrollExtent;
        final refinedOffset = (targetOffset + 200.0).clamp(0.0, maxExtent);
        _scrollController.jumpTo(refinedOffset);
      }
      await Future.delayed(const Duration(milliseconds: 150));
      if (!mounted) return;
      final retryKey = _verseKeys[widget.highlightVerseId];
      if (retryKey?.currentContext != null) {
        Scrollable.ensureVisible(
          retryKey!.currentContext!,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOutCubic,
          alignment: 0.5,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shabadAsync = ref.watch(shabadDetailsProvider(widget.shabadId));
    final navigationAsync = ref.watch(shabadNavigationProvider(widget.shabadId));
    final settingsAsync = ref.watch(shabadSettingsProvider);
    final settings = settingsAsync.value ?? DisplaySettings.defaults();

    return Scaffold(
      body: PinchToZoomWrapper(
        currentSize: settings.fontSizeGurmukhi,
        onSizeChanged: (newSize) => ref.read(shabadSettingsProvider.notifier).updateFontSizeGurmukhi(newSize),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: shabadAsync.when(
            data: (verses) {
              if (verses.isEmpty) {
                return Scaffold(
                  key: const ValueKey('empty'),
                  appBar: AppBar(title: const Text('Shabad View')),
                  body: const Center(child: Text('Shabad not found.')),
                );
              }

              if (widget.highlightVerseId != null && !_hasScrolledToHighlight) {
                _hasScrolledToHighlight = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  Future.delayed(const Duration(milliseconds: 200), () {
                    _scrollToHighlightedVerse(verses, settings);
                  });
                });
              }

              return Stack(
                children: [
                  RepaintBoundary(
                    key: _captureKey,
                    child: CustomScrollView(
                    key: ValueKey('data_${widget.shabadId}'),
                    controller: _scrollController,
                    // ignore: deprecated_member_use
                    cacheExtent: 5000.0, 
                    slivers: [
                      SliverAppBar(
                        title: const Text('Shabad View'),
                        floating: true, 
                        snap: true,
                        pinned: false,
                        actions: [
                          IconButton(
                            icon: const Icon(Icons.create_new_folder_outlined),
                            onPressed: () {
                              String displayTitle = verses.first.gurmukhi;
                              String? targetVerseId = widget.highlightVerseId;
                              
                              if (targetVerseId != null) {
                                try {
                                  final highlightedVerse = verses.firstWhere((v) => v.stableId == targetVerseId);
                                  displayTitle = highlightedVerse.gurmukhi;
                                } catch (_) {}
                              }
                              _showAddToPrakaranDialog(context, displayTitle, targetVerseId);
                            },
                            tooltip: 'Add to Prakaran',
                          ),
                          ShareVersesButton(
                            verses: () => verses,
                            settings: settings,
                            captureKey: _captureKey,
                            title: verses.first.gurmukhi,
                          ),
                          IconButton(
                            icon: const Icon(Icons.settings_outlined),
                            onPressed: () => _showSettingsDialog(context, settings),
                          ),
                        ],
                      ),
                      SliverToBoxAdapter(
                        child: GurbaniHeader(firstVerse: verses.first),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.zero,
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final verse = verses[index];
                              final isHighlighted = widget.highlightVerseId != null && verse.stableId == widget.highlightVerseId;
                              final key = _verseKeys.putIfAbsent(verse.stableId, () => GlobalKey());

                              return GurbaniVerseView(
                                key: key,
                                verse: verse,
                                settings: settings,
                                isHighlighted: isHighlighted,
                              );
                            },
                            childCount: verses.length,
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 100)),
                    ],
                    ),
                  ),
                  navigationAsync.when(
                    data: (nav) => Positioned(
                      bottom: 20,
                      left: 20,
                      right: 20,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (nav.hasPrevious)
                            FloatingActionButton.small(
                              heroTag: 'prev_shabad',
                              onPressed: () => context.pushReplacement('/shabad/${nav.previousId}'),
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              foregroundColor: Theme.of(context).colorScheme.onPrimary,
                              child: const Icon(Icons.arrow_back_ios_new),
                            )
                          else
                            const SizedBox.shrink(),
                          if (nav.hasNext)
                            FloatingActionButton.small(
                              heroTag: 'next_shabad',
                              onPressed: () => context.pushReplacement('/shabad/${nav.nextId}'),
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              foregroundColor: Theme.of(context).colorScheme.onPrimary,
                              child: const Icon(Icons.arrow_forward_ios),
                            ),
                        ],
                      ),
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (e, _) => const SizedBox.shrink(),
                  ),
                ],
              );
            },
            loading: () => const Center(
              key: ValueKey('loading'),
              child: Hero(
                tag: 'shabad_loader',
                child: CircularProgressIndicator(),
              ),
            ),
            error: (err, stack) => Center(key: const ValueKey('error'), child: Text('Error: $err')),
          ),
        ),
      ),
    );
  }

  void _showSettingsDialog(BuildContext context, DisplaySettings settings) {
    showDialog(
      context: context,
      builder: (context) => DisplaySettingsDialog(initialSettings: settings),
    );
  }

  void _showAddToPrakaranDialog(BuildContext context, String titleGurmukhi, String? verseId) {
    showDialog(
      context: context,
      builder: (context) => AddToPrakaranDialog(
        shabadId: widget.shabadId,
        verseId: verseId,
        titleGurmukhi: titleGurmukhi,
      ),
    );
  }
}
