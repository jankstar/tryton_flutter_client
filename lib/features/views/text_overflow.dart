import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/scheduler.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/l10n/locale_provider.dart';
import '../../core/theme/tryton_sizes.dart';
import '../../core/theme/ui_scale.dart';

/// Room kept free right of a multi-line text for its scrollbar.
const double textScrollbarSpace = 18;

/// Room kept free right of the text of a field: the „Enlarge“ button and
/// the scrollbar.
double textFieldEndSpace(BuildContext context) =>
    textScrollbarSpace + TrytonSizes.of(context).tapTarget(_enlargeSize);

/// Size of the „Enlarge“ button.
const double _enlargeSize = 24;

/// In which directions a text goes on.
typedef _Overflow = ({bool up, bool down});

const _Overflow _none = (up: false, down: false);

/// Shows that a multi-line text ([child], scrolled by [controller]) goes
/// on beyond its field (a deliberate extension, the Python client only
/// has the scrollbar): a scrollbar that stays visible – on every platform
/// –, the text fading out at the edge it goes on at, and the button
/// „▾ more“ that scrolls one page down.
class TextOverflowHint extends StatefulWidget {
  final ScrollController controller;

  /// The button „Enlarge“ at the top right (null: none).
  final VoidCallback? onEnlarge;

  /// Desktop: the handle at the bottom right changes the height (null:
  /// back to the normal height, double click).
  final void Function(double? height)? onResize;
  final Widget child;
  const TextOverflowHint(
      {super.key,
      required this.controller,
      this.onEnlarge,
      this.onResize,
      required this.child});

  @override
  State<TextOverflowHint> createState() => _TextOverflowHintState();
}

class _TextOverflowHintState extends State<TextOverflowHint> {
  final _overflow = ValueNotifier<_Overflow>(_none);
  late final _behavior = _FadeScrollBehavior(_overflow);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_update);
  }

  @override
  void didUpdateWidget(TextOverflowHint old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_update);
      widget.controller.addListener(_update);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_update);
    _overflow.dispose();
    super.dispose();
  }

  /// Scrolled, or the size of the text or of the field changed.
  void _update() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _update());
      return;
    }
    if (!mounted || widget.controller.positions.length != 1) return;
    final position = widget.controller.position;
    if (!position.hasContentDimensions || !position.hasPixels) return;
    _overflow.value = (
      up: position.extentBefore > 1,
      down: position.extentAfter > 1,
    );
  }

  bool _onMetrics(ScrollMetricsNotification n) {
    if (n.depth == 0) _update();
    return false;
  }

  /// One page down; a little of the last lines stays visible.
  void _more() {
    if (widget.controller.positions.length != 1) return;
    final position = widget.controller.position;
    final page = position.viewportDimension;
    position.animateTo(
      math.min(position.maxScrollExtent,
          position.pixels + math.max(page - 2 * _fadeHeight, page / 2)),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final onResize =
        isTouchPlatform(Theme.of(context).platform) ? null : widget.onResize;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        ScrollbarTheme(
          data: ScrollbarThemeData(
            // (the thumb ends above the handle)
            mainAxisMargin: onResize == null
                ? null
                : TrytonSizes.of(context).icon(_handleSize),
            thumbColor: WidgetStateProperty.resolveWith((states) =>
                cs.onSurface.withAlpha(
                    states.contains(WidgetState.dragged) ||
                            states.contains(WidgetState.hovered)
                        ? 170
                        : 115)),
          ),
          child: Scrollbar(
            controller: widget.controller,
            thumbVisibility: true,
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: _onMetrics,
              // (the field's own scrollbar is replaced by the fading)
              child: ScrollConfiguration(
                  behavior: _behavior, child: widget.child),
            ),
          ),
        ),
        if (widget.onEnlarge case final onEnlarge?)
          PositionedDirectional(
            end: textScrollbarSpace,
            top: 2,
            child: _EnlargeButton(onPressed: onEnlarge),
          ),
        PositionedDirectional(
          end: textScrollbarSpace,
          bottom: 4,
          child: ValueListenableBuilder(
            valueListenable: _overflow,
            builder: (context, overflow, _) => overflow.down
                ? _MoreButton(onPressed: _more)
                : const SizedBox.shrink(),
          ),
        ),
        if (onResize != null)
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: _ResizeHandle(
              height: () => this.context.size!.height,
              onResize: onResize,
            ),
          ),
      ],
    );
  }
}

