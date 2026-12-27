import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/data/sources/settings_data_source.dart';
import '../router/app_router.dart';

/// The main tabs in their default order (paths).
const defaultTabOrder = [
  AppRoute.search,
  AppRoute.nitnem,
  AppRoute.tracker,
  AppRoute.calendar,
  AppRoute.hukamnama,
  AppRoute.about,
];

/// Version of [defaultTabOrder]. Raise it when the default order changes and everyone
/// should start from the new order once (their own order is replaced one time; after
/// that they can reorder again). 1 = Search, Banis, Tracker, Calendar, Hukamnama, About.
const tabOrderVersion = 1;

/// [stored] cleaned up: unknown paths dropped, each tab once, tabs it doesn't
/// know yet (e.g. a new tab in an update) added at the end.
List<String> resolveTabOrder(List<String>? stored) {
  final order = <String>[];
  for (final p in stored ?? const <String>[]) {
    if (defaultTabOrder.contains(p) && !order.contains(p)) order.add(p);
  }
  for (final p in defaultTabOrder) {
    if (!order.contains(p)) order.add(p);
  }
  return order;
}

/// The order to use for a saved [stored] order made with default-order version
/// [storedVersion]: older than [tabOrderVersion] means it is reset to the default once.
List<String> tabOrderFor(List<String>? stored, int storedVersion) =>
    storedVersion < tabOrderVersion ? defaultTabOrder : resolveTabOrder(stored);

/// [order] with the tab at [from] moved to [to].
List<String> moveTab(List<String> order, int from, int to) {
  if (from == to || from < 0 || to < 0 || from >= order.length || to >= order.length) return order;
  final moved = [...order];
  final tab = moved.removeAt(from);
  moved.insert(to, tab);
  return moved;
}

/// Order of the main tabs: press and hold a tab, then drag it to another place.
/// Saved with the user's settings.
class TabOrderNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    try {
      final settings = ref.watch(settingsDataSourceProvider);
      final version = await settings.getTabOrderVersion();
      final order = tabOrderFor(await settings.getTabOrder(), version);
      if (version < tabOrderVersion) {
        // Everyone starts once from the new default order.
        await settings.saveTabOrder(order);
        await settings.saveTabOrderVersion(tabOrderVersion);
      }
      return order;
    } catch (_) {
      return defaultTabOrder; // e.g. browser storage blocked
    }
  }

  Future<void> move(int from, int to) async {
    final order = moveTab(state.value ?? defaultTabOrder, from, to);
    state = AsyncData(order);
    try {
      await ref.read(settingsDataSourceProvider).saveTabOrder(order);
    } catch (_) {}
  }
}

final tabOrderProvider = AsyncNotifierProvider<TabOrderNotifier, List<String>>(TabOrderNotifier.new);
