import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../settings/presentation/display_settings_notifier.dart';
import '../../domain/providers/bani_providers.dart';
import '../../shabad/presentation/sggs_ang_screen.dart';

/// Top of the Banis tab: Sri Guru Granth Sahib Ji, continue at the last Ang
/// read or go to any Ang.
class SggsCard extends ConsumerWidget {
  const SggsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastAng = ref.watch(sggsLastAngProvider).value;
    final isBold = ref.watch(boldTextSettingsProvider).value ?? false;
    const white = Colors.white;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Material(
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFFF8F00), Color(0xFFD84315)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: InkWell(
            onTap: () => context.push('/sggs/${lastAng ?? 1}'),
            child: Stack(
              children: [
                Positioned(
                  right: -14,
                  bottom: -18,
                  child: Icon(Icons.menu_book_rounded, size: 110, color: white.withValues(alpha: 0.15)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ਸ੍ਰੀ ਗੁਰੂ ਗ੍ਰੰਥ ਸਾਹਿਬ ਜੀ',
                        style: TextStyle(
                          fontSize: 26,
                          color: white,
                          fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
                          shadows: const [Shadow(color: Colors.black26, blurRadius: 4)],
                        ),
                      ),
                      Text(
                        'Sri Guru Granth Sahib Ji · ${AppConstants.sggsAngCount} Angs',
                        style: TextStyle(fontSize: 13.5, color: white.withValues(alpha: 0.9)),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: white,
                              foregroundColor: const Color(0xFFBF360C),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(lastAng != null ? 'Continue at Ang $lastAng' : 'Start at Ang 1'),
                            onPressed: () => context.push('/sggs/${lastAng ?? 1}'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: white,
                              side: const BorderSide(color: white),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.pin_outlined, size: 18),
                            label: const Text('Go to Ang'),
                            onPressed: () async {
                              final ang = await showDialog<int>(context: context, builder: (_) => const GoToAngDialog());
                              if (ang != null && context.mounted) context.push('/sggs/$ang');
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
