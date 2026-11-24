import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../settings/presentation/display_settings_notifier.dart';
import '../providers/keyboard_providers.dart';

class CustomKeyboard extends ConsumerWidget {
  const CustomKeyboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keyboardType = ref.watch(keyboardTypeProvider);
    final isVisible = ref.watch(customKeyboardVisibleProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (!isVisible) return const SizedBox.shrink();

    final isPunjabi = keyboardType == KeyboardType.punjabi;

    return Container(
      color: isDark ? const Color(0xFF182024) : Colors.grey.shade200,
      padding: EdgeInsets.only(
        top: isPunjabi ? 1 : 2,
        bottom: isPunjabi ? 1 : 2,
        left: 2,
        right: 2,
      ),
      child: SafeArea(
        top: false,
        child: isPunjabi
            ? _buildPunjabiLayout(ref)
            : _buildEnglishLayout(ref),
      ),
    );
  }

  Widget _buildPunjabiLayout(WidgetRef ref) {
    final rows = [
      ['ੳ', 'ਅ', 'ੲ', 'ਸ', 'ਹ'],
      ['ਕ', 'ਖ', 'ਗ', 'ਘ', 'ਙ'],
      ['ਚ', 'ਛ', 'ਜ', 'ਝ', 'ਞ'],
      ['ਟ', 'ਠ', 'ਡ', 'ਢ', 'ਣ'],
      ['ਤ', 'ਥ', 'ਦ', 'ਧ', 'ਨ'],
      ['ਪ', 'ਫ', 'ਬ', 'ਭ', 'ਮ'],
      ['ਯ', 'ਰ', 'ਲ', 'ਵ', 'ੜ'],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...rows.map((row) => _buildKeyboardRow(ref, row, isCompact: true)),
        _buildBottomRow(ref, isCompact: true),
      ],
    );
  }

  Widget _buildEnglishLayout(WidgetRef ref) {
    final rows = [
      ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
      ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'],
      ['z', 'x', 'c', 'v', 'b', 'n', 'm'],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...rows.map((row) => _buildKeyboardRow(ref, row, isCompact: false)),
        _buildBottomRow(ref, isCompact: false),
      ],
    );
  }

  Widget _buildKeyboardRow(WidgetRef ref, List<String> keys, {required bool isCompact}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isCompact ? 0.2 : 0.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: keys.map((key) => Expanded(
          child: _KeyboardKey(
            label: key,
            isCompact: isCompact,
            onTap: () => ref.read(searchQueryProvider.notifier).append(key),
          ),
        )).toList(),
      ),
    );
  }

  Widget _buildBottomRow(WidgetRef ref, {required bool isCompact}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isCompact ? 0.2 : 0.5),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: _KeyboardKey(
              icon: Icons.keyboard_hide_outlined,
              isCompact: isCompact,
              onTap: () => ref.read(customKeyboardVisibleProvider.notifier).setVisible(false),
              color: Colors.teal.withAlpha(40),
            ),
          ),
          Expanded(
            flex: 4,
            child: _KeyboardKey(
              icon: Icons.space_bar,
              isCompact: isCompact,
              onTap: () => ref.read(searchQueryProvider.notifier).append(' '),
              color: Colors.white,
            ),
          ),
          Expanded(
            flex: 1,
            child: _KeyboardKey(
              icon: Icons.delete_forever_outlined,
              isCompact: isCompact,
              onTap: () => ref.read(searchQueryProvider.notifier).setQuery(''),
              color: Colors.orangeAccent.withAlpha(40),
            ),
          ),
          Expanded(
            flex: 2,
            child: _KeyboardKey(
              icon: Icons.backspace_outlined,
              isCompact: isCompact,
              onTap: () => ref.read(searchQueryProvider.notifier).delete(),
              color: Colors.redAccent.withAlpha(40),
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyboardKey extends ConsumerWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;
  final Color? color;
  final bool isCompact;

  const _KeyboardKey({
    this.label,
    this.icon,
    required this.onTap,
    this.color,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBold = ref.watch(boldTextSettingsProvider).value ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultKeyColor = isDark ? const Color(0xFF2C3840) : Colors.white;
    final defaultTextColor = isDark ? Colors.white : Colors.black87;

    final double verticalPadding = isCompact ? 1.5 : 8.0;
    final double fontSize = isCompact ? 16.5 : 25.0;
    final double iconSize = isCompact ? 18.0 : 26.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(vertical: verticalPadding),
          decoration: BoxDecoration(
            color: color ?? defaultKeyColor,
            borderRadius: BorderRadius.circular(isCompact ? 3 : 4),
            boxShadow: [
              BoxShadow(color: Colors.black.withAlpha(isDark ? 30 : 10), blurRadius: 1, offset: const Offset(0, 1)),
            ],
          ),
          alignment: Alignment.center,
          child: icon != null 
            ? Icon(icon, size: iconSize, color: defaultTextColor)
            : Text(
                label!,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
                  color: defaultTextColor,
                ),
              ),
        ),
      ),
    );
  }
}
