import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/di/core_providers.dart';
import '../../foundation/presentation/foundation_page.dart';
import '../../settings/data/sources/settings_data_source.dart';
import '../domain/bani_groups.dart';
import '../domain/bani_names_en.dart';
import '../domain/models/bani.dart';
import '../domain/providers/bani_providers.dart';
import 'widgets/sggs_card.dart';

import '../../settings/presentation/display_settings_notifier.dart';

/// How the Banis tab shows the Banis.
enum BanisView {
  /// Groups (Nitnem, Popular, Dasam Bani…), one row per Bani.
  list,

  /// Groups, as coloured boxes.
  boxes,

  /// One list in the user's own order; drag to reorder (also sets the order
  /// inside the groups and of the Bani next/previous buttons).
  order,
}

class BanisViewNotifier extends AsyncNotifier<BanisView> {
  @override
  Future<BanisView> build() async {
    final stored = await ref.watch(settingsDataSourceProvider).getBanisView();
    return BanisView.values.where((v) => v.name == stored).firstOrNull ?? BanisView.list;
  }

  Future<void> set(BanisView view) async {
    state = AsyncData(view);
    await ref.read(settingsDataSourceProvider).saveBanisView(view.name);
  }
}

final banisViewProvider = AsyncNotifierProvider<BanisViewNotifier, BanisView>(BanisViewNotifier.new);

/// Banis home page only: Bani names in English (true) or Gurmukhi (false).
class BanisNamesEnglishNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    try {
      return await ref.watch(settingsDataSourceProvider).getBanisNamesEnglish();
    } catch (_) {
      return false; // e.g. browser storage blocked
    }
  }

  Future<void> set(bool english) async {
    state = AsyncData(english);
    try {
      await ref.read(settingsDataSourceProvider).saveBanisNamesEnglish(english);
    } catch (_) {}
  }
}

final banisNamesEnglishProvider = AsyncNotifierProvider<BanisNamesEnglishNotifier, bool>(BanisNamesEnglishNotifier.new);

/// The name shown on the Banis home page.
String _baniName(Bani bani, bool english) => english ? BaniNamesEn.of(bani) : bani.namePa;

class NitnemScreen extends ConsumerWidget {
  const NitnemScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dbStatus = ref.watch(databaseStatusProvider);
    final view = ref.watch(banisViewProvider).value ?? BanisView.list;
    final english = ref.watch(banisNamesEnglishProvider).value ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Banis'),
        actions: [
          _NamesLanguageSwitch(
            english: english,
            onChanged: (v) => ref.read(banisNamesEnglishProvider.notifier).set(v),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SegmentedButton<BanisView>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                const ButtonSegment(value: BanisView.list, icon: Icon(Icons.view_list), tooltip: 'Groups: list'),
                const ButtonSegment(value: BanisView.boxes, icon: Icon(Icons.grid_view), tooltip: 'Groups: boxes'),
                const ButtonSegment(value: BanisView.order, icon: Icon(Icons.swap_vert), tooltip: 'My order (drag to reorder)'),
              ],
              selected: {view},
              onSelectionChanged: (s) => ref.read(banisViewProvider.notifier).set(s.first),
            ),
          ),
        ],
      ),
      body: dbStatus.when(
        data: (status) {
          if (!status.isAvailable) {
            return const FoundationPage();
          }
          return _buildNitnemContent(context, ref, view);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
      ),
    );
  }

  Widget _buildNitnemContent(BuildContext context, WidgetRef ref, BanisView view) {
    print('${AppConstants.logTag} [${DateTime.now()}] WIDGET_BUILD: NitnemScreen');
    final banisAsync = ref.watch(banisListProvider);
    final isBold = ref.watch(boldTextSettingsProvider).value ?? false;
    final english = ref.watch(banisNamesEnglishProvider).value ?? false;

    return banisAsync.when(
      data: (banis) {
        if (banis.isEmpty) {
          return const Center(
            child: Text('No Banis found. Please run the sync utility.'),
          );
        }
        if (view == BanisView.order) return _orderList(context, ref, banis, isBold, english);
        return _GroupedBanis(banis: banis, boxes: view == BanisView.boxes, isBold: isBold, english: english);
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(child: Text('Error: $err')),
    );
  }

  /// The user's own order, drag to change it.
  Widget _orderList(BuildContext context, WidgetRef ref, List<Bani> banis, bool isBold, bool english) {
    return ReorderableListView.builder(
      header: const SggsCard(),
      itemCount: banis.length,
      onReorderItem: (oldIndex, newIndex) {
        ref.read(banisListProvider.notifier).reorder(oldIndex, newIndex);
      },
      itemBuilder: (context, index) {
        final bani = banis[index];
        return ListTile(
          key: ValueKey(bani.id),
          leading: CircleAvatar(
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            radius: 24,
            child: Icon(Icons.menu_book, size: 24, color: Theme.of(context).colorScheme.onPrimaryContainer),
          ),
          title: Text(
            _baniName(bani, english),
            style: TextStyle(fontSize: english ? 20 : 26, fontWeight: isBold ? boldWeight : FontWeight.w500),
          ),
          trailing: const Icon(Icons.drag_handle),
          onTap: () => openBani(context, ref, bani),
        );
      },
    );
  }
}

