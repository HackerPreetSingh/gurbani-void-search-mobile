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
      label: 'Tracker',
      location: AppRoute.tracker,
      icon: Icons.track_changes_outlined,
      selectedIcon: Icons.track_changes,
    ),
    _AppDestination(
      label: 'About',
      location: AppRoute.about,
      icon: Icons.info_outline,
      selectedIcon: Icons.info,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(tabOrderProvider).value ?? defaultTabOrder;
    final destinations = [
      for (final path in order) _destinations.firstWhere((d) => d.location == path),
    ];
    final selectedIndex = destinations.indexWhere(
      (_AppDestination destination) => destination.location == currentPath,
    );
    final resolvedIndex = selectedIndex == -1 ? 0 : selectedIndex;
    final useNavigationRail = MediaQuery.sizeOf(context).width >= 840;
    
    // Hide global elements when viewing a Shabad/Bani, tracker details, or in a creation flow
    final isDetailView = currentPath.startsWith('/shabad') || 
                         currentPath.startsWith('/nitnem/') ||
                         currentPath.startsWith('/sggs/') ||
                         currentPath.startsWith('/tracker/') ||
                         currentPath.contains('/create');

    if (!useNavigationRail) {
      return Scaffold(
        body: SafeArea(top: false, child: child),
        bottomNavigationBar: isDetailView 
            ? null 
            : NavigationBar(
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
                leading: const Padding(
                  padding: EdgeInsets.fromLTRB(8, 12, 8, 20),
                  child: _BrandMark(),
                ),
                labelType: isExtended ? null : NavigationRailLabelType.all,
                destinations: destinations
                    .map(
                      (_AppDestination destination) => NavigationRailDestination(
                        icon: Icon(destination.icon),
                        selectedIcon: Icon(destination.selectedIcon),
                        label: Text(destination.label),
                      ),
                    )
                    .toList(growable: false),
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(child: child),
          ],
        ),
      ),
    );
  }

  void _navigate(BuildContext context, _AppDestination destination) {
    if (destination.location != currentPath) {
      context.go(destination.location);
    } else {
      // Same tab: close screens opened on top of it (Prakaran folders etc.).
      shellNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
  }
}

/// A tab of the bottom bar that can be pressed, held and dropped on another tab.
class _DraggableTab extends StatelessWidget {
  const _DraggableTab({
    required this.index,
    required this.destination,
    required this.onMove,
    required this.child,
  });

  final int index;
  final _AppDestination destination;
  final void Function(int from, int to) onMove;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => d.data != index,
      onAcceptWithDetails: (d) => onMove(d.data, index),
      builder: (context, candidates, _) => LongPressDraggable<int>(
        data: index,
        hapticFeedbackOnStart: true,
        // The tab floats just above the finger, so the place it goes to stays visible.
        dragAnchorStrategy: (draggable, context, position) => const Offset(48, 96),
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
            Text(
              'Gurbani Sagar',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ],
      ),
    );
  }
}

class _AppDestination {
  const _AppDestination({
    required this.label,
    required this.location,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final String location;
  final IconData icon;
  final IconData selectedIcon;
}
