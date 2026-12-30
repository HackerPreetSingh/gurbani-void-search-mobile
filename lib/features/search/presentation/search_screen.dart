import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/core_providers.dart';
import '../../foundation/presentation/foundation_page.dart';
import '../domain/models/gurbani_search_result.dart';
import '../domain/providers/shabad_providers.dart';
import 'search_view_model.dart';
import 'providers/keyboard_providers.dart';
import 'providers/voice_model_download_provider.dart';
import 'providers/voice_search_provider.dart';
import 'widgets/custom_keyboard.dart';
import 'widgets/voice_search_button.dart';
import '../../prakaran/presentation/prakaran_list_screen.dart';

import '../../settings/presentation/display_settings_notifier.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final query = _searchController.text;
      if (ref.read(searchQueryProvider) != query) {
        // Syncing controller changes to provider (when typing with system keyboard)
        ref.read(searchQueryProvider.notifier).setQuery(query);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// One-time offline voice model download, started from the mic message.
  /// Progress is shown in About; the result is reported here.
  Future<void> _downloadVoiceModel() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Downloading offline voice (264 MB)… You can keep using the app. Progress is in About → Settings.'),
      ),
    );
    final ok = await ref.read(voiceModelDownloadProvider.notifier).download();
    if (!mounted) return;
    final note = ref.read(voiceModelDownloadProvider).message;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(ok ? 'Offline voice is ready. Tap the mic to search without internet.' : note ?? 'Download failed.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final dbStatus = ref.watch(databaseStatusProvider);
    final searchState = ref.watch(searchViewModelProvider);

    String appBarTitle = 'Gurbani Sagar';
    final searchData = searchState.value;
    if (searchData != null &&
        searchData.results.isNotEmpty &&
        searchData.source != null) {
      appBarTitle += ' (${searchData.source})';
    }

    // Sync external query changes back to controller (when using custom keyboard)
    ref.listen<String>(searchQueryProvider, (previous, next) {
      if (_searchController.text != next) {
        _searchController.text = next;
        _searchController.selection = TextSelection.fromPosition(
          TextPosition(offset: next.length),
        );
      }
      ref.read(searchViewModelProvider.notifier).onQueryChanged(next);
    });

    // Surface voice search hints/errors (permission, missing language pack, no match).
    ref.listen<VoiceSearchState>(voiceSearchProvider, (previous, next) {
      final message = next.message;
      if (message != null && message != previous?.message) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              duration: Duration(seconds: next.offerVoiceModelDownload ? 8 : 4),
              action: next.offerVoiceModelDownload
                  ? SnackBarAction(
                      label: 'Download',
                      onPressed: _downloadVoiceModel,
                    )
                  : null,
            ),
          );
      }
    });

    // The keyboard may only use the height left after the app bar and the search
    // bar row (88), measured exactly, so it never overflows (e.g. phone landscape).
    return LayoutBuilder(
      builder: (context, constraints) {
        final keyboardMaxHeight =
            constraints.maxHeight -
            (kToolbarHeight + MediaQuery.paddingOf(context).top) -
            _searchRowHeight;
        return Scaffold(
          appBar: AppBar(
            title: Text(appBarTitle),
            leading: IconButton(
              icon: const Icon(Icons.folder_special_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const PrakaranListScreen(),
                ),
              ),
              tooltip: 'My Prakarans',
            ),
            actions: [
              _buildSourceMenu(context),
              Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.keyboard_outlined),
                  onPressed: () => Scaffold.of(context).openEndDrawer(),
                  tooltip: 'Keyboard Settings',
                ),
              ),
            ],
          ),
          endDrawer: _buildKeyboardDrawer(),
          body: dbStatus.when(
            data: (status) {
              if (!status.isAvailable) {
                return const FoundationPage();
              }
              return _buildSearchContent(context, ref);
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, st) => Center(child: Text('Error: $err')),
          ),
          bottomNavigationBar: dbStatus.when(
            data: (status) => status.isAvailable
                ? CustomKeyboard(maxHeight: keyboardMaxHeight)
                : null,
            loading: () => null,
            error: (err, stack) => null,
          ),
        );
      },
    );
  }

  /// Sources that can be searched on their own (ids in the database).
  static const _sources = {
    'G': 'Sri Guru Granth Sahib Ji',
    'D': 'Dasam Bani',
    'B': 'Bhai Gurdas Ji Vaaran',
    'S': 'Bhai Gurdas Singh Ji Vaaran',
    'N': 'Bhai Nand Lal Ji',
    'A': 'Amrit Keertan',
  };

  /// Source dropdown: All (default) or one source. Highlighted when filtering.
  Widget _buildSourceMenu(BuildContext context) {
    final selected = ref.watch(searchSourceProvider);
    final cs = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      tooltip: 'Search in: ${_sources[selected] ?? 'All sources'}',
      icon: Icon(
        selected == null ? Icons.filter_list : Icons.filter_alt,
        color: selected == null ? null : cs.secondary,
      ),
      onSelected: (id) {
        ref.read(searchSourceProvider.notifier).set(id.isEmpty ? null : id);
        ref.read(searchViewModelProvider.notifier).refresh();
      },
      itemBuilder: (context) => [
        for (final e in {'': 'All sources', ..._sources}.entries)
          CheckedPopupMenuItem<String>(
            value: e.key,
            checked: (selected ?? '') == e.key,
            child: Text(e.value),
          ),
      ],
    );
  }

  /// Search bar row: 56 bar + 2 × 16 padding.
  static const double _searchRowHeight = 88;

  Widget _buildKeyboardDrawer() {
    final keyboardType = ref.watch(keyboardTypeProvider);

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Like a DrawerHeader (same look), but it grows with large system text instead of overflowing.
          Container(
            constraints: BoxConstraints(minHeight: MediaQuery.paddingOf(context).top + 161),
            margin: const EdgeInsets.only(bottom: 8),
            padding: EdgeInsets.fromLTRB(16, 16 + MediaQuery.paddingOf(context).top, 16, 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              border: Border(bottom: Divider.createBorderSide(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.keyboard,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  size: 40,
                ),
                const SizedBox(height: 12),
                Text(
                  'Keyboard Settings',
                  // bodyLarge: the text style a DrawerHeader gives its child.
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                    fontSize: 24,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              'Select Language',
              style: TextStyle(fontWeight: appWeight(FontWeight.bold)),
            ),
          ),
          RadioListTile<KeyboardType>(
            title: const Text('Punjabi (Gurmukhi)'),
            value: KeyboardType.punjabi,
            // ignore: deprecated_member_use
            groupValue: keyboardType,
            // ignore: deprecated_member_use
            onChanged: (val) {
              if (val != null) {
                ref.read(keyboardTypeProvider.notifier).setType(val);
                Navigator.pop(context);
              }
            },
          ),
          RadioListTile<KeyboardType>(
            title: const Text('English (Phonetic)'),
            value: KeyboardType.english,
            // ignore: deprecated_member_use
            groupValue: keyboardType,
            // ignore: deprecated_member_use
            onChanged: (val) {
              if (val != null) {
                ref.read(keyboardTypeProvider.notifier).setType(val);
                Navigator.pop(context);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSearchContent(BuildContext context, WidgetRef ref) {
    final searchState = ref.watch(searchViewModelProvider);
    final vm = ref.read(searchViewModelProvider.notifier);
    final isBold = watchAppTextBold(ref);
    // Gurbani lines in the results: Normal / Bold from the Shabad display settings.
    final gurbaniWeight = ref.watch(shabadSettingsProvider).value?.gurbaniWeight ?? FontWeight.w700;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 56,
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Theme.of(context).colorScheme.surfaceContainer
                        : Theme.of(context).colorScheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          keyboardType: TextInputType.none,
                          showCursor: true,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: isBold ? boldWeight : FontWeight.normal,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Search...',
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onTap: () {
                            // System keyboard is permanently blocked by keyboardType: TextInputType.none
                            // Re-show custom keyboard if it was minimized
                            ref
                                .read(customKeyboardVisibleProvider.notifier)
                                .setVisible(true);
                          },
                        ),
                      ),
                      // Hidden while voice search runs: then the ✕ next to
                      // the mic cancels voice search instead.
                      if (_searchController.text.isNotEmpty &&
                          !ref.watch(voiceSearchProvider.select((v) => v.isActive)))
                        IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            ref.read(searchQueryProvider.notifier).setQuery('');
                            // Bring the keyboard back after a voice search hid it.
                            ref
                                .read(customKeyboardVisibleProvider.notifier)
                                .setVisible(true);
                          },
                        ),
                      const VoiceSearchButton(),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () => vm.toggleHistoryMode(),
                icon: Icon(vm.isHistoryMode ? Icons.search : Icons.history),
                tooltip: vm.isHistoryMode ? 'Search' : 'History',
              ),
              if (vm.isHistoryMode)
                IconButton(
                  icon: Icon(
                    Icons.delete_sweep,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  onPressed: () => vm.clearHistory(),
                  tooltip: 'Clear History',
                ),
            ],
          ),
        ),
        const VoiceListeningBanner(),
        Expanded(
          child: searchState.when(
            data: (response) {
              if (response == null) {
                return const Center(
                  child: Text('Type at least 3 characters to search...'),
                );
              }
              if (response.results.isEmpty) {
                return Center(
                  child: Text(
                    vm.isHistoryMode
                        ? 'No history found.'
                        : 'No results found.',
                  ),
                );
              }
              return ListView.separated(
                itemCount: response.results.length,
                separatorBuilder: (context, _) => Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                itemBuilder: (context, index) => _buildResultTile(
                  context,
                  ref,
                  response.results[index],
                  isBold,
                  gurbaniWeight,
                ),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) =>
                Center(child: Text('Search Error: $error')),
          ),
        ),
      ],
    );
  }

  Widget _buildResultTile(
    BuildContext context,
    WidgetRef ref,
    GurbaniSearchResult result,
    bool isBold,
    FontWeight gurbaniWeight,
  ) {
    final subtitleParts = [
      if (result.raagName != null &&
          !result.raagName!.toLowerCase().contains('unknown') &&
          result.raagName!.isNotEmpty)
        result.raagName,
      if (result.writerName != null &&
          !result.writerName!.toLowerCase().contains('unknown') &&
          result.writerName!.isNotEmpty)
        result.writerName,
      '${result.sourceName} • Ang ${result.ang ?? "-"}',
    ];

    return ListTile(
      onTap: () async {
        if (result.shabadId != null) {
          // Saving to history runs in the background: opening the Shabad
          // doesn't wait for it.
          ref.read(searchViewModelProvider.notifier).addToHistory(result).ignore();
          await ref.read(shabadDetailsProvider(result.shabadId!).future);

          if (context.mounted) {
            context.push(
              '/shabad/${result.shabadId}?verseId=${result.stableId}',
            );
          }
        }
      },
      title: Text(
        result.gurmukhi,
        style: TextStyle(
          fontSize: 22,
          fontWeight: gurbaniWeight,
        ),
      ),
      subtitle: Text(
        subtitleParts.join(' • '),
        style: TextStyle(
          fontSize: 15,
          fontWeight: isBold ? boldWeight : FontWeight.w500,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
