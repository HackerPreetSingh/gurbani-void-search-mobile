import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../router/app_router.dart';
import 'tab_order.dart';

/// The main tabs. On phones, press and hold a tab and drag it to another
/// place to change the order ([tabOrderProvider]; also used by the side rail).
class AppShell extends ConsumerWidget {
  const AppShell({required this.currentPath, required this.child, super.key});

  final String currentPath;
  final Widget child;

  static const _destinations = <_AppDestination>[
    _AppDestination(
      label: 'Search',
      location: AppRoute.search,
      icon: Icons.manage_search_outlined,
      selectedIcon: Icons.manage_search,
    ),
    _AppDestination(
      label: 'Banis',
      location: AppRoute.nitnem,
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book,
    ),
    _AppDestination(
      label: 'Hukamnama',
      location: AppRoute.hukamnama,
      icon: Icons.wb_sunny_outlined,
      selectedIcon: Icons.wb_sunny,
    ),
    _AppDestination(
      label: 'Calendar',
      location: AppRoute.calendar,
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month,
    ),
    _AppDestination(
      label: 'Tracker',
      location: AppRoute.tracker,
      icon: Icons.track_changes_outlined,
      selectedIcon: Icons.track_changes,
    ),
    _AppDestination(label: 'About', location: AppRoute.about, icon: Icons.info_outline, selectedIcon: Icons.info),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(tabOrderProvider).value ?? defaultTabOrder;
    final destinations = [for (final path in order) _destinations.firstWhere((d) => d.location == path)];
    final selectedIndex = destinations.indexWhere((_AppDestination destination) => destination.location == currentPath);
    final resolvedIndex = selectedIndex == -1 ? 0 : selectedIndex;
    final useNavigationRail = MediaQuery.sizeOf(context).width >= 840;

    // Hide global elements when viewing a Shabad/Bani, tracker details, or in a creation flow
    final isDetailView =
        currentPath.startsWith('/shabad') ||
        currentPath.startsWith('/nitnem/') ||
        currentPath.startsWith('/sggs/') ||
        currentPath.startsWith('/tracker/') ||
        currentPath.contains('/create');

    if (!useNavigationRail) {
      return Scaffold(
        body: SafeArea(top: false, child: child),
        bottomNavigationBar: isDetailView
            ? null
            : _NarrowLabels(
                tabWidth: MediaQuery.sizeOf(context).width / destinations.length,
                child: NavigationBar(
                  selectedIndex: resolvedIndex,
                  onDestinationSelected: (int index) => _navigate(context, destinations[index]),
                  destinations: [
                    for (var i = 0; i < destinations.length; i++)
                      _DraggableTab(
                        index: i,
                        destination: destinations[i],
                        onMove: (from, to) => ref.read(tabOrderProvider.notifier).move(from, to),
                        child: NavigationDestination(
                          icon: Icon(destinations[i].icon),
                          selectedIcon: Icon(destinations[i].selectedIcon),
                          label: destinations[i].label,
                          tooltip: '', // a long press drags the tab instead
                        ),
                      ),
                  ],
                ),
              ),
      );
    }

    final isExtended = MediaQuery.sizeOf(context).width >= 1100;

    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (!isDetailView) ...[
              NavigationRail(
                extended: isExtended,
                selectedIndex: resolvedIndex,
                onDestinationSelected: (int index) => _navigate(context, destinations[index]),
                leading: const Padding(padding: EdgeInsets.fromLTRB(8, 12, 8, 20), child: _BrandMark()),
                labelType: isExtended ? null : NavigationRailLabelType.all,
                // Side rail (wide screens, e.g. the web on a computer): the icon and the
                // label can be pressed, held and dropped on another tab, like the bottom bar.
                destinations: [
                  for (var i = 0; i < destinations.length; i++)
                    NavigationRailDestination(
                      icon: _railTab(ref, destinations, i, Icon(destinations[i].icon)),
                      selectedIcon: _railTab(ref, destinations, i, Icon(destinations[i].selectedIcon)),
                      label: _railTab(ref, destinations, i, Text(destinations[i].label)),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(child: child),
          ],
        ),
      ),
    );
  }

  static Widget _railTab(WidgetRef ref, List<_AppDestination> destinations, int i, Widget child) => _DraggableTab(
    index: i,
    destination: destinations[i],
    onMove: (from, to) => ref.read(tabOrderProvider.notifier).move(from, to),
    anchor: const Offset(-28, 24), // floats to the right of the pointer
    child: child,
  );

  void _navigate(BuildContext context, _AppDestination destination) {
    if (destination.location != currentPath) {
      context.go(destination.location);
    } else {
      // Same tab: close screens opened on top of it (Prakaran folders etc.).
      shellNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
  }
}

/// A tab (bottom bar or side rail) that can be pressed, held and dropped on another tab.
/// Works with a finger and with a mouse (hold the button, then move).
class _DraggableTab extends StatelessWidget {
  const _DraggableTab({
    required this.index,
    required this.destination,
    required this.onMove,
    required this.child,
    this.anchor = const Offset(48, 96),
  });

  final int index;
  final _AppDestination destination;
  final void Function(int from, int to) onMove;
  final Widget child;

  /// Where the floating tab sits relative to the finger / pointer (default: just above it).
  final Offset anchor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => d.data != index,
      onAcceptWithDetails: (d) => onMove(d.data, index),
      builder: (context, candidates, _) => LongPressDraggable<int>(
        data: index,
        hapticFeedbackOnStart: true,
        // The tab floats next to the finger, so the place it goes to stays visible.
        dragAnchorStrategy: (draggable, context, position) => anchor,
        feedback: Material(
          elevation: 6,
          color: cs.secondaryContainer,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(destination.icon, color: cs.onSecondaryContainer),
                const SizedBox(height: 4),
                Text(destination.label, style: TextStyle(fontSize: 12, color: cs.onSecondaryContainer)),
              ],
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: child),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: candidates.isNotEmpty ? Border.all(color: cs.primary, width: 2) : null,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Six tabs on a phone: smaller labels so "Hukamnama" stays on one line.
class _NarrowLabels extends StatelessWidget {
  const _NarrowLabels({required this.tabWidth, required this.child});

  final double tabWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (tabWidth >= 84) return child;
    final theme = NavigationBarTheme.of(context);
    final base = theme.labelTextStyle;
    final size = tabWidth < 70 ? 10.5 : 11.5;
    return NavigationBarTheme(
      data: theme.copyWith(
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => (base?.resolve(states) ?? Theme.of(context).textTheme.labelMedium)?.copyWith(
            fontSize: size,
            letterSpacing: 0,
          ),
        ),
      ),
      child: child,
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: 'Gurbani Sagar',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_stories_outlined),
          if (MediaQuery.sizeOf(context).width >= 1100) ...[
            const SizedBox(width: 10),
            Text('Gurbani Sagar', style: Theme.of(context).textTheme.titleMedium),
          ],
        ],
      ),
    );
  }
}

class _AppDestination {
  const _AppDestination({required this.label, required this.location, required this.icon, required this.selectedIcon});

  final String label;
  final String location;
  final IconData icon;
  final IconData selectedIcon;
}
