import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../domain/models/gurbani_search_result.dart';
import '../../../../settings/domain/models/display_settings.dart';
import '../../domain/verse_text.dart';

/// App-bar share button for a Shabad, Bani or Ang:
/// 1. Copy: the Gurmukhi Tukks (no meanings), up to [VerseText.clipboardLimit]; with Gurmukhi
///    off ([settings]) the transliterations that are shown instead.
/// 2. Share as image: exactly what is on screen now (wrap the reading area in a
///    RepaintBoundary with [captureKey]).
class ShareVersesButton extends StatelessWidget {
  const ShareVersesButton({
    super.key,
    required this.verses,
    required this.captureKey,
    this.settings,
    this.what = 'Shabad',
    this.title = 'Gurbani',
    this.appBarInCapture = true,
  });

  /// True when a floating app bar is part of the captured area (it is then
  /// cut off the image); false when the app bar sits outside it.

  /// The Tukks to copy (called when an option is picked).
  final List<GurbaniSearchResult> Function() verses;
  final GlobalKey captureKey;

  /// The screen's display settings: which Gurbani texts are shown (for Copy).
  final DisplaySettings? settings;

  /// 'Shabad', 'Bani' or 'Ang', for the menu text.
  final String what;

  /// Used in the share sheet subject and the image file name.
  final String title;
  final bool appBarInCapture;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.share_outlined),
      tooltip: 'Share',
      onPressed: () => _openSheet(context),
    );
  }

  Future<void> _openSheet(BuildContext context) async {
    // Where the button is: the share sheet points here on iPad / Mac.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy),
              title: Text('Copy $what'),
              subtitle: const Text('All the Gurbani Tukks, without meanings'),
              onTap: () => Navigator.pop(ctx, 'copy'),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Share as image'),
              subtitle: const Text('What is on the screen now'),
              onTap: () => Navigator.pop(ctx, 'image'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    switch (choice) {
      case 'copy':
        final c = VerseText.forClipboard(verses(), settings: settings);
        await Clipboard.setData(ClipboardData(text: c.text));
        messenger.showSnackBar(SnackBar(
          content: Text(c.copied == c.total
              ? '$what copied'
              : 'The $what is too long to copy at once: the first ${c.copied} of ${c.total} Tukks were copied.'),
        ));
      case 'image':
        // Let the bottom sheet close first, so the screen is captured as it is.
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (!context.mounted) return;
        await _shareImage(context, origin, messenger);
    }
  }

  Future<void> _shareImage(BuildContext context, Rect? origin, ScaffoldMessengerState messenger) async {
    try {
      final boundary = captureKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('nothing to capture');
      final theme = Theme.of(context);
      final ratio = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 3.0);
      // The floating app bar is showing (its share button was just tapped):
      // leave it out of the picture.
      final topCut = appBarInCapture ? MediaQuery.paddingOf(context).top + kToolbarHeight : 0.0;
      final shot = await boundary.toImage(pixelRatio: ratio);
      final png = await _compose(shot, (topCut * ratio).round(), ratio, theme);
      shot.dispose();
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: 'gurbani_sagar.png')],
        subject: title,
        sharePositionOrigin: origin,
      ));
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not create the image. Please try again.')));
    }
  }

  /// The captured screen without the app bar, on the page colour (the capture
  /// itself has no background), with a small "Gurbani Sagar" footer.
  static Future<Uint8List> _compose(ui.Image shot, int cutTop, double ratio, ThemeData theme) async {
    final top = cutTop.clamp(0, shot.height - 1);
    final footer = (36 * ratio).round();
    final w = shot.width.toDouble();
    final h = (shot.height - top + footer).toDouble();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = theme.scaffoldBackgroundColor);
    canvas.drawImageRect(
      shot,
      Rect.fromLTWH(0, top.toDouble(), w, (shot.height - top).toDouble()),
      Rect.fromLTWH(0, 0, w, (shot.height - top).toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final label = TextPainter(
      text: TextSpan(
        text: 'Gurbani Sagar',
        style: TextStyle(
          fontSize: 13 * ratio,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset((w - label.width) / 2, h - footer + (footer - label.height) / 2));
    final image = await recorder.endRecording().toImage(w.round(), h.round());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }
}
