// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';

import '../../core/l10n/locale_provider.dart';
import '../../core/theme/tryton_sizes.dart';
import 'form_dialog.dart' show dialogIsFullscreen, fullscreenDialog;
import 'record_richtext.dart' show richTextToolbar;
import 'richtext_html.dart';
import 'text_overflow.dart';

// „Enlarge“ of a multi-line text (a deliberate extension, not in the
// Python client): the whole text in a dialog of 80 % of the window –
// read only with „Copy“, else edited with OK/Cancel.

/// Shows [value] large; the edited text, null when cancelled, read only
/// or unchanged.
Future<String?> showEnlargedText(BuildContext context,
        {required String title,
        required TextEditingValue value,
        required bool readOnly}) =>
    showDialog<String>(
      context: context,
      barrierDismissible: readOnly,
      builder: (_) =>
          _TextDialog(title: title, value: value, readOnly: readOnly),
    );

/// [showEnlargedText] for rich text ([html]).
Future<String?> showEnlargedRichText(BuildContext context,
        {required String title,
        required String html,
        required bool readOnly}) =>
    showDialog<String>(
      context: context,
      barrierDismissible: readOnly,
      builder: (_) =>
          _RichTextDialog(title: title, html: html, readOnly: readOnly),
    );

class _TextDialog extends StatefulWidget {
  final String title;
  final TextEditingValue value;
  final bool readOnly;
  const _TextDialog(
      {required this.title, required this.value, required this.readOnly});

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _ctrl = TextEditingController(text: widget.value.text);
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // the cursor stays where it was, else at the start (the focus would
    // put it at the end and scroll there)
    _ctrl.selection = widget.value.selection.isValid
        ? widget.value.selection
        : const TextSelection.collapsed(offset: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _EnlargedFrame(
        title: widget.title,
        readOnly: widget.readOnly,
        copyText: () => _ctrl.text,
        onOk: () => Navigator.of(context)
            .pop(_ctrl.text == widget.value.text ? null : _ctrl.text),
        child: TextOverflowHint(
          controller: _scroll,
          child: TextField(
            key: const ValueKey('text-enlarged'),
            controller: _ctrl,
            scrollController: _scroll,
            readOnly: widget.readOnly,
            autofocus: true,
            expands: true,
            maxLines: null,
            textAlignVertical: TextAlignVertical.top,
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(fontSize: 14),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding:
                  EdgeInsets.fromLTRB(12, 12, textScrollbarSpace, 12),
            ),
          ),
        ),
      );
}

class _RichTextDialog extends StatefulWidget {
  final String title;
  final String html;
  final bool readOnly;
  const _RichTextDialog(
      {required this.title, required this.html, required this.readOnly});

  @override
  State<_RichTextDialog> createState() => _RichTextDialogState();
}

class _RichTextDialogState extends State<_RichTextDialog> {
  late final _ctrl = QuillController(
    document: Document.fromDelta(htmlToDelta(widget.html)),
    selection: const TextSelection.collapsed(offset: 0),
    readOnly: widget.readOnly,
  );

  /// The text as it was opened (to recognise changes).
  late final String _before = _html;
  final _focus = FocusNode();
  final _scroll = ScrollController();

  String get _html => deltaToHtml(_ctrl.document.toDelta());

  @override
  void initState() {
    super.initState();
    _before; // before anything is typed
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _EnlargedFrame(
        title: widget.title,
        readOnly: widget.readOnly,
        copyText: () => _ctrl.document.toPlainText().trimRight(),
        onOk: () {
          final html = _html;
          Navigator.of(context).pop(html == _before ? null : html);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.readOnly) richTextToolbar(_ctrl),
            Expanded(
              child: TextOverflowHint(
                controller: _scroll,
                child: QuillEditor(
                  key: const ValueKey('richtext-enlarged'),
                  controller: _ctrl,
                  focusNode: _focus,
                  scrollController: _scroll,
                  config: QuillEditorConfig(
                    autoFocus: !widget.readOnly,
                    padding: const EdgeInsets.fromLTRB(
                        8, 8, textScrollbarSpace, 8),
                    expands: true,
                    showCursor: !widget.readOnly,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

/// Title, text and buttons; 80 % of the window, narrow windows (like the
/// form dialog) full screen. Escape cancels.
class _EnlargedFrame extends StatelessWidget {
  final String title;
  final bool readOnly;
  final String Function() copyText;
  final VoidCallback onOk;
  final Widget child;
  const _EnlargedFrame({
    required this.title,
    required this.readOnly,
    required this.copyText,
    required this.onOk,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final size = MediaQuery.sizeOf(context);
    Widget content(bool low) => CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: Padding(
        padding: low
            ? const EdgeInsets.symmetric(horizontal: 20)
            : const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // (always a child: the text below keeps its state)
            if (low) const SizedBox.shrink() else Text(title,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            SizedBox(height: low ? 4 : 12),
            Expanded(child: child),
            SizedBox(height: low ? 0 : 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: readOnly
                  ? [
                      _CopyButton(text: copyText),
                      FilledButton(
                        key: const ValueKey('text-enlarged-close'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(l.close),
                      ),
                    ]
                  : [
                      TextButton(
                        key: const ValueKey('text-enlarged-cancel'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(l.cancel),
                      ),
                      FilledButton(
                        key: const ValueKey('text-enlarged-ok'),
                        onPressed: onOk,
                        child: Text(l.ok),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
    if (dialogIsFullscreen(size)) return fullscreenDialog(content);
    return Dialog(
      insetPadding: EdgeInsets.zero,
      child: SizedBox(
        key: const ValueKey('text-enlarged-frame'),
        width: size.width * 0.8,
        height: size.height * 0.8,
        child: content(false),
      ),
    );
  }
}

/// Copies the whole text; a tick shows that it is done.
class _CopyButton extends StatefulWidget {
  final String Function() text;
  const _CopyButton({required this.text});

  @override
  State<_CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<_CopyButton> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text()));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        key: const ValueKey('text-enlarged-copy'),
        onPressed: _copy,
        icon: Icon(_copied ? Icons.check : Icons.copy,
            size: TrytonSizes.of(context).icon(18)),
        label: Text(context.l10n.ctxCopy),
      );
}
