import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/prakaran_repository.dart';
import '../../domain/models/prakaran_models.dart';
import 'prakaran_folder_tile.dart';
import 'prakaran_loading.dart';

/// Folders in tree order with their depth: the user's own first (every level,
/// newest first, as on the My Prakarans tab), then a null entry (the Collections
/// header), then the Collections folders. Those are folded: shown only when
/// [collectionsOpen], and a folder's sub-folders only when its id is in [expanded].
List<(Prakaran, int)?> _treeOrder(List<Prakaran> all, {required bool collectionsOpen, required Set<String> expanded}) {
  final children = <String?, List<Prakaran>>{};
  final ids = all.map((p) => p.id).toSet();
  for (final p in all) {
    // A folder whose parent is missing is shown at the top level.
    children.putIfAbsent(ids.contains(p.parentId) ? p.parentId : null, () => []).add(p);
  }
  final roots = children[null] ?? const <Prakaran>[];
  final out = <(Prakaran, int)?>[];
  void walk(Prakaran p, int depth, {bool folded = false}) {
    out.add((p, depth));
    if (folded && !expanded.contains(p.id)) return;
    for (final c in children[p.id] ?? const <Prakaran>[]) {
      walk(c, depth + 1, folded: folded);
    }
  }

  // Same order as the My Prakarans tab: not-yet-moved (new) ones on top, newest first.
  final own = roots.where((p) => !p.isPredefined).toList()
    ..sort((a, b) {
      final c = (a.sortOrder ?? -1).compareTo(b.sortOrder ?? -1);
      return c != 0 ? c : b.createdAt.compareTo(a.createdAt);
    });
  final collections = roots.where((p) => p.isPredefined);
  for (final r in own) {
    walk(r, 0);
  }
  if (collections.isNotEmpty) out.add(null);
  if (collectionsOpen) {
    for (final r in collections) {
      walk(r, 0, folded: true);
    }
  }
  return out;
}

/// Thin line with a small "Collections" label and a fold arrow, between the user's
/// folders and the predefined ones; tapping it opens/closes the Collections.
class _CollectionsHeader extends StatelessWidget {
  const _CollectionsHeader({required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.outlineVariant;
    final labelColor = theme.colorScheme.outline;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(child: Divider(height: 1, color: color)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('Collections', style: theme.textTheme.labelSmall?.copyWith(color: labelColor)),
            ),
            Icon(open ? Icons.expand_less : Icons.expand_more, size: 18, color: labelColor),
            const SizedBox(width: 4),
            Expanded(child: Divider(height: 1, color: color)),
          ],
        ),
      ),
    );
  }
}

class AddToPrakaranDialog extends ConsumerStatefulWidget {
  final String shabadId;
  final String? verseId;
  final String titleGurmukhi;

  const AddToPrakaranDialog({
    super.key,
    required this.shabadId,
    this.verseId,
    required this.titleGurmukhi,
  });

  @override
  ConsumerState<AddToPrakaranDialog> createState() => _AddToPrakaranDialogState();
}

class _AddToPrakaranDialogState extends ConsumerState<AddToPrakaranDialog> {
  final _newPrakaranController = TextEditingController();
  bool _isCreatingNew = false;
  bool _collectionsOpen = false;
  final _expanded = <String>{};

  @override
  void dispose() {
    _newPrakaranController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prakaransAsync = ref.watch(prakaransProvider);

    return AlertDialog(
      title: const Text('Add to Prakaran'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_isCreatingNew) ...[
              prakaransAsync.when(
                data: (prakarans) {
                  if (prakarans.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text('No Prakarans created yet.'),
                    );
                  }
                  final tree = _treeOrder(prakarans, collectionsOpen: _collectionsOpen, expanded: _expanded);
                  final parents = prakarans.map((p) => p.parentId).toSet();
                  return Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: tree.length,
                      itemBuilder: (context, index) {
                        final entry = tree[index];
                        if (entry == null) {
                          return _CollectionsHeader(
                            open: _collectionsOpen,
                            onTap: () => setState(() => _collectionsOpen = !_collectionsOpen),
                          );
                        }
                        final (prakaran, depth) = entry;
                        final foldable = prakaran.isPredefined && parents.contains(prakaran.id);
                        final open = _expanded.contains(prakaran.id);
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.only(left: 8.0 + depth * 20, right: 8),
                          leading: Icon(prakaran.isPredefined ? Icons.folder_special : Icons.folder, size: 20),
                          title: Text(prakaran.name),
                          trailing: foldable
                              ? IconButton(
                                  icon: Icon(open ? Icons.expand_less : Icons.expand_more),
                                  tooltip: open ? 'Hide folders inside' : 'Show folders inside',
                                  onPressed: () => setState(
                                      () => open ? _expanded.remove(prakaran.id) : _expanded.add(prakaran.id)),
                                )
                              : null,
                          onTap: () => _addToExisting(prakaran.id),
                        );
                      },
                    ),
                  );
                },
                loading: () => const PrakaranLoading(compact: true),
                error: (e, _) => Text('Error: $e'),
              ),
              const Divider(),
              TextButton.icon(
                onPressed: () => setState(() => _isCreatingNew = true),
                icon: const Icon(Icons.add),
                label: const Text('Create New Prakaran'),
              ),
            ] else ...[
              TextField(
                controller: _newPrakaranController,
                decoration: const InputDecoration(
                  labelText: 'Prakaran Name',
                  hintText: 'e.g. Morning Prayers',
                  border: OutlineInputBorder(),
                ),
                autofocus: true,
              ),
              const SizedBox(height: 16),
              // One row; with large system text the buttons go below each other.
              SizedBox(
                width: double.infinity,
                child: OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  overflowAlignment: OverflowBarAlignment.end,
                  overflowSpacing: 4,
                  children: [
                    TextButton(
                      onPressed: () => setState(() => _isCreatingNew = false),
                      child: const Text('Back'),
                    ),
                    ElevatedButton(
                      onPressed: _createAndAdd,
                      child: const Text('Create & Add'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (!_isCreatingNew)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
      ],
    );
  }

  Future<void> _addToExisting(String prakaranId) async {
    await ref.read(prakaranRepositoryProvider).addShabadToPrakaran(
      prakaranId: prakaranId,
      shabadId: widget.shabadId,
      verseId: widget.verseId,
      titleGurmukhi: widget.titleGurmukhi,
    );
    // Force refresh of the items list for this folder
    ref.invalidate(prakaranItemsProvider(prakaranId));
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added to Prakaran')),
      );
      Navigator.pop(context);
    }
  }

  Future<void> _createAndAdd() async {
    final name = _newPrakaranController.text.trim();
    if (name.isEmpty) return;

    final repo = ref.read(prakaranRepositoryProvider);
    final newPrakaran = await repo.createPrakaran(name);

    await repo.addShabadToPrakaran(
      prakaranId: newPrakaran.id,
      shabadId: widget.shabadId,
      verseId: widget.verseId,
      titleGurmukhi: widget.titleGurmukhi,
    );

    refreshPrakarans(ref);
    // Force refresh of the items list for this new folder
    ref.invalidate(prakaranItemsProvider(newPrakaran.id));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Prakaran created and Shabad added')),
      );
      Navigator.pop(context);
    }
  }
}