/// Height of the faded edge of a text.
const double _fadeHeight = 24;

/// Replaces the scrollbar of the text's own scrollable by the faded
/// edges: so only the text fades, not the border and label of its field.
/// The text becomes transparent – over every background, in every theme.
class _FadeScrollBehavior extends MaterialScrollBehavior {
  final ValueNotifier<_Overflow> overflow;
  const _FadeScrollBehavior(this.overflow);

  @override
  Widget buildScrollbar(
          BuildContext context, Widget child, ScrollableDetails details) =>
      ValueListenableBuilder(
        valueListenable: overflow,
        child: child,
        builder: (context, value, child) => ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) {
            final edge = rect.height <= 0
                ? 0.0
                : math.min(_fadeHeight / rect.height, 0.5);
            const opaque = Color(0xFF000000), clear = Color(0x00000000);
            return LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                value.up ? clear : opaque,
                opaque,
                opaque,
                value.down ? clear : opaque,
              ],
              stops: [0, edge, 1 - edge, 1],
            ).createShader(rect);
          },
          child: child,
        ),
      );

  @override
  bool shouldNotify(_FadeScrollBehavior old) => old.overflow != overflow;
}

/// „▾ more“: neither takes the focus from the text nor counts as a press
/// outside of it (the text stays in edit).
class _MoreButton extends StatelessWidget {
  final VoidCallback onPressed;
  const _MoreButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sizes = TrytonSizes.of(context);
    return TextFieldTapRegion(
      child: Material(
        key: const ValueKey('text-more'),
        color: cs.secondaryContainer,
        elevation: 1,
        borderRadius: BorderRadius.circular(sizes.tapTarget(22) / 2),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          canRequestFocus: false,
          mouseCursor: SystemMouseCursors.click,
          onTap: onPressed,
          child: SizedBox(
            height: sizes.tapTarget(22),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 4, end: 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.arrow_drop_down,
                    size: sizes.icon(18), color: cs.onSecondaryContainer),
                Text(context.l10n.textMore,
                    style: TextStyle(
                        fontSize: 12, color: cs.onSecondaryContainer)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// „Enlarge“: the whole text in a dialog.
class _EnlargeButton extends StatelessWidget {
  final VoidCallback onPressed;
  const _EnlargeButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final sizes = TrytonSizes.of(context);
    final size = sizes.tapTarget(_enlargeSize);
    return Tooltip(
      message: context.l10n.enlarge,
      child: InkWell(
        key: const ValueKey('text-enlarge'),
        // (not a stop of the Tab key between the fields)
        canRequestFocus: false,
        mouseCursor: SystemMouseCursors.click,
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(
          dimension: size,
          child: Icon(Icons.open_in_full,
              size: sizes.icon(14),
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// Size of the handle at the bottom right.
const double _handleSize = 14;

/// Drags the height of a text ([height]: the current one); a double
/// click takes the normal height again. The text keeps the focus.
class _ResizeHandle extends StatefulWidget {
  final double Function() height;
  final void Function(double? height) onResize;
  const _ResizeHandle({required this.height, required this.onResize});

  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<_ResizeHandle> {
  /// Height minus pointer position at the start of the drag.
  double _base = 0;

  @override
  Widget build(BuildContext context) {
    final size = TrytonSizes.of(context).icon(_handleSize);
    return TextFieldTapRegion(
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeUpDown,
        child: GestureDetector(
          key: const ValueKey('text-resize'),
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onDoubleTap: () => widget.onResize(null),
          onVerticalDragStart: (d) =>
              _base = widget.height() - d.globalPosition.dy,
          onVerticalDragUpdate: (d) =>
              widget.onResize(_base + d.globalPosition.dy),
          child: CustomPaint(
            size: Size.square(size),
            painter: _HandlePainter(
                Theme.of(context).colorScheme.onSurfaceVariant,
                Directionality.of(context) == TextDirection.rtl),
          ),
        ),
      ),
    );
  }
}

/// Diagonal lines in the corner.
class _HandlePainter extends CustomPainter {
  final Color color;
  final bool rtl;
  const _HandlePainter(this.color, this.rtl);

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    final right = size.width - 2, bottom = size.height - 4;
    for (final length in [size.width * 0.3, size.width * 0.65]) {
      canvas.drawLine(Offset(right - length, bottom),
          Offset(right, bottom - length), paint);
    }
  }

  @override
  bool shouldRepaint(_HandlePainter old) =>
      old.color != color || old.rtl != rtl;
}
