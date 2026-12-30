import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../settings/presentation/display_settings_notifier.dart';
import '../domain/models/prakaran_models.dart';
import '../data/prakaran_repository.dart';
import 'widgets/prakaran_folder_tile.dart';
import 'widgets/prakaran_loading.dart';

/// A folder: its sub-folders first, then its Shabads.
class PrakaranDetailsScreen extends ConsumerWidget {
  final Prakaran prakaran;
  const PrakaranDetailsScreen({super.key, required this.prakaran});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final foldersAsync = ref.watch(subFoldersProvider(prakaran.id));
    final itemsAsync = ref.watch(prakaranItemsProvider(prakaran.id));
    // Saved Tukks are Gurbani: Normal / Bold from the Shabad display settings.
    final gurbaniWeight = ref.watch(shabadSettingsProvider).value?.gurbaniWeight ?? FontWeight.w700;
    // The name may have been changed (renamed from inside a sub-screen).
    final name =
        ref.watch(prakaransProvider).value?.where((p) => p.id == prakaran.id).firstOrNull?.name ?? prakaran.name;

    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [
          IconButton(
            icon: const Icon(Icons.create_new_folder_outlined),
            tooltip: 'New folder inside',
            onPressed: () => createFolder(context, ref, parentId: prakaran.id),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (foldersAsync.hasError || itemsAsync.hasError) {
            return Center(child: Text('Error: ${foldersAsync.error ?? itemsAsync.error}'));
          }
          final folders = foldersAsync.value;
          final items = itemsAsync.value;
          if (folders == null || items == null) {
            return const PrakaranLoading();
          }
          if (folders.isEmpty && items.isEmpty) {
            return const Center(
              child: Text(
                'This folder is empty.\nAdd Shabads from a Shabad screen, or tap the folder icon above.',
                textAlign: TextAlign.center,
              ),
            );
          }
          // Long-press and drag to reorder: folders among folders, Shabads among Shabads.
          return ReorderableListView.builder(
            buildDefaultDragHandles: false,
            itemCount: folders.length + items.length,
            onReorderItem: (from, to) async {
              final repo = ref.read(prakaranRepositoryProvider);
              if (from < folders.length) {
                final ids = folders.map((f) => f.id).toList();
                ids.insert(to.clamp(0, ids.length - 1), ids.removeAt(from));
                await repo.saveOrder(ids);
                refreshPrakarans(ref);
              } else {
                final ids = items.map((i) => i.id!).toList();
                final f = folders.length;
                ids.insert((to - f).clamp(0, ids.length - 1), ids.removeAt(from - f));
                await repo.saveOrder(ids, items: true);
                ref.invalidate(prakaranItemsProvider(prakaran.id));
              }
            },
            itemBuilder: (context, index) {
              if (index < folders.length) {
                return ReorderableDelayedDragStartListener(
                  key: ValueKey(folders[index].id),
                  index: index,
                  child: PrakaranFolderTile(folder: folders[index]),
                );
              }
              final item = items[index - folders.length];
              // Swipe left = the red minus button (no question, like the button).
              return ReorderableDelayedDragStartListener(
                key: ValueKey('drag_${item.id}'),
                index: index,
                child: Dismissible(
                  key: ValueKey('item_${item.id}'),
                  direction: DismissDirection.endToStart,
                  background: const SwipeDeleteBackground(),
                  confirmDismiss: (_) async {
                    await _removeItem(ref, item.id!);
                    return true;
                  },
                  child: ListTile(
                    leading: const Icon(Icons.music_note_outlined),
                    title: Text(
                      item.titleGurmukhi,
                      style: TextStyle(fontSize: 18, fontWeight: gurbaniWeight),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent),
                      tooltip: 'Remove',
                      onPressed: () => _removeItem(ref, item.id!),
                    ),
                    onTap: () {
                      String path = '/shabad/${item.shabadId}';
                      if (item.verseId != null) {
                        path += '?verseId=${item.verseId}';
                      }
                      context.push(path);
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _removeItem(WidgetRef ref, int itemId) async {
    await ref.read(prakaranRepositoryProvider).removeItemFromPrakaran(itemId);
    ref.invalidate(prakaranItemsProvider(prakaran.id));
  }
}
