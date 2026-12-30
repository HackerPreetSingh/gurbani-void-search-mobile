import 'package:material_ui/material_ui.dart';

import '../../../../settings/presentation/display_settings_notifier.dart';
import '../../domain/bani_outline.dart';

/// "Jump to" list of a Bani: its sections (ਅਸਟਪਦੀ ੧, ਪਉੜੀ ੫, Raag headings…) and their
/// Pauris / stanzas. Returns the verse index to jump to, or null.
///
/// Banis with many sections (Sukhmani, Vaars, Jaap) start with every section folded;
/// tap a section to jump to it, or its arrow to see the stanzas inside.
Future<int?> showBaniJumpSheet(BuildContext context, List<BaniSection> outline, {int? currentSection}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scrollController) =>
          _JumpList(outline: outline, currentSection: currentSection, scrollController: scrollController),
    ),
  );
}

class _JumpList extends StatefulWidget {
  const _JumpList({required this.outline, required this.currentSection, required this.scrollController});

  final List<BaniSection> outline;
  final int? currentSection;
  final ScrollController scrollController;

  @override
  State<_JumpList> createState() => _JumpListState();
}

class _JumpListState extends State<_JumpList> {
  late final bool _folded = widget.outline.where((s) => s.title != null).length > 6;
  late final Set<int> _open = {
    for (var i = 0; i < widget.outline.length; i++)
      if (!_folded || widget.outline[i].title == null) i,
  };
  final _currentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Open at the part being read: jump near it (folded rows are ~72 px), then reveal it.
    final current = widget.currentSection;
    if (!_folded || current == null || current < 3) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = widget.scrollController;
      if (!mounted || !c.hasClients) return;
      c.jumpTo((current * 72.0 - 120).clamp(0, c.position.maxScrollExtent));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _currentKey.currentContext;
        if (mounted && ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.3);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text('Jump to', style: theme.textTheme.titleMedium),
      ),
    ];
    for (var i = 0; i < widget.outline.length; i++) {
      final section = widget.outline[i];
      final open = _open.contains(i);
      final current = i == widget.currentSection;
      if (section.title != null) {
        rows.add(ListTile(
          key: current ? _currentKey : null,
          selected: current,
          selectedTileColor: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
          title: Text(section.title!, style: TextStyle(fontWeight: appWeight(FontWeight.w600))),
          subtitle: !open && section.stanzas.isNotEmpty
              ? Text(section.stanzas.first.firstLine, maxLines: 1, overflow: TextOverflow.ellipsis)
              : null,
          trailing: section.stanzas.length > 1
              ? IconButton(
                  icon: Icon(open ? Icons.expand_less : Icons.expand_more),
                  tooltip: open ? 'Hide Pauris' : 'Show Pauris',
                  onPressed: () => setState(() => open ? _open.remove(i) : _open.add(i)),
                )
              : null,
          onTap: () => Navigator.pop(context, section.index),
        ));
      }
      if (open) {
        for (final stanza in section.stanzas) {
          rows.add(ListTile(
            dense: true,
            contentPadding: EdgeInsets.only(left: section.title == null ? 16 : 32, right: 16),
            leading: SizedBox(
              width: 36,
              child: Text(stanza.number ?? '•',
                  textAlign: TextAlign.end, style: TextStyle(color: theme.colorScheme.primary)),
            ),
            title: Text(stanza.firstLine, maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => Navigator.pop(context, stanza.index),
          ));
        }
      }
    }
    return ListView(controller: widget.scrollController, children: rows);
  }
}
