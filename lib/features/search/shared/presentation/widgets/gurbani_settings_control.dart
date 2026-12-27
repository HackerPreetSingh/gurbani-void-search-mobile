import 'package:flutter/material.dart';

import '../../../../../core/widgets/big_text_layout.dart';
import '../../../../settings/presentation/display_settings_notifier.dart';

class GurbaniSettingsControl extends StatelessWidget {
  final String label;
  final bool isVisible;
  final double size;
  final ValueChanged<bool> onToggle;
  final ValueChanged<double> onSizeChanged;
  final bool isSizeOnly;
  final bool isVisibilityOnly;

  const GurbaniSettingsControl({
    super.key,
    required this.label,
    required this.isVisible,
    required this.size,
    required this.onToggle,
    required this.onSizeChanged,
    this.isSizeOnly = false,
    this.isVisibilityOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      // Large system text: the size buttons and the switch go below the name.
      child: AdaptiveActionRow(
        content: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: appWeight(FontWeight.w500),
            color: textColor,
          ),
        ),
        action: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isVisibilityOnly) ...[
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove, size: 18),
                onPressed: () => onSizeChanged((size - 2).clamp(12, 60)),
              ),
              Text(
                '${size.toInt()}pt',
                style: TextStyle(fontSize: 12, fontWeight: appWeight(FontWeight.bold), color: textColor),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 18),
                onPressed: () => onSizeChanged((size + 2).clamp(12, 60)),
              ),
              const SizedBox(width: 4),
            ],
            if (!isSizeOnly)
              Switch.adaptive(
                value: isVisible,
                onChanged: onToggle,
                activeTrackColor: Theme.of(context).colorScheme.secondary,
              ),
          ],
        ),
      ),
    );
  }
}
