import 'dart:math' as math;

import 'package:flutter/gestures.dart' show Drag, PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/reminders/presentation/daily_reminders_notifier.dart' show startQuestionsDone;
import '../../features/settings/data/sources/settings_data_source.dart';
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
        currentPath.startsWith('/about/') ||
        currentPath.contains('/create');

    if (!useNavigationRail) {
      return Scaffold(
        body: SafeArea(top: false, child: child),
        bottomNavigationBar: isDetailView
            ? null
            : _ScrollableBar(
                labels: [for (final d in destinations) d.label],
                selectedIndex: resolvedIndex,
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

/// Bottom bar: icons and labels keep their normal size and every label stays on one line.
/// When the tabs don't all fit (6 tabs on a phone), the bar scrolls sideways instead;
/// the selected tab is scrolled into view. Hidden tabs on a side: a soft fade and an
/// arrow at that edge (tap = scroll; a finger or mouse drag works too). First start
/// only: the bar slides to the hidden tabs and back once, with a short note.
class _ScrollableBar extends ConsumerStatefulWidget {
  const _ScrollableBar({required this.labels, required this.selectedIndex, required this.child});

  final List<String> labels;
  final int selectedIndex;
  final Widget child;

  @override
  ConsumerState<_ScrollableBar> createState() => _ScrollableBarState();
}

class _ScrollableBarState extends ConsumerState<_ScrollableBar> {
  final _controller = ScrollController();

  /// Width of the fade + arrow at a side with hidden tabs.
  static const _edgeWidth = 36.0;

  /// The slide hint is tried once per app start (and shown once ever, see [_slideHint]).
  static bool _hintTried = false;

  /// Bring the selected tab into view after the next layout (first build, or another tab chosen).
  bool _revealSelected = true;

  /// A drag that started on an edge arrow (it moves the bar like a drag on the tabs).
  Drag? _drag;

  @override
  void initState() {
    super.initState();
    if (!_hintTried) {
      _hintTried = true;
      _slideHint();
    }
  }

  /// First start only: slide the bar to the hidden tabs and back, with a short note.
  Future<void> _slideHint() async {
    final settings = ref.read(settingsDataSourceProvider);
    try {
      if (await settings.getTabHintShown()) return;
    } catch (_) {
      return;
    }
    // After the welcome screen (~4 s) and the first-start questions: the reminders
    // question, Android's notification permission window and the note after it.
    await Future<void>.delayed(const Duration(milliseconds: 5500));
    try {
      await startQuestionsDone.timeout(const Duration(minutes: 2));
    } catch (_) {}
    // Then wait until only the app has been showing for 1.5 s: no dialog of ours and no
    // system window (a permission window makes the app 'inactive').
    var clearTicks = 0;
    while (mounted && clearTicks < 6) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!mounted) return;
      final state = WidgetsBinding.instance.lifecycleState; // null = not reported yet (e.g. web)
      final clear = (state == null || state == AppLifecycleState.resumed) && ModalRoute.isCurrentOf(context) != false;
      clearTicks = clear ? clearTicks + 1 : 0;
    }
    if (!mounted || !_controller.hasClients) return; // all tabs fit: nothing to show (asked again next start)
    final position = _controller.position;
    if (position.maxScrollExtent <= 0) return;
    try {
      await settings.saveTabHintShown();
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Swipe the bar for more tabs'), duration: Duration(seconds: 4)),
    );
    final start = position.pixels;
    final end = start < position.maxScrollExtent / 2 ? position.maxScrollExtent : 0.0;
    const slide = Duration(milliseconds: 900);
    await _controller.animateTo(end, duration: slide, curve: Curves.easeInOut);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    // Not back if the user moved the bar meanwhile.
    if (!mounted || !_controller.hasClients || (_controller.offset - end).abs() > 1) return;
    await _controller.animateTo(start, duration: slide, curve: Curves.easeInOut);
  }

  /// Arrow tapped: scroll about one screen towards that side.
  void _scrollBy(int direction, double viewWidth) {
    if (!_controller.hasClients) return;
    final p = _controller.position;
    final target = (p.pixels + direction * (viewWidth - 2 * _edgeWidth)).clamp(0.0, p.maxScrollExtent);
    _controller.animateTo(target, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  void didUpdateWidget(_ScrollableBar old) {
    super.didUpdateWidget(old);
    if (old.selectedIndex != widget.selectedIndex) _revealSelected = true;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Width each tab needs: its longest label on one line, plus some room on both sides.
  double _tabWidth(BuildContext context) {
    final style =
        NavigationBarTheme.of(context).labelTextStyle?.resolve({WidgetState.selected}) ??
        Theme.of(context).textTheme.labelMedium;
    var widest = 0.0;
    for (final label in widget.labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return math.max(64, widest + 24);
  }

  void _showSelected(double tabWidth, double viewWidth) {
    if (!_controller.hasClients) return;
    final left = widget.selectedIndex * tabWidth, right = left + tabWidth;
    final offset = _controller.offset;
    final target = left < offset ? left : (right > offset + viewWidth ? right - viewWidth : null);
    if (target != null) {
      _controller.animateTo(target, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tabWidth = _tabWidth(context);
        final total = tabWidth * widget.labels.length;
        if (total <= constraints.maxWidth) return widget.child;
        // At a cold start the first frame can have no width yet: wait for the real one.
        if (_revealSelected && constraints.maxWidth > 0) {
          _revealSelected = false;
          WidgetsBinding.instance.addPostFrameCallback((_) => _showSelected(tabWidth, constraints.maxWidth));
        }
        final maxOffset = total - constraints.maxWidth;
        return Stack(
          children: [
            // Also draggable with a mouse (web in a narrow window).
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
              child: SingleChildScrollView(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                child: SizedBox(width: total, child: widget.child),
              ),
            ),
            Positioned(left: 0, top: 0, bottom: 0, child: _edge(-1, maxOffset, constraints.maxWidth)),
            Positioned(right: 0, top: 0, bottom: 0, child: _edge(1, maxOffset, constraints.maxWidth)),
          ],
        );
      },
    );
  }

  /// Fade + arrow at the left (-1) or right (1) edge, shown only while tabs are hidden there.
  Widget _edge(int side, double maxOffset, double viewWidth) {
    final cs = Theme.of(context).colorScheme;
    final bg = NavigationBarTheme.of(context).backgroundColor ?? cs.surfaceContainer;
    final inner = side < 0 ? Alignment.centerRight : Alignment.centerLeft;
    final outer = side < 0 ? Alignment.centerLeft : Alignment.centerRight;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final offset = _controller.hasClients ? _controller.offset : 0.0;
        final hidden = side < 0 ? offset > 1 : offset < maxOffset - 1;
        if (!hidden) return const SizedBox.shrink();
        return Semantics(
          button: true,
          label: side < 0 ? 'Earlier tabs' : 'More tabs',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _scrollBy(side, viewWidth),
            // A swipe that starts on the arrow moves the bar too.
            onHorizontalDragStart: (d) => _drag = _controller.position.drag(d, () => _drag = null),
            onHorizontalDragUpdate: (d) => _drag?.update(d),
            onHorizontalDragEnd: (d) => _drag?.end(d),
            onHorizontalDragCancel: () => _drag?.cancel(),
            child: Container(
              width: _edgeWidth,
              // The arrow sits in the middle of the tabs, above the phone's own navigation area.
              padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: inner,
                  end: outer,
                  colors: [bg.withValues(alpha: 0), bg.withValues(alpha: 0.9), bg],
                  stops: const [0, 0.5, 1],
                ),
              ),
              child: Icon(side < 0 ? Icons.chevron_left : Icons.chevron_right, color: cs.onSurfaceVariant),
            ),
          ),
        );
      },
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
