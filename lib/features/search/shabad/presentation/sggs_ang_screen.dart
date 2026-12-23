import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/providers/bani_providers.dart';
import '../../domain/providers/shabad_providers.dart';
import '../../../settings/domain/models/display_settings.dart';
import '../../../settings/presentation/display_settings_notifier.dart';
import '../../shared/presentation/widgets/gurbani_verse_view.dart';
import '../../shared/presentation/widgets/pinch_to_zoom_wrapper.dart';
import '../../shared/presentation/widgets/display_settings_dialog.dart';
import '../../shared/presentation/widgets/share_verses_button.dart';

/// Sri Guru Granth Sahib Ji, one Ang per page: swipe or the arrows for the
/// next / previous Ang, tap "Ang X / 1430" to go to any Ang. The Ang shown is
/// remembered ([sggsLastAngProvider]) so the Banis tab can continue there.
class SggsAngScreen extends ConsumerStatefulWidget {
  final int initialAng;
  const SggsAngScreen({super.key, required this.initialAng});

  /// The Ang the user typed, or null if it is not a whole number from 1 to 1430.
  static int? parseAng(String text) {
    final ang = int.tryParse(text.trim());
    return ang != null && ang >= 1 && ang <= AppConstants.sggsAngCount ? ang : null;
  }

  @override
  ConsumerState<SggsAngScreen> createState() => _SggsAngScreenState();
}

class _SggsAngScreenState extends ConsumerState<SggsAngScreen> {
  static const _lastAng = AppConstants.sggsAngCount;

  late int _currentAng;
  late final PageController _pages;
  final _captureKey = GlobalKey(); // reading area of the Ang shown, for "Share as image"

  @override
  void initState() {
    super.initState();
    _currentAng = widget.initialAng.clamp(1, _lastAng);
    _pages = PageController(initialPage: _currentAng - 1);
    WakelockPlus.enable();
    // Remember it at once (also when opened from a link or search).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(sggsLastAngProvider.notifier).set(_currentAng);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() => _currentAng = index + 1);
    ref.read(sggsLastAngProvider.notifier).set(_currentAng);
  }

  void _step(int delta) {
    final ang = _currentAng + delta;
    if (ang < 1 || ang > _lastAng) return;
    _pages.animateToPage(ang - 1, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  void _goTo(int ang) {
    if (ang == _currentAng) return;
    _pages.jumpToPage(ang - 1);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(shabadSettingsProvider).value ?? DisplaySettings.defaults();
    final currentVerses = ref.watch(angVersesProvider(_currentAng)).value;

    return Scaffold(
      appBar: AppBar(
        title: Text('Sri Guru Granth Sahib Ji - Ang $_currentAng'),
        actions: [
          if (currentVerses != null && currentVerses.isNotEmpty)
            ShareVersesButton(
              verses: () => currentVerses,
              captureKey: _captureKey,
              what: 'Ang',
              title: 'Ang $_currentAng',
              appBarInCapture: false,
            ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _showSettingsDialog(context, settings),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PinchToZoomWrapper(
              currentSize: settings.fontSizeGurmukhi,
              onSizeChanged: (newSize) => ref.read(shabadSettingsProvider.notifier).updateFontSizeGurmukhi(newSize),
              child: PageView.builder(
                controller: _pages,
                itemCount: _lastAng,
                allowImplicitScrolling: true, // the next Ang is ready before the swipe
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) => _AngPage(
                  ang: index + 1,
                  settings: settings,
                  captureKey: index + 1 == _currentAng ? _captureKey : null,
                ),
              ),
            ),
          ),
          _buildBottomNavigator(),
        ],
      ),
    );
  }

  Widget _buildBottomNavigator() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2226) : Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(isDark ? 50 : 20), blurRadius: 4, offset: const Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Previous Ang',
              icon: const Icon(Icons.arrow_back_ios),
              onPressed: _currentAng > 1 ? () => _step(-1) : null,
              color: cs.primary,
            ),
            TextButton(
              onPressed: _showJumpToAngDialog,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Ang $_currentAng / $_lastAng',
                  style: TextStyle(fontWeight: appWeight(FontWeight.bold), fontSize: 16, color: cs.onSecondaryContainer),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Next Ang',
              icon: const Icon(Icons.arrow_forward_ios),
              onPressed: _currentAng < _lastAng ? () => _step(1) : null,
              color: cs.primary,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showJumpToAngDialog() async {
    final ang = await showDialog<int>(context: context, builder: (_) => const GoToAngDialog());
    if (ang != null && mounted) _goTo(ang);
  }

  void _showSettingsDialog(BuildContext context, DisplaySettings settings) {
    showDialog(
      context: context,
      builder: (context) => DisplaySettingsDialog(initialSettings: settings),
    );
  }
}

/// One Ang (its own scroll position).
class _AngPage extends ConsumerWidget {
  const _AngPage({required this.ang, required this.settings, this.captureKey});

  final int ang;
  final DisplaySettings settings;
  final GlobalKey? captureKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(angVersesProvider(ang)).when(
          data: (verses) {
            if (verses.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('This Ang could not be loaded. Please check the internet connection or the offline databases.',
                      textAlign: TextAlign.center),
                ),
              );
            }
            return RepaintBoundary(
              key: captureKey,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 16),
                itemCount: verses.length,
                itemBuilder: (context, index) => GurbaniVerseView(verse: verses[index], settings: settings),
              ),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => Center(child: Text('Error: $err')),
        );
  }
}

/// "Go to Ang": numbers only, says so when the Ang is not 1-1430.
/// Pops with the Ang, or null when cancelled.
class GoToAngDialog extends StatefulWidget {
  const GoToAngDialog({super.key});

  @override
  State<GoToAngDialog> createState() => _GoToAngDialogState();
}

class _GoToAngDialogState extends State<GoToAngDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final ang = SggsAngScreen.parseAng(_controller.text);
    if (ang == null) {
      setState(() => _error = 'Ang 1 to ${AppConstants.sggsAngCount}, please');
      return;
    }
    Navigator.pop(context, ang);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Go to Ang'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
        autofocus: true,
        textInputAction: TextInputAction.go,
        onSubmitted: (_) => _submit(),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        decoration: InputDecoration(
          hintText: 'Ang (1-${AppConstants.sggsAngCount})',
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(onPressed: _submit, child: const Text('Go')),
      ],
    );
  }
}
