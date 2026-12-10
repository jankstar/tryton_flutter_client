import 'dart:math' as math;

import 'package:flutter/rendering.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/tryton_sizes.dart';
import '../../core/xml/view_definition.dart';

// Multi-line text fields (spec 9.2.2/9.2.4, Python `TextBox`: `expand`,
// a scrolled window of at least 100 px).

/// The least height of a multi-line text without `height` in the view
/// (Python `scrolledwindow.set_size_request(100, 100)`) at the normal
/// size of the controls.
const double textAreaMinHeight = 100;

/// The least height of the text field [node]: its `height`, else
/// [textAreaMinHeight] scaled with the size of the controls.
double textAreaHeight(BuildContext context, FieldNode node) {
  final height = node.height;
  return height != null && height > 0
      ? height.toDouble()
      : textAreaMinHeight * TrytonSizes.of(context).factor;
}

/// A text grows with its content up to this many lines …
const int textAreaMaxLines = 20;

/// … or this share of the window's height, whichever is less.
const double textAreaMaxShare = 0.5;

/// The height up to which a text grows with its content (a deliberate
/// extension: the Python client keeps the minimum height and scrolls) –
/// only as far as the form still fits ([FormFit]); the free height of the
/// form (yexpand) and the minimum may be larger.
double textAreaMaxHeight(BuildContext context) {
  final theme = Theme.of(context);
  final painter = TextPainter(
    text: TextSpan(text: ' ', style: theme.textTheme.bodyLarge),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  );
  final line = painter.preferredLineHeight;
  painter.dispose();
  // (the input's padding; the desktop's density makes it smaller)
  final padding = (theme.inputDecorationTheme.contentPadding
              ?.resolve(TextDirection.ltr)
              .vertical ??
          16) +
      theme.visualDensity.baseSizeAdjustment.dy;
  return math.min(textAreaMaxLines * line + padding,
      MediaQuery.sizeOf(context).height * textAreaMaxShare);
}

/// The heights of texts changed with their handle (like SAO's `textarea`),
/// per model and field – only for this session.
class TextAreaHeights extends ChangeNotifier {
  TextAreaHeights._();
  static final instance = TextAreaHeights._();

  static String keyOf(String model, String field) => '$model.$field';

  final _heights = <String, double>{};

  double? operator [](String key) => _heights[key];

  /// Null: the height by the content and the form again.
  void set(String key, double? height) {
    if (_heights[key] == height) return;
    height == null ? _heights.remove(key) : _heights[key] = height;
    notifyListeners();
  }

  void clear() {
    if (_heights.isEmpty) return;
    _heights.clear();
    notifyListeners();
  }
}

/// The height chosen for [key] with the handle, at least [minHeight];
/// null: none.
double? resizedTextHeight(String key, double minHeight) {
  final height = TextAreaHeights.instance[key];
  return height == null ? null : math.max(height, minHeight);
}

/// [node] is a multi-line text: a `text` field with its default widget,
/// or rich text. [type]: the type of its field.
bool isTextArea(FieldNode node, String? type) =>
    node.widget == 'richtext' ||
    type == 'text' && (node.widget == null || node.widget == 'text');

/// Python sets `yexpand` of text widgets by default
/// (`attributes.setdefault('yexpand', True)`).
bool textAreaExpands(FieldNode node, String? type) =>
    isTextArea(node, type) && (node.yexpand ?? true);

/// A text that takes the free height is somewhere in [nodes].
bool hasExpandingText(List<FormNode> nodes, ViewDefinition view) =>
    nodes.any((node) => switch (node) {
          FieldNode() => textAreaExpands(node, view.fields[node.name]?.type),
          GroupNode() => hasExpandingText(node.children, view),
          NotebookNode() => hasExpandingText(node.pages, view),
          PageNode() => hasExpandingText(node.children, view),
          _ => false,
        });

/// How far the texts below a [FormFit] may grow above their minimum
/// height; set by its layout.
class _TextGrowth {
  final Set<_RenderTextAreaBox> boxes = {};
  double limit = double.infinity;
}

class _TextGrowthScope extends InheritedWidget {
  final _TextGrowth growth;
  const _TextGrowthScope({required this.growth, required super.child});

  static _TextGrowth? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_TextGrowthScope>()
      ?.growth;

  @override
  bool updateShouldNotify(_TextGrowthScope old) => old.growth != growth;
}

/// The content of a scrolling form with the visible height [viewport]:
/// its texts grow with their content only as far as the form still fits,
/// growing never makes it scroll. A form that scrolls even with the
/// minimum heights lets each text grow by as much as it overflows (no
/// jump when the window is resized).
class FormFit extends StatefulWidget {
  final double viewport;
  final Widget child;
  const FormFit({super.key, required this.viewport, required this.child});

  @override
  State<FormFit> createState() => _FormFitState();
}

class _FormFitState extends State<FormFit> {
  final _growth = _TextGrowth();

  @override
  Widget build(BuildContext context) => _TextGrowthScope(
        growth: _growth,
        child: _FormFitBox(
            growth: _growth, viewport: widget.viewport, child: widget.child),
      );
}

class _FormFitBox extends SingleChildRenderObjectWidget {
  final _TextGrowth growth;
  final double viewport;
  const _FormFitBox(
      {required this.growth, required this.viewport, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFormFit(growth, viewport);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderFormFit).viewport = viewport;
  }
}

class _RenderFormFit extends RenderProxyBox {
  _RenderFormFit(this._growth, this._viewport);

