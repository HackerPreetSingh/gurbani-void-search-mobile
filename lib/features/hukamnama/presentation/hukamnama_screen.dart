import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../search/domain/models/gurbani_search_result.dart';
import '../../search/domain/providers/shabad_providers.dart';
import '../../search/shared/presentation/widgets/display_settings_dialog.dart';
import '../../search/shared/presentation/widgets/gurbani_header.dart';
import '../../search/shared/presentation/widgets/gurbani_verse_view.dart';
import '../../search/shared/presentation/widgets/pinch_to_zoom_wrapper.dart';
import '../../search/shared/presentation/widgets/share_verses_button.dart';
import '../../settings/domain/models/display_settings.dart';
import '../../settings/presentation/display_settings_notifier.dart';
import '../data/hukamnama_repository.dart';
import '../domain/hukamnama_entry.dart';
import 'hukamnama_providers.dart';

/// Daily Hukamnama of Sri Harmandir Sahib (BaniDB): today's, or any day back
/// to 2002. The Shabads are read from the offline Shabads database (online on
/// the web), shown with the Shabad display settings.
class HukamnamaScreen extends ConsumerStatefulWidget {
  const HukamnamaScreen({super.key});

  @override
  ConsumerState<HukamnamaScreen> createState() => _HukamnamaScreenState();
}

class _HukamnamaScreenState extends ConsumerState<HukamnamaScreen> {
  /// The day shown ('2026-12-20'); null = the newest.
  String? _dayKey;
  final _captureKey = GlobalKey(); // reading area, for "Share as image"

  static final _dateFormat = DateFormat('EEEE, d MMMM yyyy');

  Future<void> _refresh(String dayKey, String latestKey) async {
    ref.invalidate(hukamnamaLatestProvider);
    if (dayKey != latestKey) ref.invalidate(hukamnamaDayProvider(dayKey));
    try {
      await ref.read(hukamnamaDayProvider(dayKey).future);
    } catch (_) {}
  }

  Future<void> _pickDay(DateTime current, DateTime newest) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: HukamnamaRepository.firstDate,
      lastDate: newest,
      helpText: 'Hukamnama of',
    );
    if (picked != null && mounted) setState(() => _dayKey = HukamnamaEntry.dateKey(picked));
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(shabadSettingsProvider).value ?? DisplaySettings.defaults();
    final latestAsync = ref.watch(hukamnamaLatestProvider);
    final latest = latestAsync.value;
    final dayKey = _dayKey ?? latest?.entry.key;
    final dayResult = dayKey == null ? null : ref.watch(hukamnamaDayProvider(dayKey));
    final shown = dayResult?.value;
    final verses = shown == null ? const <GurbaniSearchResult>[] : _loadedVerses(shown.entry);

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hukamnama'),
            Text('Sri Harmandir Sahib, Sri Amritsar', style: TextStyle(fontSize: 13)),
          ],
        ),
        actions: [
          if (verses.isNotEmpty)
            ShareVersesButton(
              verses: () => verses,
              captureKey: _captureKey,
              what: 'Hukamnama',
              title: 'Hukamnama ${_dateFormat.format(shown!.entry.date)}',
              appBarInCapture: false,
            ),
          IconButton(
            tooltip: 'Display settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => DisplaySettingsDialog(initialSettings: settings),
            ),
          ),
        ],
      ),
      body: latestAsync.isLoading && latest == null
          ? const Center(child: CircularProgressIndicator())
          : latest == null || dayKey == null
              ? _Message(
                  text: "Today's Hukamnama could not be loaded. Please check the internet connection.",
                  onRetry: () => ref.invalidate(hukamnamaLatestProvider),
                )
              : Column(
                  children: [
                    _DayBar(
                      label: _dateFormat.format(HukamnamaEntry.parseKey(dayKey)!),
                      isNewest: dayKey == latest.entry.key,
                      onPrevious: dayKey.compareTo(HukamnamaEntry.dateKey(HukamnamaRepository.firstDate)) > 0
                          ? () => setState(() => _dayKey = _shift(dayKey, -1))
                          : null,
                      onNext: dayKey.compareTo(latest.entry.key) < 0
                          ? () => setState(() => _dayKey = _shift(dayKey, 1))
                          : null,
                      onPick: () => _pickDay(HukamnamaEntry.parseKey(dayKey)!, latest.entry.date),
                      onToday: dayKey == latest.entry.key ? null : () => setState(() => _dayKey = null),
                    ),
                    if (dayKey == latest.entry.key && latest.fromSaved)
                      const _Note('No internet: showing the last saved Hukamnama.'),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () => _refresh(dayKey, latest.entry.key),
                        child: switch (dayResult!) {
                          AsyncData(value: final r?) => PinchToZoomWrapper(
                              currentSize: settings.fontSizeGurmukhi,
                              onSizeChanged: (v) => ref.read(shabadSettingsProvider.notifier).updateFontSizeGurmukhi(v),
                              child: RepaintBoundary(
                                key: _captureKey,
                                child: _HukamnamaView(entry: r.entry, settings: settings),
                              ),
                            ),
                          AsyncData() || AsyncError() => _Message(
                              text: 'The Hukamnama of this day could not be loaded. Please check the internet connection.',
                              onRetry: () => _refresh(dayKey, latest.entry.key),
                            ),
                          _ => const Center(child: CircularProgressIndicator()),
                        },
                      ),
                    ),
                  ],
                ),
    );
  }

  /// The Tukks already loaded (for Copy / Share).
  List<GurbaniSearchResult> _loadedVerses(HukamnamaEntry entry) => [
        for (final id in entry.shabadIds) ...?ref.watch(shabadDetailsProvider(id.toString())).value,
      ];

  static String _shift(String key, int days) {
    final d = HukamnamaEntry.parseKey(key)!;
    return HukamnamaEntry.dateKey(DateTime(d.year, d.month, d.day + days));
  }
}

