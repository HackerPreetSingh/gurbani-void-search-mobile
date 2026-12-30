import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Loading state for the Prakarans / Collections lists. Usually gone in a moment; when it
/// takes longer (the Collections are being set up on this phone for the first time, or a
/// new version of them arrived) it says so, instead of an endless-looking spinner.
class PrakaranLoading extends StatefulWidget {
  const PrakaranLoading({super.key, this.compact = false});

  /// Small version for dialogs (spinner + one short line).
  final bool compact;

  @override
  State<PrakaranLoading> createState() => _PrakaranLoadingState();
}

class _PrakaranLoadingState extends State<PrakaranLoading> {
  Timer? _timer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            if (_slow) ...[
              SizedBox(height: widget.compact ? 12 : 20),
              Text(
                'Setting up Collections…',
                textAlign: TextAlign.center,
                style: widget.compact ? theme.textTheme.bodyMedium : theme.textTheme.titleMedium,
              ),
              if (!widget.compact) ...[
                const SizedBox(height: 8),
                Text(
                  'This happens only the first time (and after an update of the Collections). '
                  'It takes a few seconds.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
