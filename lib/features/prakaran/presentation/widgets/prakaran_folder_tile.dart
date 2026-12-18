import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../settings/presentation/display_settings_notifier.dart';
import '../../data/prakaran_repository.dart';
import '../../domain/models/prakaran_models.dart';
import '../prakaran_details_screen.dart';

/// Re-reads every folder list (top level, sub-folders, picker).
void refreshPrakarans(WidgetRef ref) {
  ref.invalidate(rootPrakaransProvider);
  ref.invalidate(subFoldersProvider);
  ref.invalidate(prakaransProvider);
}

/// Asks for a folder name; null when cancelled or empty.
Future<String?> askFolderName(BuildContext context, {required String title, String initial = ''}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) {
      void submit() {
        final name = controller.text.trim();
        Navigator.pop(context, name.isEmpty ? null : name);
      }

      return AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Folder name', border: OutlineInputBorder()),
          onSubmitted: (_) => submit(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(onPressed: submit, child: const Text('Save')),
        ],
      );
    },
  );
}

/// Creates a folder (inside [parentId] when given; on the Occasions tab when
/// [occasion]) after asking its name.
Future<void> createFolder(BuildContext context, WidgetRef ref, {String? parentId, bool occasion = false}) async {
  final name = await askFolderName(context, title: parentId == null ? 'New Prakaran' : 'New Folder');
  if (name == null) return;
  await ref.read(prakaranRepositoryProvider).createPrakaran(name, parentId: parentId, occasion: occasion);
  refreshPrakarans(ref);
}

/// Red background shown while a row is swiped left to delete it.
class SwipeDeleteBackground extends StatelessWidget {
  const SwipeDeleteBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.redAccent,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 24),
      child: const Icon(Icons.delete_outline, color: Colors.white),
    );
  }
}

/// A folder row: opens the folder; rename and delete buttons; swipe left to delete.
class PrakaranFolderTile extends ConsumerWidget {
  final Prakaran folder;
  const PrakaranFolderTile({super.key, required this.folder});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBold = ref.watch(boldTextSettingsProvider).value ?? false;
    final colors = Theme.of(context).colorScheme;
    final tile = ListTile(
      leading: Icon(folder.isPredefined ? Icons.folder_special : Icons.folder, color: colors.secondary),
      title: Text(folder.name, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(Icons.edit_outlined, color: colors.primary),
            tooltip: 'Rename',
            onPressed: () => _rename(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            tooltip: 'Delete',
            onPressed: () => _delete(context, ref),
          ),
        ],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PrakaranDetailsScreen(prakaran: folder)),
      ),
    );
    return Dismissible(
      key: ValueKey('folder_${folder.id}'),
      direction: DismissDirection.endToStart,
      background: const SwipeDeleteBackground(),
      confirmDismiss: (_) => _delete(context, ref),
      child: tile,
    );
  }

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final name = await askFolderName(context, title: 'Rename Folder', initial: folder.name);
    if (name == null || name == folder.name) return;
    await ref.read(prakaranRepositoryProvider).renamePrakaran(folder.id, name);
    refreshPrakarans(ref);
  }

  /// Asks, then deletes; true when deleted.
  Future<bool> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${folder.name}"?'),
        content: const Text('This removes the folder, every folder inside it and their Shabad entries.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    await ref.read(prakaranRepositoryProvider).deletePrakaran(folder.id);
    refreshPrakarans(ref);
    ref.invalidate(prakaranItemsProvider);
    return true;
  }
}
