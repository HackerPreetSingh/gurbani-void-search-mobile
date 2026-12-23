import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../settings/presentation/display_settings_notifier.dart';
import '../providers/keyboard_providers.dart';

/// Key sizes derived from the screen height so the keyboard always fits
/// (portrait and landscape), instead of fixed paddings that overflow.
class _KeyMetrics {
  const _KeyMetrics({required this.keyHeight, required this.fontSize, required this.rowGap});
  final double keyHeight;
  final double fontSize;
  final double rowGap;
  double get iconSize => fontSize;
}

class CustomKeyboard extends ConsumerWidget {
  const CustomKeyboard({super.key, this.maxHeight});

  /// Exact height the keyboard may use (measured by the screen). null = screen-based estimate.
  final double? maxHeight;

  /// The 7 Gurmukhi vargs, 5 akhars each.
  static const _punjabiVargs = [
    ['ੳ', 'ਅ', 'ੲ', 'ਸ', 'ਹ'],
    ['ਕ', 'ਖ', 'ਗ', 'ਘ', 'ਙ'],
    ['ਚ', 'ਛ', 'ਜ', 'ਝ', 'ਞ'],
    ['ਟ', 'ਠ', 'ਡ', 'ਢ', 'ਣ'],
    ['ਤ', 'ਥ', 'ਦ', 'ਧ', 'ਨ'],
    ['ਪ', 'ਫ', 'ਬ', 'ਭ', 'ਮ'],
    ['ਯ', 'ਰ', 'ਲ', 'ਵ', 'ੜ'],
  ];

  static const _englishRows = [
    ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
    ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'],
    ['z', 'x', 'c', 'v', 'b', 'n', 'm'],
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keyboardType = ref.watch(keyboardTypeProvider);
    final isVisible = ref.watch(customKeyboardVisibleProvider);

    if (!isVisible) return const SizedBox.shrink();

    final isPunjabi = keyboardType == KeyboardType.punjabi;
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;

    // Rows of letter groups. Landscape (Punjabi): two vargs side by side -> 4 rows instead of 7.
    final List<List<List<String>>> rows = isPunjabi
        ? (isLandscape
            ? [
                for (var i = 0; i < _punjabiVargs.length; i += 2)
                  [_punjabiVargs[i], if (i + 1 < _punjabiVargs.length) _punjabiVargs[i + 1]],
              ]
            : [for (final varg in _punjabiVargs) [varg]])
        : [for (final row in _englishRows) [row]];

    final metrics = _metricsFor(MediaQuery.of(context), rows.length + 1, isPunjabi, maxHeight);
    final groupsPerRow = rows.map((r) => r.length).reduce((a, b) => a > b ? a : b);

    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      padding: const EdgeInsets.only(top: 3, bottom: 3, left: 2, right: 2),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...rows.map((groups) => _buildKeyboardRow(ref, groups, groupsPerRow, metrics, isPunjabi)),
            _buildBottomRow(ref, metrics, isPunjabi),
          ],
        ),
      ),
    );
  }

  /// Fixed screen parts that must stay visible above/below the keyboard:
  /// app bar (56) + search bar row (88) + bottom tabs (80) + keyboard padding (6).
  static const double _otherChrome = 56 + 88 + 80 + 6;

  /// Keyboard gets at most ~38% of the screen height, and never more than the
  /// space left after the app bar, search bar and tabs (landscape); keys shrink to fit.
  static _KeyMetrics _metricsFor(MediaQueryData mq, int rowCount, bool isPunjabi, double? maxHeight) {
    const rowGap = 3.0;
    final screenHeight = mq.size.height;
    // Space left for the keyboard (exact when the screen measured it), minus the
    // keyboard's own padding (6) and the bottom safe area.
    final leftOver = (maxHeight ?? (screenHeight - mq.padding.top - _otherChrome)) - 6 - mq.padding.bottom;
    final preferred = screenHeight * 0.38;
    final maxKeyboard = (preferred < leftOver ? preferred : leftOver).clamp(0.0, isPunjabi ? 330.0 : 260.0);
    final keyHeight = (maxKeyboard / rowCount - rowGap).clamp(16.0, isPunjabi ? 38.0 : 52.0);
    final fontSize = (keyHeight * 0.55).clamp(12.0, isPunjabi ? 20.0 : 25.0);
    return _KeyMetrics(keyHeight: keyHeight, fontSize: fontSize, rowGap: rowGap);
  }

  Widget _buildKeyboardRow(
    WidgetRef ref,
    List<List<String>> groups,
    int groupsPerRow,
    _KeyMetrics m,
    bool isPunjabi,
  ) {
    final children = <Widget>[];
    for (var g = 0; g < groupsPerRow; g++) {
      if (g > 0) children.add(const SizedBox(width: 12)); // gap between vargs
      if (g < groups.length) {
        children.addAll(groups[g].map((key) => Expanded(
              child: _KeyboardKey(
                label: key,
                metrics: m,
                isPunjabi: isPunjabi,
                onTap: () => ref.read(searchQueryProvider.notifier).append(key),
              ),
            )));
      } else {
        // Keep key widths equal when the last row has a single varg.
        children.add(Spacer(flex: groups.first.length));
      }
    }
    return Padding(
      padding: EdgeInsets.symmetric(vertical: m.rowGap / 2),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: children),
    );
  }

  Widget _buildBottomRow(WidgetRef ref, _KeyMetrics m, bool isPunjabi) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: m.rowGap / 2),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: _KeyboardKey(
              icon: Icons.keyboard_hide_outlined,
              metrics: m,
              isPunjabi: isPunjabi,
              onTap: () => ref.read(customKeyboardVisibleProvider.notifier).setVisible(false),
              role: _KeyRole.primary,
            ),
          ),
          Expanded(
            flex: 4,
            child: _KeyboardKey(
              icon: Icons.space_bar,
              metrics: m,
              isPunjabi: isPunjabi,
              onTap: () => ref.read(searchQueryProvider.notifier).append(' '),
              role: _KeyRole.letter,
            ),
          ),
          Expanded(
            flex: 1,
            child: _KeyboardKey(
              icon: Icons.delete_forever_outlined,
              metrics: m,
              isPunjabi: isPunjabi,
              onTap: () => ref.read(searchQueryProvider.notifier).setQuery(''),
              role: _KeyRole.accent,
            ),
          ),
          Expanded(
            flex: 2,
            child: _KeyboardKey(
              icon: Icons.backspace_outlined,
              metrics: m,
              isPunjabi: isPunjabi,
              onTap: () => ref.read(searchQueryProvider.notifier).delete(),
              role: _KeyRole.danger,
            ),
          ),
        ],
      ),
    );
  }
}

