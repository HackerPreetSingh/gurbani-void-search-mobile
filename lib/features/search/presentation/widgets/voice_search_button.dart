import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/voice_search_provider.dart';

/// Mic button embedded in the Shabad search bar. Pulses while listening.
class VoiceSearchButton extends ConsumerStatefulWidget {
  const VoiceSearchButton({super.key});

  @override
  ConsumerState<VoiceSearchButton> createState() => _VoiceSearchButtonState();
}

class _VoiceSearchButtonState extends ConsumerState<VoiceSearchButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.85,
    upperBound: 1.15,
  );

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _syncPulse(bool listening) {
    if (listening && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!listening && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 1.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final voice = ref.watch(voiceSearchProvider);
    final cs = Theme.of(context).colorScheme;
    _syncPulse(voice.isListening);

    final Widget icon = switch (voice.status) {
      VoiceSearchStatus.initializing || VoiceSearchStatus.transcribing => const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      VoiceSearchStatus.listening => ScaleTransition(
          scale: _pulse,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: cs.secondary, shape: BoxShape.circle),
            child: Icon(Icons.mic, color: cs.onSecondary, size: 20),
          ),
        ),
      VoiceSearchStatus.idle => Icon(Icons.mic_none, color: cs.primary),
    };

    final mic = IconButton(
      icon: icon,
      tooltip: voice.isTranscribing
          ? 'Recognising…'
          : voice.isActive
              ? 'Stop listening'
              : 'Voice search',
      onPressed: () => ref.read(voiceSearchProvider.notifier).toggle(),
    );
    if (!voice.isActive) return mic;
    // ✕ while voice search is busy: cancel it right away, at any stage.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Cancel voice search',
          onPressed: () => ref.read(voiceSearchProvider.notifier).cancel(),
        ),
        mic,
      ],
    );
  }
}

/// "Listening..." / "Recognising..." banner shown under the search bar during a
/// voice session.
class VoiceListeningBanner extends ConsumerWidget {
  const VoiceListeningBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.watch(voiceSearchProvider);
    final cs = Theme.of(context).colorScheme;

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      child: !voice.isListening && !voice.isTranscribing
          ? const SizedBox(width: double.infinity)
          : Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  if (voice.isTranscribing)
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: CircularProgressIndicator(strokeWidth: 2, color: cs.onSecondaryContainer),
                      ),
                    )
                  else
                    Icon(Icons.graphic_eq, color: cs.onSecondaryContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      voice.isTranscribing
                          ? 'Recognising… (offline)'
                          : voice.transcript.isEmpty
                              ? 'Listening... Speak a Gurbani Tukk'
                              : voice.transcript,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16, color: cs.onSecondaryContainer),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
