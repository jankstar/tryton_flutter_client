import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/locale_provider.dart';
import '../../core/model/model.dart';
import '../../core/rpc/error_processing.dart';
import '../../core/screen/screen.dart';
import '../../core/xml/view_definition.dart';
import '../../shared/dialogs/tryton_dialogs.dart';
import '../../shared/errors/error_dialogs.dart';
import '../actions/action_service.dart';
import '../model/model_service.dart';
import '../model/selection_loader.dart';
import 'form_edit_scope.dart';
import 'record_form.dart';
import 'record_menu.dart';
import 'record_widget_values.dart';
import 'text_area.dart';
import '../../core/theme/tryton_sizes.dart';
import 'wizard_widget.dart' show wizardInvalidTexts;

/// Form popup (SAO `Sao.Window.Form`) on [screen]: a new record
/// ([newRecord], with [defaults]) or the current record. With
/// [saveCurrent] the dialog saves itself (many2one open/new), otherwise
/// the record stays in its group (x2many: saved with the parent).
/// [many] allows "… and New" (−1 unlimited, n remaining). [x2many] adds
/// the mini toolbar (Previous/Next, New, Delete, Undelete); there
/// [removeOnDelete] unlinks (many2many) instead of deleting.
///
/// Returns true for OK on a writable record (SAO `callback(result)`).
Future<bool> showFormDialog(
  BuildContext context,
  TrytonScreen screen, {
  bool newRecord = false,
  Map<String, dynamic>? defaults,
  int many = 0,
  bool saveCurrent = false,
  String? title,
  List<String> breadcrumb = const [],
  bool x2many = false,
  bool removeOnDelete = false,
}) async {
  if (screen.currentView?.viewType != 'form') {
    await screen.switchView(viewType: 'form');
  }
  if (newRecord) await screen.newRecord(values: defaults);
  if (!context.mounted || screen.currentView?.viewType != 'form') {
    return false;
  }
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => FormDialog(
      screen: screen,
      newRecord: newRecord,
      many: many,
      saveCurrent: saveCurrent,
      title: title,
      breadcrumb: breadcrumb,
      x2many: x2many,
      removeOnDelete: removeOnDelete,
    ),
  );
  return result ?? false;
}

/// Title with breadcrumb: the last two levels before the title,
/// `… › ` when there are more (SAO `Window.Form`).
String breadcrumbTitle(List<String> breadcrumb, String? title) {
  final parts = [...breadcrumb, if (title != null && title.isNotEmpty) title];
  if (parts.isEmpty) return '';
  String short(String s) => s.length > 30 ? '${s.substring(0, 29)}…' : s;
  final start = math.max(0, parts.length - 3);
  final shown = [
    for (var i = start; i < parts.length - 1; i++) short(parts[i]),
    parts.last,
  ].join(' › ');
  return parts.length > 3 ? '… › $shown' : shown;
}

/// Below this window width the dialogs (form popup, search, enlarged
/// list or text) are full screen.
const double formDialogFullscreenWidth = 600;

/// Below this window height (a phone in landscape) they are full screen
/// too: margins would leave too little above the on-screen keyboard.
const double formDialogFullscreenHeight = 480;

/// The dialogs take the whole window of [size].
bool dialogIsFullscreen(Size size) =>
    size.width < formDialogFullscreenWidth ||
    size.height < formDialogFullscreenHeight;

/// Below this height of its content a full-screen dialog leaves out what
/// is not needed for typing (title, tool bar, status): a phone in
/// landscape with the on-screen keyboard.
const double dialogLowHeight = 240;

/// Full-screen dialog; [builder] gets whether it is low now
/// ([dialogLowHeight]).
Widget fullscreenDialog(Widget Function(bool low) builder) =>
    Dialog.fullscreen(
      child: SafeArea(
        child: LayoutBuilder(
            builder: (_, box) => builder(box.maxHeight < dialogLowHeight)),
      ),
    );

/// Share of the window (width and height) of an enlarged x2many widget
/// ([enlargedDialog]).
const double enlargedDialogFactor = 0.95;

/// Least distance of [enlargedDialog] to every side of the safe area.
const double enlargedDialogMargin = 16;

/// Frame of an enlarged widget: [enlargedDialogFactor] of the window with
/// at least [enlargedDialogMargin] around it, very small windows full
/// screen. To be shown with `showDialog`, whose SafeArea keeps it off the
/// notch and the home indicator (the margin counts from there).
Widget enlargedDialog(BuildContext context, {required Widget child}) {
  final size = MediaQuery.sizeOf(context);
  if (dialogIsFullscreen(size)) {
    return Dialog.fullscreen(child: child);
  }
  return Dialog(
    insetPadding: const EdgeInsets.all(enlargedDialogMargin),
    // (limited by the insets: the margin wins over the factor)
    child: SizedBox(
      key: const ValueKey('enlarged-frame'),
      width: size.width * enlargedDialogFactor,
      height: size.height * enlargedDialogFactor,
      child: child,
    ),
  );
}