/// Key colour roles, resolved from the app theme (day/night aware).
enum _KeyRole { letter, primary, accent, danger }

class _KeyboardKey extends ConsumerWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;
  final _KeyRole role;
  final _KeyMetrics metrics;
  final bool isPunjabi;

  const _KeyboardKey({
    this.label,
    this.icon,
    required this.onTap,
    required this.metrics,
    required this.isPunjabi,
    this.role = _KeyRole.letter,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBold = ref.watch(boldTextSettingsProvider).value ?? false;
    final cs = Theme.of(context).colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final (Color keyColor, Color textColor) = switch (role) {
      _KeyRole.letter => (isDark ? cs.surfaceContainerHighest : cs.surfaceContainerLowest, cs.onSurface),
      _KeyRole.primary => (cs.primaryContainer, cs.onPrimaryContainer),
      _KeyRole.accent => (cs.secondaryContainer, cs.onSecondaryContainer),
      _KeyRole.danger => (cs.errorContainer, cs.onErrorContainer),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1.5),
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: metrics.keyHeight,
          decoration: BoxDecoration(
            color: keyColor,
            borderRadius: BorderRadius.circular(isPunjabi ? 6 : 4),
            boxShadow: [
              BoxShadow(color: Colors.black.withAlpha(isDark ? 30 : 10), blurRadius: 1, offset: const Offset(0, 1)),
            ],
          ),
          alignment: Alignment.center,
          child: icon != null
              ? Icon(icon, size: metrics.iconSize, color: textColor)
              : Text(
                  label!,
                  style: TextStyle(
                    fontSize: metrics.fontSize,
                    height: 1.1,
                    fontWeight: isBold ? strongBoldWeight : FontWeight.bold,
                    color: textColor,
                  ),
                ),
        ),
      ),
    );
  }
}
