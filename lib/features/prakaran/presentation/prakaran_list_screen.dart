import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/prakaran_repository.dart';
import 'widgets/prakaran_folder_tile.dart';
import 'widgets/prakaran_loading.dart';

/// Two tabs: Collections (predefined folders) and the user's own folders.
/// Both are editable; folders can hold folders and Shabads.
class PrakaranListScreen extends ConsumerWidget {
  const PrakaranListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Prakarans'),
          bottom: const TabBar(tabs: [Tab(text: 'Collections'), Tab(text: 'My Prakarans')]),
        ),
        body: const TabBarView(
          children: [
            _RootFolders(predefined: true, emptyText: 'No collections.'),
            _RootFolders(
              predefined: false,
              emptyText: 'No Prakarans created yet.\nTap + or add a Shabad to a new Prakaran to get started.',
            ),
          ],
        ),
        // Creates the folder on the tab that is open.
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton(
            tooltip: 'New Prakaran',
            onPressed: () => createFolder(context, ref, occasion: DefaultTabController.of(context).index == 0),
            child: const Icon(Icons.create_new_folder_outlined),
          ),
        ),
      ),
    );
  }
}

class _RootFolders extends ConsumerWidget {
  final bool predefined;
  final String emptyText;
  const _RootFolders({required this.predefined, required this.emptyText});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(rootPrakaransProvider(predefined)).when(
          data: (folders) => folders.isEmpty
              ? Center(child: Text(emptyText, textAlign: TextAlign.center))
              // Long-press and drag to reorder.
              : ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.only(bottom: 88), // room for the + button
                  itemCount: folders.length,
                  itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
                    key: ValueKey(folders[i].id),
                    index: i,
                    child: PrakaranFolderTile(folder: folders[i]),
                  ),
                  onReorderItem: (from, to) async {
                    final ids = folders.map((f) => f.id).toList();
                    ids.insert(to, ids.removeAt(from));
                    await ref.read(prakaranRepositoryProvider).saveOrder(ids);
                    refreshPrakarans(ref);
                  },
                ),
          loading: () => const PrakaranLoading(),
          error: (e, _) => Center(child: Text('Error: $e')),
        );
  }
}
