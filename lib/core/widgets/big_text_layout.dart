import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

/// Layout helpers for large system text (e.g. font scale 2.0). Text sizes are never
/// changed: when a text would get too narrow next to a button, the button moves below it.
/// At normal text size everything stays exactly as a plain [Row].

/// Width that about [letters] letters of [fontSize] need at the current system text size.
double roomForLetters(BuildContext context, {int letters = 12, double fontSize = 14}) {
  final painter = TextPainter(
    text: TextSpan(
      text: 'abcdefghijklmnopqrstuvwxyz',
      style: DefaultTextStyle.of(context).style.copyWith(fontSize: fontSize),
    ),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width / 26 * letters;
  painter.dispose();
  return width;
}

/// True when [room] holds at least about [letters] letters per line at the current text size.
bool fitsBeside(BuildContext context, double room, {int letters = 12, double fontSize = 14}) =>
    room >= roomForLetters(context, letters: letters, fontSize: fontSize);

/// The parts of an [AdaptiveActionRow].
enum ActionRowSlot { leading, content, action }

/// `[leading] [content (text)] [action (button, switch…)]` in one row, like
/// `Row(children: [leading, SizedBox(width: leadingGap), Expanded(content), SizedBox(width: actionGap), action])`
/// with everything centred vertically. When the text would hold fewer than about 12 letters
/// per line next to the action (measured at the current text size), it stacks instead:
/// [leading] on top, then the text over the full width, then [action] below it.
class AdaptiveActionRow extends SlottedMultiChildRenderObjectWidget<ActionRowSlot, RenderBox> {
  const AdaptiveActionRow({
    super.key,
    this.leading,
    required this.content,
    required this.action,
    this.leadingGap = 16,
    this.actionGap = 0,
    this.stackedGap = 8,
    this.stackedActionAlignment = AlignmentDirectional.centerEnd,
    this.letterFontSize = 14,
  });

  final Widget? leading;
  final Widget content;
  final Widget action;

  /// Space after [leading] (side by side).
  final double leadingGap;

  /// Space between [content] and [action] (side by side).
  final double actionGap;

  /// Space between the parts when stacked.
  final double stackedGap;

  /// Where [action] goes when stacked (start or end of its own line).
  final AlignmentDirectional stackedActionAlignment;

  /// Font size of the text, used to measure "12 letters".
  final double letterFontSize;

  @override
  Iterable<ActionRowSlot> get slots => ActionRowSlot.values;

  @override
  Widget? childForSlot(ActionRowSlot slot) => switch (slot) {
    ActionRowSlot.leading => leading,
    ActionRowSlot.content => content,
    ActionRowSlot.action => action,
  };

  @override
  SlottedContainerRenderObjectMixin<ActionRowSlot, RenderBox> createRenderObject(BuildContext context) =>
      _RenderAdaptiveActionRow(
        roomForLetters(context, fontSize: letterFontSize),
        leadingGap,
        actionGap,
        stackedGap,
        stackedActionAlignment == AlignmentDirectional.centerEnd,
        Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    SlottedContainerRenderObjectMixin<ActionRowSlot, RenderBox> renderObject,
  ) {
    (renderObject as _RenderAdaptiveActionRow)
      ..minRoom = roomForLetters(context, fontSize: letterFontSize)
      ..leadingGap = leadingGap
      ..actionGap = actionGap
      ..stackedGap = stackedGap
      ..actionAtEnd = stackedActionAlignment == AlignmentDirectional.centerEnd
      ..textDirection = Directionality.of(context);
  }
}

class _RenderAdaptiveActionRow extends RenderBox with SlottedContainerRenderObjectMixin<ActionRowSlot, RenderBox> {
  _RenderAdaptiveActionRow(
    this._minRoom,
    this._leadingGap,
    this._actionGap,
    this._stackedGap,
    this._actionAtEnd,
    this._textDirection,
  );

  double _minRoom;
  set minRoom(double v) {
    if (v == _minRoom) return;
    _minRoom = v;
    markNeedsLayout();
  }

  double _leadingGap;
  set leadingGap(double v) {
    if (v == _leadingGap) return;
    _leadingGap = v;
    markNeedsLayout();
  }

  double _actionGap;
  set actionGap(double v) {
    if (v == _actionGap) return;
    _actionGap = v;
    markNeedsLayout();
  }

  double _stackedGap;
  set stackedGap(double v) {
    if (v == _stackedGap) return;
    _stackedGap = v;
    markNeedsLayout();
  }

  bool _actionAtEnd;
  set actionAtEnd(bool v) {
    if (v == _actionAtEnd) return;
    _actionAtEnd = v;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection v) {
    if (v == _textDirection) return;
    _textDirection = v;
    markNeedsLayout();
  }

  RenderBox? get _leading => childForSlot(ActionRowSlot.leading);
  RenderBox? get _content => childForSlot(ActionRowSlot.content);
  RenderBox? get _action => childForSlot(ActionRowSlot.action);

  /// True while the last layout put the action below the text.
  bool get stacked => _stacked;
  bool _stacked = false;

  @override
  Iterable<RenderBox> get children => [_leading, _content, _action].whereType<RenderBox>();

  // --- Intrinsics: side by side at most, stacked at least. ---

  @override
  double computeMinIntrinsicWidth(double height) =>
      [for (final c in children) c.getMinIntrinsicWidth(double.infinity)].fold(0.0, math.max);

  @override
  double computeMaxIntrinsicWidth(double height) {
    final leading = _leading, content = _content, action = _action;
    return (leading == null ? 0 : leading.getMaxIntrinsicWidth(double.infinity) + _leadingGap) +
        (content?.getMaxIntrinsicWidth(double.infinity) ?? 0) +
        (action == null ? 0 : _actionGap + action.getMaxIntrinsicWidth(double.infinity));
  }

  @override
  double computeMinIntrinsicHeight(double width) => _layout(BoxConstraints(maxWidth: width), dry: true).height;

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _layout(constraints, dry: true);

  @override
  void performLayout() {
    size = _layout(constraints, dry: false);
  }

  /// Lays the children out (or only measures them when [dry]) and returns the size.
  Size _layout(BoxConstraints constraints, {required bool dry}) {
    final leading = _leading, content = _content, action = _action;
    final maxWidth = constraints.maxWidth;
    final loose = BoxConstraints(maxWidth: maxWidth);

    Size sizeOf(RenderBox? child, BoxConstraints c) {
      if (child == null) return Size.zero;
      if (dry) {
        // Measured with intrinsic sizes, not the children's dry layout: some widgets (e.g.
        // SegmentedButton) fail in a dry layout, and AlertDialog asks for these sizes.
        final width = c.hasTightWidth
            ? c.maxWidth
            : math.min(child.getMaxIntrinsicWidth(double.infinity), c.maxWidth);
        return Size(width, child.getMaxIntrinsicHeight(width));
      }
      child.layout(c, parentUsesSize: true);
      return child.size;
    }

    void place(RenderBox? child, double x, double y, double width) {
      if (dry || child == null) return;
      final dx = _textDirection == TextDirection.rtl ? maxWidth - x - width : x;
      (child.parentData! as BoxParentData).offset = Offset(dx, y);
    }

    final leadingSize = sizeOf(leading, loose);
    final actionSize = sizeOf(action, loose);
    final leadingWidth = leading == null ? 0.0 : leadingSize.width + _leadingGap;
    final actionWidth = action == null ? 0.0 : actionSize.width + _actionGap;
    final room = maxWidth - leadingWidth - actionWidth;
    final sideBySide = !maxWidth.isFinite || room >= _minRoom;
    if (!dry) _stacked = !sideBySide;

    if (sideBySide) {
      final contentWidth = maxWidth.isFinite ? math.max(0.0, room) : null;
      final contentSize = sizeOf(
        content,
        contentWidth == null ? const BoxConstraints() : BoxConstraints.tightFor(width: contentWidth),
      );
      final height = [leadingSize.height, contentSize.height, actionSize.height].fold(0.0, math.max);
      final width = maxWidth.isFinite ? maxWidth : leadingWidth + contentSize.width + actionWidth;
      place(leading, 0, (height - leadingSize.height) / 2, leadingSize.width);
      place(content, leadingWidth, (height - contentSize.height) / 2, contentSize.width);
      place(action, width - actionSize.width, (height - actionSize.height) / 2, actionSize.width);
      return constraints.constrain(Size(width, height));
    }

    // Stacked: icon on top, the text over the full width, the action on its own line.
    var y = 0.0;
    if (leading != null) {
      place(leading, 0, y, leadingSize.width);
      y += leadingSize.height + _stackedGap;
    }
    final contentSize = sizeOf(content, BoxConstraints.tightFor(width: maxWidth));
    place(content, 0, y, maxWidth);
    y += contentSize.height;
    if (action != null) {
      y += _stackedGap;
      place(action, _actionAtEnd ? maxWidth - actionSize.width : 0, y, actionSize.width);
      y += actionSize.height;
    }
    return constraints.constrain(Size(maxWidth, y));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(child, offset + (child.parentData! as BoxParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, transformed) => child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }
}

/// A [SwitchListTile] with a leading icon. When its text would hold fewer than about [minLetters]
/// letters per line next to the switch (large system text), the icon goes on top, the text uses the
/// full width and the switch moves below it. At normal text size it is the plain [SwitchListTile].
class AdaptiveSwitchListTile extends StatelessWidget {
  const AdaptiveSwitchListTile({
    super.key,
    required this.secondary,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.secondaryWidth = 28,
    this.minLetters = 22,
  });

  final Widget secondary;
  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// Width of [secondary] (an icon), used to work out the room left for the text.
  final double secondaryWidth;

  /// Fewest letters per line the text may get beside the switch. 22, not 12: these rows have long
  /// descriptions, and 12 left only 2-3 words per line at font scale 2.0 (user's wish 2026-12-30).
  final int minLetters;

  /// ListTile room around the text: padding 16 + icon + gap 16, then gap 16 + switch ~52 + padding 24.
  static const _switchAndPadding = 16 + 16 + 16 + 52 + 24;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxWidth - secondaryWidth - _switchAndPadding;
        if (!constraints.hasBoundedWidth || fitsBeside(context, room, letters: minLetters)) {
          return SwitchListTile(
            secondary: secondary,
            title: title,
            subtitle: subtitle,
            value: value,
            onChanged: onChanged,
          );
        }
        final theme = Theme.of(context);
        final toggle = onChanged;
        return MergeSemantics(
          child: InkWell(
            onTap: toggle == null ? null : () => toggle(!value),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 24, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  secondary,
                  const SizedBox(height: 8),
                  DefaultTextStyle.merge(
                    style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onSurface),
                    child: title,
                  ),
                  if (subtitle != null)
                    DefaultTextStyle.merge(
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      child: subtitle!,
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Switch(value: value, onChanged: toggle),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Short texts side by side (like a `Row` with [alignment]) that move to the next line
/// instead of overflowing when they don't fit (large system text). [spacing] = the gap a
/// `SizedBox` between them had (0 for spaceBetween / spaceAround rows), so normal text looks the same.
class WrapRow extends StatelessWidget {
  const WrapRow({super.key, required this.children, this.alignment = WrapAlignment.spaceBetween, this.spacing = 0});

  final List<Widget> children;
  final WrapAlignment alignment;
  final double spacing;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: alignment,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: spacing,
      runSpacing: 4,
      children: children,
    ),
  );
}