/// The Shabad(s) of one day, one after the other.
class _HukamnamaView extends ConsumerWidget {
  const _HukamnamaView({required this.entry, required this.settings});

  final HukamnamaEntry entry;
  final DisplaySettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = <Widget>[];
    for (final id in entry.shabadIds) {
      final shabad = ref.watch(shabadDetailsProvider(id.toString()));
      if (items.isNotEmpty) items.add(const Divider(height: 32, indent: 24, endIndent: 24));
      items.add(switch (shabad) {
        AsyncData(value: final verses) when verses.isNotEmpty => Column(
            children: [
              GurbaniHeader(firstVerse: verses.first, settings: settings),
              for (final v in verses) GurbaniVerseView(verse: v, settings: settings),
            ],
          ),
        AsyncData() || AsyncError() => const Padding(
            padding: EdgeInsets.all(24),
            child: Text('This Shabad could not be loaded. Please check the internet connection or the offline databases.',
                textAlign: TextAlign.center),
          ),
        _ => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
      });
    }
    return ListView(
      key: ValueKey(entry.key),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: items,
    );
  }
}

/// Previous day · date (tap: choose a day) · next day; "Today" when another day is shown.
class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.label,
    required this.isNewest,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
    required this.onToday,
  });

  final String label;
  final bool isNewest;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onPick;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            IconButton(tooltip: 'Previous day', icon: const Icon(Icons.chevron_left), onPressed: onPrevious),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onPick,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.calendar_month_outlined, size: 18, color: cs.primary),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(label,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontWeight: appWeight(FontWeight.bold), fontSize: 15)),
                          ),
                        ],
                      ),
                      if (onToday != null)
                        GestureDetector(
                          onTap: onToday,
                          child: Text('Back to today', style: TextStyle(fontSize: 12.5, color: cs.primary)),
                        )
                      else if (isNewest)
                        Text("Today's Hukamnama", style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(tooltip: 'Next day', icon: const Icon(Icons.chevron_right), onPressed: onNext),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: cs.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: cs.onSecondaryContainer)),
    );
  }
}

/// A message with "Try again" (scrollable, so pull to refresh works too).
class _Message extends StatelessWidget {
  const _Message({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 48),
        Icon(Icons.cloud_off_outlined, size: 48, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(height: 16),
        Text(text, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Center(child: FilledButton.tonal(onPressed: onRetry, child: const Text('Try again'))),
      ],
    );
  }
}
