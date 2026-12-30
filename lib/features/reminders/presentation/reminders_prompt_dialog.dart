import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/display_settings_notifier.dart';

import '../domain/daily_reminders.dart';

/// First start: asks whether the user wants the Daily Path reminders.
/// Returns true (yes), false (no), or null when it could not be shown.
Future<bool?> showRemindersPromptDialog(BuildContext context) {
  final times = [
    for (final s in DailyReminders.slots)
      '${TimeOfDay(hour: s.hour, minute: s.minute).format(context)}  ${s.baniName}',
  ];
  return showDialog<bool>(
    context: context,
    barrierDismissible: false, // a choice is always made
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return AlertDialog(
        icon: Icon(Icons.notifications_active, color: cs.primary),
        title: const Text('Daily Path Reminders?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('A gentle reminder with a Tukk of Gurbani:'),
              const SizedBox(height: 8),
              for (final t in times) Text('•  $t', style: TextStyle(fontWeight: appWeight(FontWeight.w600))),
              const SizedBox(height: 8),
              const Text('Tap a reminder to open its Bani.'),
              const SizedBox(height: 12),
              Text(
                'You can turn them on or off any time in About → Settings → Daily Path Reminders.',
                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No, thanks')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, remind me')),
        ],
      );
    },
  );
}