  final _TextGrowth _growth;

  double _viewport;
  set viewport(double value) {
    if (value == _viewport) return;
    _viewport = value;
    markNeedsLayout();
  }

  void _limit(double value) {
    if (value == _growth.limit) return;
    _growth.limit = value;
    invokeLayoutCallback<BoxConstraints>((_) {
      for (final box in _growth.boxes) {
        box.markNeedsLayout();
      }
    });
  }

  @override
  void performLayout() {
    final child = this.child!;
    if (_growth.boxes.isNotEmpty && _viewport.isFinite) {
      // first with the minimum heights: what is free?
      _limit(0);
      child.layout(constraints.copyWith(minHeight: 0), parentUsesSize: true);
      final growing = _growth.boxes.where((b) => b.wantsGrowth).length;
      if (growing > 0) {
        final free = _viewport - child.size.height;
        _limit(free >= 0 ? (free / growing).floorToDouble() : -free);
      }
    }
    child.layout(constraints, parentUsesSize: true);
    size = child.size;
  }
}

/// The height of a multi-line text: that of its content between
/// [minHeight] and [maxHeight] (less when the form would not fit,
/// [FormFit]), at least the minimum height of the constraints (a share
/// of the free height, yexpand). With [expands] the child is an input
/// with `expands` and gets a fixed height; else it sizes itself within
/// the limit (rich text). [fixed]: the height chosen with the handle –
/// the child has it also where the constraints ask for more.
class TextAreaBox extends SingleChildRenderObjectWidget {
  final double minHeight;
  final double maxHeight;
  final bool expands;
  final double? fixed;
  const TextAreaBox(
      {super.key,
      required this.minHeight,
      required this.maxHeight,
      this.expands = true,
      this.fixed,
      super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTextAreaBox(
      fixed ?? minHeight,
      fixed ?? maxHeight,
      expands,
      fixed != null,
      _TextGrowthScope.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderTextAreaBox)
      ..minHeight = fixed ?? minHeight
      ..maxHeight = fixed ?? maxHeight
      ..fixed = fixed != null
      ..growth = _TextGrowthScope.of(context);
  }
}

class _RenderTextAreaBox extends RenderProxyBox {
  _RenderTextAreaBox(
      this._minHeight, this._maxHeight, this._expands, this._fixed,
      this._growth);

  final bool _expands;

  bool _fixed;
  set fixed(bool value) {
    if (value == _fixed) return;
    _fixed = value;
    markNeedsLayout();
  }

  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  double _maxHeight;
  set maxHeight(double value) {
    if (value == _maxHeight) return;
    _maxHeight = value;
    markNeedsLayout();
  }

  _TextGrowth? _growth;
  set growth(_TextGrowth? value) {
    if (value == _growth) return;
    if (attached) _growth?.boxes.remove(this);
    _growth = value;
    if (attached) _growth?.boxes.add(this);
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _growth?.boxes.add(this);
  }

  @override
  void detach() {
    _growth?.boxes.remove(this);
    super.detach();
  }

  /// The content is higher than the minimum (rich text: not known).
  bool get wantsGrowth => _wants;
  bool _wants = false;

  /// The greatest height without a share of the free height.
  double get _limit => math.max(_minHeight,
      math.min(_maxHeight, _minHeight + (_growth?.limit ?? double.infinity)));

  /// The height of the content in [width] within the limits. (The input
  /// reports the height of its text as intrinsic height; asking for it
  /// also lays this box out again when the text changes.)
  double _contentHeight(double width) =>
      child!.getMaxIntrinsicHeight(width).ceilToDouble();

  double _height(double width) =>
      _contentHeight(width).clamp(_minHeight, _limit).toDouble();

  BoxConstraints _inner(BoxConstraints constraints) => _fixed
      ? constraints
          .copyWith(minHeight: 0)
          .tighten(height: _minHeight)
      : _expands
      ? constraints.tighten(
          height: constraints.constrainHeight(_height(constraints.maxWidth)))
      : BoxConstraints(maxHeight: _limit).enforce(constraints);

  @override
  void performLayout() {
    _wants = _maxHeight > _minHeight &&
        (!_expands || _contentHeight(constraints.maxWidth) > _minHeight);
    child!.layout(_inner(constraints), parentUsesSize: true);
    size = constraints.constrain(child!.size);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(child!.getDryLayout(_inner(constraints)));

  @override
  double computeMinIntrinsicHeight(double width) => _height(width);
  @override
  double computeMaxIntrinsicHeight(double width) => _height(width);
  @override
  double computeMinIntrinsicWidth(double height) =>
      child!.getMinIntrinsicWidth(double.infinity);
  @override
  double computeMaxIntrinsicWidth(double height) =>
      child!.getMaxIntrinsicWidth(double.infinity);
}

/// A scrolling form ([FormFit]); with [fill] the visible height is its
/// minimum height, so the yexpand fields (text, lists, notebook) take
/// what is free (spec 9.2.2). Needs a bounded height and has no intrinsic
/// sizes.
class FormScrollArea extends StatelessWidget {
  final EdgeInsets padding;
  final bool fill;
  final Widget child;
  const FormScrollArea(
      {super.key, required this.padding, this.fill = true, required this.child});

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final height =
            math.max(0.0, constraints.maxHeight - padding.vertical);
        return SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: fill ? height : 0),
            child: FormFit(viewport: height, child: child),
          ),
        );
      });
}