/// Opens [bani] (Sri Guru Granth Sahib Ji opens the Ang reader).
Future<void> openBani(BuildContext context, WidgetRef ref, Bani bani) async {
  if (bani.id == AppConstants.sggsVirtualId) {
    final lastAng = await ref.read(sggsLastAngProvider.future).catchError((_) => null);
    if (context.mounted) context.push('/sggs/${lastAng ?? 1}');
    return;
  }
  // [AI_GUARD:PERMANENT_LOG] Starting pre-load for smooth bani transition
  print('${AppConstants.logTag} [nitnem_screen.dart] UI_ACTION: Pre-loading bani ${bani.id}...');
  // Wait for the data to be in cache
  await ref.read(baniDetailsProvider(bani.id).future);
  if (context.mounted) {
    print('${AppConstants.logTag} [nitnem_screen.dart] UI_ACTION: Pre-load complete. Pushing bani page.');
    context.push('/nitnem/${bani.id}');
  }
}

/// The groups, each with a header that folds it open or closed; the Banis as
/// rows ([boxes] false) or as coloured boxes.
class _GroupedBanis extends ConsumerStatefulWidget {
  const _GroupedBanis({required this.banis, required this.boxes, required this.isBold, required this.english});

  final List<Bani> banis;
  final bool boxes;
  final bool isBold;
  final bool english;

  @override
  ConsumerState<_GroupedBanis> createState() => _GroupedBanisState();
}

class _GroupedBanisState extends ConsumerState<_GroupedBanis> {
  final _open = {for (final g in BaniGroups.all) if (g.startOpen) g.key};

  @override
  Widget build(BuildContext context) {
    final groups = BaniGroups.arrange(widget.banis);
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: SggsCard()),
        for (final (group, banis) in groups) ...[
          SliverToBoxAdapter(child: _header(group, banis.length)),
          if (_open.contains(group.key))
            if (widget.boxes)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 190,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.25,
                  ),
                  itemCount: banis.length,
                  itemBuilder: (context, i) =>
                      _BaniBox(group: group, bani: banis[i], isBold: widget.isBold, english: widget.english),
                ),
              )
            else
              SliverList.builder(
                itemCount: banis.length,
                itemBuilder: (context, i) => _row(group, banis[i]),
              ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _header(BaniGroup group, int count) {
    final cs = Theme.of(context).colorScheme;
    final open = _open.contains(group.key);
    return InkWell(
      onTap: () => setState(() => open ? _open.remove(group.key) : _open.add(group.key)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: group.colors),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(group.icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.titlePa,
                    style: TextStyle(fontSize: 20, fontWeight: widget.isBold ? FontWeight.w900 : FontWeight.bold),
                  ),
                  Text(
                    '${group.titleEn} · $count',
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, fontWeight: widget.isBold ? boldWeight : null),
                  ),
                ],
              ),
            ),
            Icon(open ? Icons.expand_less : Icons.expand_more, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  Widget _row(BaniGroup group, Bani bani) {
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 28, right: 16),
      leading: Container(
        width: 6,
        height: 32,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: group.colors, begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      title: Text(
        _baniName(bani, widget.english),
        style: TextStyle(fontSize: widget.english ? 19 : 24, fontWeight: widget.isBold ? boldWeight : FontWeight.w500),
      ),
      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      onTap: () => openBani(context, ref, bani),
    );
  }
}

/// A Bani as a coloured box: the group's gradient, its icon faint in the
/// corner, the Gurmukhi name. No pictures (nothing to download or license).
class _BaniBox extends ConsumerWidget {
  const _BaniBox({required this.group, required this.bani, required this.isBold, required this.english});

  final BaniGroup group;
  final Bani bani;
  final bool isBold;
  final bool english;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: group.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: InkWell(
          onTap: () => openBani(context, ref, bani),
          child: Stack(
            children: [
              Positioned(
                right: -10,
                bottom: -10,
                child: Icon(group.icon, size: 72, color: Colors.white.withValues(alpha: 0.18)),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Text(
                    _baniName(bani, english),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: english ? 16 : 19,
                      height: 1.3,
                      color: Colors.white,
                      fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
                      shadows: const [Shadow(color: Colors.black26, blurRadius: 4)],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "ਪੰ | EN" in the app bar: Bani names in Gurmukhi or English (this page only).
class _NamesLanguageSwitch extends StatelessWidget {
  const _NamesLanguageSwitch({required this.english, required this.onChanged});

  final bool english;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget part(String label, bool active) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: active ? cs.secondaryContainer : null,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: active ? FontWeight.bold : FontWeight.w500,
              color: active ? cs.onSecondaryContainer : cs.onSurfaceVariant,
            ),
          ),
        );

    return Tooltip(
      message: english ? 'Bani names in Gurmukhi' : 'Bani names in English',
      child: Semantics(
        button: true,
        label: english ? 'Bani names: English. Tap for Gurmukhi' : 'Bani names: Gurmukhi. Tap for English',
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onChanged(!english),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              border: Border.all(color: cs.outline),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [part('ਪੰ', !english), part('EN', english)],
            ),
          ),
        ),
      ),
    );
  }
}
