import 'package:material_ui/material_ui.dart';
import '../../../domain/models/gurbani_search_result.dart';
import '../../../../settings/domain/models/display_settings.dart';

/// Raag, writer, source and Ang above a Shabad. Weight follows the Gurbani
/// Normal / Bold of the reading screen's display settings ([settings]).
class GurbaniHeader extends StatelessWidget {
  final GurbaniSearchResult firstVerse;
  final DisplaySettings settings;

  const GurbaniHeader({super.key, required this.firstVerse, required this.settings});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool hasRaag = firstVerse.raagName != null &&
        firstVerse.raagName!.trim().isNotEmpty &&
        !firstVerse.raagName!.toLowerCase().contains('unknown') &&
        !firstVerse.raagName!.toLowerCase().contains('null');
    final bool hasWriter = firstVerse.writerName != null &&
        firstVerse.writerName!.trim().isNotEmpty &&
        !firstVerse.writerName!.toLowerCase().contains('unknown') &&
        !firstVerse.writerName!.toLowerCase().contains('null');
    final bool hasSource = firstVerse.sourceName.trim().isNotEmpty &&
        !firstVerse.sourceName.toLowerCase().contains('unknown') &&
        !firstVerse.sourceName.toLowerCase().contains('null');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      color: isDark ? Theme.of(context).colorScheme.surfaceContainer : Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.35),
      child: Column(
        children: [
          if (hasRaag)
            Text(
              firstVerse.raagName!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: settings.gurbaniStrongWeight,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
          if (hasWriter)
            Text(
              firstVerse.writerName!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: settings.gurbaniWeight,
                color: isDark ? Colors.blueGrey.shade200 : Colors.blueGrey,
              ),
            ),
          if (hasSource) ...[
            const SizedBox(height: 4),
            Text(
              '${firstVerse.sourceName}${firstVerse.ang != null && firstVerse.ang != 0 ? " • Ang ${firstVerse.ang}" : ""}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: settings.gurbaniWeight,
                color: isDark ? Colors.grey.shade400 : Colors.grey,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
