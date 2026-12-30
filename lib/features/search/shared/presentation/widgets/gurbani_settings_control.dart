import 'package:material_ui/material_ui.dart';

import '../../../../../core/widgets/big_text_layout.dart';
import '../../../../settings/domain/models/display_settings.dart';
import '../../../../settings/presentation/display_settings_notifier.dart';

class GurbaniSettingsControl extends StatelessWidget {
  final String label;
  final bool isVisible;
  final double size;
  final ValueChanged<bool> onToggle;
  final ValueChanged<double> onSizeChanged;
  final bool isSizeOnly;
  final bool isVisibilityOnly;

  /// False: the switch is greyed out and can't be changed (see [note]).
  final bool switchEnabled;

  /// Short grey note under the row (e.g. why the switch is greyed out).
  final String? note;

  /// Size limits of the - / + buttons.
  final double minSize;
  final double maxSize;

  const GurbaniSettingsControl({
    super.key,
    required this.label,
    required this.isVisible,
    required this.size,
    required this.onToggle,
    required this.onSizeChanged,
    this.isSizeOnly = false,
    this.isVisibilityOnly = false,
    this.switchEnabled = true,
    this.note,
    this.minSize = DisplaySettings.minFontSize,
    this.maxSize = DisplaySettings.maxFontSize,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      // Large system text: the size buttons and the switch go below the name.
      child: AdaptiveActionRow(
        content: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: appWeight(FontWeight.w500),
            // An on/off-only row that can't be changed (Larivaar without Gurmukhi) looks greyed out.
            color: isVisibilityOnly && !switchEnabled ? Theme.of(context).disabledColor : textColor,
          ),
        ),
        action: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isVisibilityOnly) ...[
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove, size: 18),
                onPressed: () => onSizeChanged((size - 2).clamp(minSize, maxSize)),
              ),
              Text(
                '${size.toInt()}pt',
                style: TextStyle(fontSize: 12, fontWeight: appWeight(FontWeight.bold), color: textColor),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 18),
                onPressed: () => onSizeChanged((size + 2).clamp(minSize, maxSize)),
              ),
              const SizedBox(width: 4),
            ],
            if (!isSizeOnly)
              // Greyed out (faded): the app's switch theme has no disabled colours.
              Opacity(
                opacity: switchEnabled ? 1 : 0.4,
                child: Switch.adaptive(
                  value: isVisible,
                  onChanged: switchEnabled ? onToggle : null,
                  activeTrackColor: Theme.of(context).colorScheme.secondary,
                ),
              ),
          ],
        ),
      ),
    );
    if (note == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            note!,
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