class FormDialog extends ConsumerStatefulWidget {
  final TrytonScreen screen;
  final bool newRecord;
  final int many;
  final bool saveCurrent;
  final String? title;
  final List<String> breadcrumb;
  final bool x2many;
  final bool removeOnDelete;

  const FormDialog({
    super.key,
    required this.screen,
    this.newRecord = false,
    this.many = 0,
    this.saveCurrent = false,
    this.title,
    this.breadcrumb = const [],
    this.x2many = false,
    this.removeOnDelete = false,
  });

  @override
  ConsumerState<FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends ConsumerState<FormDialog> {
  final Map<String, dynamic> _pending = {};
  ViewDefinition? _viewDef;
  SelectionLoader? _selections;
  Record? _record;
  String? _message;
  bool _busy = false;
  late int _many = widget.many;

  TrytonScreen get _screen => widget.screen;
  /// Python `screen.group.readonly`; an x2many popup on the child group
  /// takes the parent's state from its screen (Python: the child screen is
  /// created with `readonly` = the parent group's).
  bool get _readonly => _screen.screenReadonly || _screen.group.readonly;

  @override
  void initState() {
    super.initState();
    _screen.addListener(_onChanged);
    _onChanged();
  }

  @override
  void dispose() {
    _screen.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    final record = _screen.currentRecord;
    if (!identical(record, _record)) {
      _record = record;
      _pending.clear();
      _viewDef = null;
      _loadRecord();
    }
    if (mounted) setState(() {});
  }

  /// All fields of the record and the options of method-based selections.
  Future<void> _loadRecord() async {
    final record = _record;
    final view = _screen.currentView;
    if (record == null || view == null) return;
    try {
      await record.load('*');
    } on HandledRpcError {
      // shown
    }
    if (!view.definition.fields.values.any(SelectionLoader.isDynamic)) {
      return;
    }
    final svc = ref.read(modelServiceProvider);
    final model = _screen.model.name;
    final loader = _selections ??= SelectionLoader((method, values) =>
        svc.getSelectionOptions(model, method, values: values));
    final viewDef =
        await loader.applyTo(view.definition, recordWidgetValues(record));
    if (mounted && identical(_record, record)) {
      setState(() => _viewDef = viewDef);
    }
  }

  Future<void> _write(String name, dynamic value) async {
    final record = _record;
    if (record == null) return;
    try {
      await setRecordWidgetValue(record, name, value);
    } on HandledRpcError {
      // shown
    }
    if (!mounted) return;
    setState(() {});
    final view = _screen.currentView;
    if (view != null && SelectionLoader.hasChangeWith(view.definition)) {
      final viewDef = await _selections?.applyTo(
          view.definition, recordWidgetValues(record));
      if (mounted && viewDef != null) setState(() => _viewDef = viewDef);
    }
  }

  Future<void> _flushPending() async {
    // Focused inputs (also of an inline x2many form) write on focus loss.
    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(Duration.zero);
    final record = _record;
    if (record == null) return;
    final pending = Map<String, dynamic>.from(_pending);
    _pending.clear();
    for (final MapEntry(key: name, value: value) in pending.entries) {
      await setRecordWidgetValue(record, name, value);
    }
    // also the inline x2many forms (their text was written on focus loss)
    await recordTreeIdle(record);
  }

  /// Valid record of the view, else the message in the info bar.
  bool _validate() {
    final record = _record;
    if (record == null || _readonly) return true;
    if (record.validate(fields: _screen.currentView?.fields)) {
      _message = null;
      return true;
    }
    setState(() => _message = record.invalidMessage(wizardInvalidTexts(context)));
    return false;
  }

  /// [_validate] and, with `pre_validate` of the x2many field, the check of
  /// the server (Python `WinForm._validate`); errors were shown.
  Future<bool> _validateAll() async {
    if (!_validate()) return false;
    final record = _record;
    if (record == null || _readonly || !_screen.preValidate) return true;
    try {
      await record.preValidate();
      return true;
    } on HandledRpcError {
      return false;
    }
  }

  /// OK / "… and New" (SAO `response(RESPONSE_OK/ACCEPT)`).
  Future<void> _accept({bool andNew = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _flushPending();
      if (!mounted) return;
      if (_readonly || _record == null) {
        Navigator.of(context).pop(false);
        return;
      }
      if (!await _validateAll()) return;
      if (widget.saveCurrent && !await _screen.saveCurrent()) return;
      if (!mounted) return;
      if (andNew) {
        await _screen.newRecord();
        _many -= 1;
      } else {
        Navigator.of(context).pop(true);
      }
    } on HandledRpcError {
      // shown; the dialog stays
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Cancel / Delete / Discard changes: a new record is removed, changes
  /// are discarded (a record added to the group keeps its mark).
  Future<void> _cancel() async {
    if (_busy) return;
    final record = _record;
    if (!_readonly && record != null) {
      _pending.clear();
      final added = record.modifiedFields.contains('id');
      try {
        if (record.id < 0 || widget.saveCurrent) {
          await _screen.cancelCurrent();
        } else if (record.modified) {
          record.cancel();
          await record.load('*');
        }
      } on HandledRpcError {
        // shown
      }
      if (added && !record.destroyed) record.modifiedFields.add('id');
    }
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _navigate({required bool next}) async {
    await _flushPending();
    if (!mounted || !await _validateAll()) return;
    next ? await _screen.displayNext() : await _screen.displayPrevious();
  }

  Future<void> _newInGroup() async {
    await _flushPending();
    if (!mounted || !await _validateAll()) return;
    await _screen.newRecord();
  }

  /// A `<button>` of the form (Python: the form view of the dialog's
  /// screen runs `screen.button`); the dialog gives the screen the hooks
  /// a [ScreenWidget] sets for its own screens, unless it has them.
  Future<void> _button(ButtonNode node) async {
    if (_busy || _record == null) return;
    final screen = _screen;
    screen.onConfirm ??= (text) => showSur(context, text);
    screen.onPreValidationFailed ??= (message) =>
        showWarning(context, context.l10n.preValidation, message);
    screen.invalidTexts ??= () => wizardInvalidTexts(context);
    screen.onAction ??= (action, data, actionContext) => ref
        .read(actionServiceProvider)
        .execute(action,
            data: data,
            context: actionContext,
            keyword: true,
            ui: DialogActionUi(context),
            screen: screen);
    setState(() => _busy = true);
    try {
      await _flushPending();
      await screen.button(node);
    } on HandledRpcError {
      // shown
    } catch (e) {
      if (mounted) await showErrorDialog(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final record = _record;
    final view = _screen.currentView;
    final size = MediaQuery.sizeOf(context);
    final title = breadcrumbTitle(widget.breadcrumb, widget.title);

    // a text (yexpand) takes the free height: the dialog uses its whole
    // height (Python `default_size`), else it is as high as its content
    final fills = record != null &&
        view?.formRoot != null &&
        hasExpandingText(view!.formRoot!.children, view.definition);
    Widget scroll(Widget child) => FormScrollArea(
        padding: const EdgeInsets.all(16), fill: fills, child: child);

    final Widget body = record == null || view?.formRoot == null
        ? const SizedBox(
            height: 120, child: Center(child: CircularProgressIndicator()))
        : scroll(
            // the dialog has its own buttons: no reports to a form below
            FormEditScope(
              onEdit: null,
              child: RecordForm(
              key: ObjectKey(record),
              hideButtons: _screen.screenReadonly,
              model: _screen.model.name,
              root: view!.formRoot!,
              viewDef: _viewDef ?? view.definition,
              record: record,
              onTextChanged: (name, value) => _pending[name] = value,
              onBlur: (name) {
                if (_pending.containsKey(name)) {
                  _write(name, _pending.remove(name));
                }
              },
              onChangedImmediate: _write,
              onButton: _button,
              isReadOnly: _readonly || record.readonly || record.deleted ||
                  record.removed,
            ),
            ),
          );

    final String okLabel;
    if (widget.saveCurrent && !_readonly) {
      okLabel = l.save;
    } else if (_readonly) {
      okLabel = l.close;
    } else if (widget.newRecord) {
      okLabel = l.add;
    } else {
      okLabel = l.applyChanges;
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _cancel,
          ..._shortcuts(),
        },
        child: _frame(
          size,
          (low) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // (always a child: the ones below keep their state)
                if (low) const SizedBox.shrink() else Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Text(title,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ),
                if (low)
                  const SizedBox.shrink()
                else if (widget.x2many)
                  _buildToolbar()
                else
                  const SizedBox.shrink(),
                if (_message != null)
                  Container(
                    key: const ValueKey('form-dialog-invalid'),
                    color: cs.errorContainer,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(_message!,
                        style: TextStyle(color: cs.onErrorContainer)),
                  ),
                fills ? Expanded(child: body) : Flexible(child: body),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (!_readonly)
                        TextButton(
                          onPressed: _busy ? null : _cancel,
                          child: Text(
                              widget.newRecord ? l.delete : l.discardChanges),
                        ),
                      if (widget.newRecord && widget.many != 0)
                        OutlinedButton(
                          onPressed: _busy || _many == 0
                              ? null
                              : () => _accept(andNew: true),
                          child: Text(widget.saveCurrent && !_readonly
                              ? l.saveAndNew
                              : l.addAndNew),
                        ),
                      FilledButton(
                        onPressed: _busy ? null : _accept,
                        child: Text(okLabel),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ),
      ),
    );
  }

  /// At least 90 % of the window's width, as high as the content up to
  /// 90 % of its height; small windows ([dialogIsFullscreen]) full screen.
  static Widget _frame(Size size, Widget Function(bool low) content) {
    if (dialogIsFullscreen(size)) return fullscreenDialog(content);
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
          horizontal: size.width * 0.05, vertical: size.height * 0.05),
      child: SizedBox(
        key: const ValueKey('form-dialog-frame'),
        width: size.width * 0.9,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: size.height * 0.9),
          child: content(false),
        ),
      ),
    );
  }

  /// Activation of the mini toolbar (Python/SAO `WinForm`
  /// `_set_button_sensitive`): New with create right, Delete with delete
  /// right on a deletable record (many2many Remove: write and read right),
  /// Undelete on a marked record; nothing while read only. New also stops
  /// at the `size` limit of „… and New“.
  bool get _canNew =>
      !_readonly &&
      _screen.model.access.create &&
      !(_many == 0 && widget.many != 0);

  bool get _canDelete {
    final record = _record;
    if (_readonly || record == null || record.deleted || record.removed) {
      return false;
    }
    final access = _screen.model.access;
    return widget.removeOnDelete
        ? access.write && access.read
        : access.delete && record.deletable;
  }

  bool get _canUndelete {
    final record = _record;
    return !_readonly && record != null && (record.deleted || record.removed);
  }

  /// The record shortcuts on the dialog's buttons (SAO
  /// `set_shortcuts`: Save/OK, and for x2many New, Delete,
  /// Previous/Next).
  Map<ShortcutActivator, VoidCallback> _shortcuts() {
    if (_busy) return const {};
    final record = _record;
    final group = _screen.group;
    final index = record == null ? -1 : group.indexOf(record);
    return {
      recordShortcut(RecordAction.save)!: _accept,
      if (widget.x2many) ...{
        if (index > 0)
          recordShortcut(RecordAction.previous)!: () => _navigate(next: false),
        if (index >= 0 && index < group.length - 1)
          recordShortcut(RecordAction.next)!: () => _navigate(next: true),
        if (_canNew) recordShortcut(RecordAction.newRecord)!: _newInGroup,
        if (_canDelete && record != null)
          recordShortcut(RecordAction.delete)!: () => _screen.remove(
              records: [record], remove: widget.removeOnDelete),
      },
    };
  }

  /// x2many mini toolbar: Previous/Next with position, New, Delete,
  /// Undelete.
  Widget _buildToolbar() {
    final l = context.l10n;
    final record = _record;
    final group = _screen.group;
    final index = record == null ? -1 : group.indexOf(record);
    Widget button(IconData icon, String tip, VoidCallback? onPressed,
            {Key? key}) =>
        IconButton(
          key: key,
          icon: Icon(icon, size: TrytonSizes.of(context).icon(18)),
          tooltip: tip,
          onPressed: _busy ? null : onPressed,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        button(Icons.arrow_back_ios, l.previousRecord,
            index > 0 ? () => _navigate(next: false) : null,
            key: const ValueKey('form-dialog-previous')),
        Text(index < 0 ? '_/${group.length}' : '${index + 1}/${group.length}',
            style: const TextStyle(fontSize: 12)),
        button(Icons.arrow_forward_ios, l.nextRecord,
            index >= 0 && index < group.length - 1
                ? () => _navigate(next: true)
                : null,
            key: const ValueKey('form-dialog-next')),
        const SizedBox(width: 8),
        button(Icons.add, l.createNew, _canNew ? _newInGroup : null,
            key: const ValueKey('form-dialog-new')),
        button(widget.removeOnDelete ? Icons.link_off : Icons.delete_outline,
            widget.removeOnDelete ? l.x2mRemoveAction : l.delete,
            _canDelete && record != null
                ? () => _screen.remove(
                    records: [record], remove: widget.removeOnDelete)
                : null,
            key: const ValueKey('form-dialog-delete')),
        button(Icons.restore_from_trash_outlined, l.undelete,
            _canUndelete ? _screen.unremove : null,
            key: const ValueKey('form-dialog-undelete')),
      ]),
    );
  }
}
