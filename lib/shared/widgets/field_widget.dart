import 'dart:async';

import 'package:url_launcher/url_launcher.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/serialization/tryton_serializer.dart';
import '../../features/model/field_definition.dart';
import '../../features/model/field_support.dart';
import '../../features/model/model_service.dart';
import '../../core/l10n/locale_provider.dart';
import '../utils/date_format_utils.dart';
import '../utils/number_format_utils.dart';
import '../utils/symbol_cache.dart' as sym_cache;
import '../../features/views/form_label_style.dart';
import 'selection_input.dart';
import '../../features/views/text_area.dart';
import '../../features/views/text_enlarge.dart';
import '../../features/views/text_overflow.dart';
import '../../core/theme/tryton_sizes.dart';

/// Renders a Tryton field as the appropriate Flutter widget.
class FieldWidget extends ConsumerWidget {
  final FieldDefinition field;
  final dynamic value;
  final bool readOnly;
  final bool isRequired;
  final void Function(dynamic newValue)? onChanged;
  final VoidCallback? onBlur;

  /// Current record values — used to evaluate PYSON in field domains.
  final Map<String, dynamic> recordValues;

  /// Name of the sibling field holding the currency/unit (from XML or fields_get).
  final String? symbolField;

  /// Relation model of the symbol field (e.g. 'res.currency').
  final String? symbolRelation;

  /// When set, a small × clear button appears inside the field decoration.
  /// Used in context forms so clearing a field removes its domain condition.
  final VoidCallback? onClear;

  /// widget= attribute from the view XML arch (overrides field.type rendering).
  /// Values: 'url', 'email', 'callto', 'sip', 'password', 'progressbar', ...
  final String? widgetOverride;

  /// Tryton model name — used to load dynamic selection options from the server.
  final String? model;

  /// Field is invalid (required/domain, spec 9.2.3 `has-error`): red border.
  final bool invalid;

  /// Initial focus (`cursor` of the form, spec 9.2.2).
  final bool autofocus;

  /// Multi-line text: the least height; it fills the height it gets
  /// (null: a fixed number of lines).
  final double? textHeight;

  const FieldWidget({
    super.key,
    required this.field,
    required this.value,
    this.readOnly = false,
    this.isRequired = false,
    this.onChanged,
    this.onBlur,
    this.recordValues = const {},
    this.symbolField,
    this.symbolRelation,
    this.onClear,
    this.widgetOverride,
    this.model,
    this.invalid = false,
    this.autofocus = false,
    this.textHeight,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (field.invisible) return const SizedBox.shrink();

    // (the same gap as the other field widgets of the form)
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: _buildField(context, ref));
  }

  Widget _buildField(BuildContext context, WidgetRef ref) {
    final effective = readOnly || field.readonly;

    // No own widget yet (E13) → read-only placeholder, never a text input
    // (the value would be shown/edited as garbage and written back).
    if (isUnsupportedField(field.type, widgetOverride)) {
      return _UnsupportedField(field: field, kind: widgetOverride ?? field.type);
    }

    // widget= XML attribute overrides the default type-based rendering.
    switch (widgetOverride) {
      case 'url':
      case 'email':
      case 'callto':
      case 'sip':
        return _LinkField(
          field: field,
          value: _safeText(value),
          scheme: widgetOverride!,
          readOnly: effective,
          isRequired: isRequired,
          onChanged: onChanged,
          onBlur: onBlur,
        );
      case 'password':
        return _TextInputField(
          initialValue: _safeText(value),
          decoration: _decoration(context),
          readOnly: effective,
          obscureText: true,
          onChanged: onChanged,
          onBlur: onBlur,
        );
      case 'progressbar':
        return _ProgressBarField(field: field, value: value);
    }

    switch (field.type) {
      case 'boolean':
        // Checkbox and label (no ListTile: it asserts in narrow cells).
        final label = isRequired
            ? RichText(
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  text: field.label,
                  style: DefaultTextStyle.of(context).style,
                  children: const [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: Colors.red),
                    ),
                  ],
                ),
              )
            : Text(field.label, overflow: TextOverflow.ellipsis);
        final checkbox = Checkbox(
            value: value as bool? ?? false,
            onChanged: effective ? null : (v) => onChanged?.call(v));
        // labels before the fields: the label cell shows the text, the
        // checkbox alone shrinks in a column narrower than it (resizing)
        final withLabel = formLabel(context, true) ?? false;
        return InkWell(
          onTap: effective ? null : () => onChanged?.call(!(value == true)),
          child: withLabel
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [checkbox, Flexible(child: label)],
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: checkbox,
                ),
        );

      case 'selection':
        return _SelectionField(
          field: field,
          value: value,
          readOnly: effective,
          required: isRequired,
          autofocus: autofocus,
          onChanged: onChanged,
          decoration: _decoration(context),
        );

      case 'date':
        return _DateField(
          field: field,
          value: value is TrytonDate ? value as TrytonDate : null,
          readOnly: effective,
          onChanged: onChanged,
        );

      case 'datetime':
        return _DateTimeField(
          field: field,
          value: value is DateTime ? value as DateTime : null,
          readOnly: effective,
          onChanged: onChanged,
        );

      case 'integer':
        final intLocale = Localizations.localeOf(context).toLanguageTag();
        return _TextInputField(
          initialValue: formatNumericValue(value, locale: intLocale, isInteger: true),
          decoration: _decoration(context),
          readOnly: effective,
          keyboardType: TextInputType.number,
          onChanged: (v) {
            final plain = v.replaceAll(RegExp(r'[^\d\-]'), '');
            onChanged?.call(int.tryParse(plain));
          },
          onBlur: onBlur,
        );

      case 'float':
      case 'numeric':
        return _NumericField(
          field: field,
          value: value,
          readOnly: effective,
          onChanged: onChanged,
          onBlur: onBlur,
          symbolField: symbolField ?? field.symbol,
          symbolRelation: symbolRelation,
          recordValues: recordValues,
        );

      case 'text':
        return _TextInputField(
          initialValue: _safeText(value),
          decoration: _decoration(context),
          readOnly: effective,
          autofocus: autofocus,
          maxLines: 4,
          minHeight: textHeight,
          title: field.label,
          heightKey: TextAreaHeights.keyOf(model ?? '', field.name),
          onChanged: onChanged,
          onBlur: onBlur,
        );

      // Many2One/One2One/Reference are edited with RecordMany2One (on the
      // record); here only the name is shown.
      case 'many2one':
      case 'one2one':
        return _TextInputField(
          initialValue: value is List && value.length > 1 && value[1] is String ? value[1] as String : '',
          decoration: _decoration(context),
          readOnly: true,
        );

      case 'one2many':
      case 'many2many':
        return _X2ManyField(field: field, value: value, readOnly: effective);

      default: // 'char' and any unknown types
        return _TextInputField(
          initialValue: _safeText(value),
          decoration: _decoration(context),
          readOnly: effective,
          autofocus: autofocus,
          onChanged: onChanged,
          onBlur: onBlur,
        );
    }
  }

  /// Converts a field value to display text, guarding against raw Map/List
  /// objects that would otherwise show as Dart's toString() representation.
  static String _safeText(dynamic value) {
    if (value == null || value == false) return '';
    if (value is String) return value;
    if (value is List || value is Map) return '';
    return value.toString();
  }

  /// Builds the input decoration.
  /// Required fields show a red asterisk (*) after the label –
  /// the Flutter/Material Design standard for mandatory fields.
  InputDecoration _decoration(BuildContext context) {
    final labelWidget = isRequired
        ? RichText(
            text: TextSpan(
              text: field.label,
              style:
                  Theme.of(context).inputDecorationTheme.labelStyle ??
                  Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
              children: const [
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: Colors.red),
                ),
              ],
            ),
          )
        : null;

    // Clear button inside the field — only when onClear is set and value exists
    final clearBtn = (!readOnly && onClear != null && _hasValue(value))
        ? IconButton(
            icon: Icon(Icons.close, size: TrytonSizes.of(context).icon(16)),
            tooltip: 'Löschen',
            padding: EdgeInsets.zero,
            constraints: BoxConstraints(minWidth: TrytonSizes.of(context).tapTarget(28), minHeight: TrytonSizes.of(context).tapTarget(28)),
            onPressed: onClear,
          )
        : null;

    return InputDecoration(
      label: formLabel(context, labelWidget),
      labelText: formLabel(context, labelWidget == null ? field.label : null),
      border: formBorder(context, readOnly: readOnly && !invalid),
      suffixIcon: clearBtn,
      // has-error: red border without text (the message comes on save)
      errorText: invalid ? '' : null,
      errorStyle: invalid ? const TextStyle(height: 0, fontSize: 0) : null,
    );
  }

  static bool _hasValue(dynamic v) =>
      v != null && v != false && !(v is String && v.isEmpty) && !(v is List && v.isEmpty);
}

// ─── Text input field with blur-based on_change trigger ──────────────────────

/// Like SAO's text widget: fires [onChanged] on every keystroke (local state)
/// but fires [onBlur] only when the field loses focus (triggers on_change RPC).
/// This prevents a server request on every character typed.
class _TextInputField extends StatefulWidget {
  final String initialValue;
  final InputDecoration decoration;
  final bool readOnly;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLines;

  /// Multi-line text: the input is at least this high and fills the
  /// height it gets ([TextAreaBox]); null: [maxLines].
  final double? minHeight;

  /// Title of the enlarged multi-line text.
  final String title;

  /// Of the height chosen with the handle ([TextAreaHeights]).
  final String heightKey;
  final bool obscureText;
  final bool autofocus;
  final void Function(dynamic)? onChanged;
  final VoidCallback? onBlur;

  const _TextInputField({
    required this.initialValue,
    required this.decoration,
    required this.readOnly,
    this.autofocus = false,
    this.keyboardType,
    this.maxLines = 1,
    this.minHeight,
    this.title = '',
    this.heightKey = '',
    this.obscureText = false,
    this.onChanged,
    this.onBlur,
  }) : inputFormatters = null;

  @override
  State<_TextInputField> createState() => _TextInputFieldState();
}

class _TextInputFieldState extends State<_TextInputField> {
  late final TextEditingController _ctrl;
  late final FocusNode _focus;

  /// Of a multi-line text.
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
    _focus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(_TextInputField old) {
    super.didUpdateWidget(old);
    // Keep controller in sync when the form reloads (e.g. after on_change)
    if (old.initialValue != widget.initialValue && !_focus.hasFocus) {
      _ctrl.text = widget.initialValue;
    }
  }

  /// The whole text in a dialog; a change is taken like typed text that
  /// is left (on_change as usual).
  Future<void> _enlarge() async {
    final text = await showEnlargedText(context,
        title: widget.title, value: _ctrl.value, readOnly: widget.readOnly);
    if (text == null || !mounted || widget.readOnly) return;
    _ctrl.text = text;
    widget.onChanged?.call(text);
    widget.onBlur?.call();
  }

  void _onFocusChange() {
    if (!_focus.hasFocus) {
      widget.onBlur?.call();
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fill = widget.minHeight != null;
    // room for the scrollbar beside the text
    final padding = (Theme.of(context).inputDecorationTheme.contentPadding ??
            const EdgeInsets.symmetric(horizontal: 12, vertical: 8))
        .resolve(Directionality.of(context));
    final input = TextFormField(
      controller: _ctrl,
      focusNode: _focus,
      autofocus: widget.autofocus,
      // (a floating label at the top, not in the middle of the area)
      decoration: fill
          ? widget.decoration.copyWith(
              alignLabelWithHint: true,
              contentPadding: padding.copyWith(right: textFieldEndSpace(context)))
          : widget.decoration,
      readOnly: widget.readOnly,
      keyboardType: widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      maxLines: widget.obscureText ? 1 : (fill ? null : widget.maxLines),
      expands: fill,
      scrollController: fill ? _scroll : null,
      textAlignVertical: fill ? TextAlignVertical.top : null,
      obscureText: widget.obscureText,
      // Update local state on every keystroke (no RPC)
      onChanged: (v) => widget.onChanged?.call(v),
    );
    return fill
        ? TextAreaBox(
            minHeight: widget.minHeight!,
            maxHeight: textAreaMaxHeight(context),
            fixed: resizedTextHeight(widget.heightKey, widget.minHeight!),
            child: TextOverflowHint(
                controller: _scroll,
                onEnlarge: _enlarge,
                onResize: (height) =>
                    TextAreaHeights.instance.set(widget.heightKey, height),
                child: input))
        : input;
  }
}

// ─── Date field ───────────────────────────────────────────────────────────────

class _DateField extends StatelessWidget {
  final FieldDefinition field;
  final TrytonDate? value;
  final bool readOnly;
  final void Function(dynamic)? onChanged;

  const _DateField({required this.field, this.value, required this.readOnly, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final formatted = value != null ? value.toString() : '';
    return TextFormField(
      readOnly: true,
      controller: TextEditingController(text: formatted),
      decoration: InputDecoration(
        labelText: formLabel(context, field.label),
        border: formBorder(context, readOnly: readOnly),
        suffixIcon: readOnly
            ? null
            : IconButton(
                icon: const Icon(Icons.calendar_today),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: value?.toDateTime() ?? DateTime.now(),
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) {
                    onChanged?.call(TrytonDate.fromDateTime(picked));
                  }
                },
              ),
      ),
    );
  }
}

// ─── Selection field ──────────────────────────────────────────────────────────

/// Entry with a filtered list (spec T2, [SelectionInput]).
class _SelectionField extends StatelessWidget {
  final FieldDefinition field;
  final dynamic value;
  final bool readOnly;
  final bool required;
  final bool autofocus;
  final void Function(dynamic)? onChanged;
  final InputDecoration decoration;

  const _SelectionField({
    required this.field,
    required this.value,
    required this.readOnly,
    required this.decoration,
    this.required = false,
    this.autofocus = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SelectionInput(
      fieldKey: ValueKey('selection-${field.name}'),
      items: field.selection ?? const [],
      value: value,
      readOnly: readOnly || onChanged == null,
      required: required,
      autofocus: autofocus,
      decoration: decoration,
      onSelected: (key) => onChanged?.call(key),
    );
  }
}

/// Position of [value] among the selection [items] (`[key, label]`):
/// same key, else same text (a key read as text), empty value (null or
/// false) → the item with key null or ''; null when not found.
int? selectionIndex(List<List<dynamic>> items, dynamic value) {
  final empty = value == null || value == false;
  for (var i = 0; i < items.length; i++) {
    final key = items[i][0];
    if (empty ? (key == null || key == '') : key == value) return i;
  }
  if (empty) return null;
  for (var i = 0; i < items.length; i++) {
    if ('${items[i][0]}' == '$value') return i;
  }
  return null;
}

// ─── Placeholder for unsupported field types / widgets ──────────────────────

class _UnsupportedField extends StatelessWidget {
  final FieldDefinition field;

  /// Field type or widget name, e.g. "binary" or "image".
  final String kind;

  const _UnsupportedField({required this.field, required this.kind});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: formLabel(context, field.label),
        border: formBorder(context),
        enabled: false,
        prefixIcon: Icon(Icons.block, size: TrytonSizes.of(context).icon(18)),
      ),
      child: Text(
        '${context.l10n.fieldNotSupported} (${field.name}: $kind)',
        style: TextStyle(color: cs.onSurfaceVariant, fontStyle: FontStyle.italic),
      ),
    );
  }
}

// ─── Date+time field ──────────────────────────────────────────────────────────

class _DateTimeField extends StatelessWidget {
  final FieldDefinition field;
  final DateTime? value;
  final bool readOnly;
  final void Function(dynamic)? onChanged;

  const _DateTimeField({required this.field, this.value, required this.readOnly, this.onChanged});

  @override
  Widget build(BuildContext context) {
    // Value is local time (decoded from UTC by TrytonSerializer); the
    // picked value is local too and is sent back as UTC on encode.
    final local = value?.toLocal();
    final formatted = local != null ? formatDateTimeValue(local) : '';
    return TextFormField(
      readOnly: true,
      controller: TextEditingController(text: formatted),
      decoration: InputDecoration(
        labelText: formLabel(context, field.label),
        border: formBorder(context, readOnly: readOnly),
        suffixIcon: readOnly
            ? null
            : IconButton(
                icon: const Icon(Icons.access_time),
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: local ?? DateTime.now(),
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2100),
                  );
                  if (date == null || !context.mounted) return;
                  final time = await showTimePicker(
                    context: context,
                    initialTime: local != null ? TimeOfDay.fromDateTime(local) : TimeOfDay.now(),
                  );
                  if (time == null) return;
                  onChanged?.call(DateTime(date.year, date.month, date.day, time.hour, time.minute));
                },
              ),
      ),
    );
  }
}

// ─── Numeric/Float field with optional currency symbol ───────────────────────

/// Renders a float/numeric field. When [symbolField] is set, loads the
/// currency/unit symbol from the server (like SAO's field.get_symbol) and
/// displays it as a prefix or suffix depending on the position returned.
class _NumericField extends ConsumerStatefulWidget {
  final FieldDefinition field;
  final dynamic value;
  final bool readOnly;
  final void Function(dynamic)? onChanged;
  final VoidCallback? onBlur;
  final String? symbolField;
  final String? symbolRelation;
  final Map<String, dynamic> recordValues;

  const _NumericField({
    required this.field,
    this.value,
    required this.readOnly,
    this.onChanged,
    this.onBlur,
    this.symbolField,
    this.symbolRelation,
    this.recordValues = const {},
  });

  @override
  ConsumerState<_NumericField> createState() => _NumericFieldState();
}

class _NumericFieldState extends ConsumerState<_NumericField> {
  String _symbol = '';
  double _position = 1.0; // <0.5 = prefix, ≥0.5 = suffix

  @override
  void initState() {
    super.initState();
    _loadSymbol();
  }

  @override
  void didUpdateWidget(_NumericField old) {
    super.didUpdateWidget(old);
    // Reload when the currency field value changes
    final oldId = _currencyId(old.recordValues);
    final newId = _currencyId(widget.recordValues);
    if (oldId != newId) _loadSymbol();
  }

  int? _currencyId(Map<String, dynamic> values) {
    if (widget.symbolField == null) return null;
    final v = values[widget.symbolField];
    if (v is List && v.isNotEmpty) return (v[0] as num?)?.toInt();
    if (v is int) return v;
    return null;
  }

  Future<void> _loadSymbol() async {
    if (widget.symbolField == null) return;
    final currencyId = _currencyId(widget.recordValues);
    if (currencyId == null || currencyId <= 0) return;
    final relation = widget.symbolRelation;
    if (relation == null || relation.isEmpty) return;

    final svc = ref.read(modelServiceProvider);
    final (sym, pos) = await sym_cache.resolveSymbol(svc, relation, currencyId);
    if (sym.isNotEmpty && mounted) {
      setState(() {
        _symbol = sym;
        _position = pos;
      });
    }
  }

  String _format(dynamic value, String locale) =>
      formatNumericValue(value, digits: widget.field.digits, locale: locale);

  dynamic _parse(String text, String locale) => parseNumericValue(text, locale);

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final displayValue = _format(widget.value, locale);
    final hasPrefix = _symbol.isNotEmpty && _position < 0.5;
    final hasSuffix = _symbol.isNotEmpty && _position >= 0.5;

    return _TextInputField(
      initialValue: displayValue,
      decoration: InputDecoration(
        labelText: formLabel(context, widget.field.label),
        border: formBorder(context, readOnly: widget.readOnly),
        prefixText: hasPrefix ? '$_symbol ' : null,
        suffixText: hasSuffix ? ' $_symbol' : null,
      ),
      readOnly: widget.readOnly,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (v) => widget.onChanged?.call(_parse(v, locale)),
      onBlur: widget.onBlur,
    );
  }
}

// ─── X2Many field (display only in MVP) ──────────────────────────────────────

class _X2ManyField extends StatelessWidget {
  final FieldDefinition field;
  final dynamic value;
  final bool readOnly;

  const _X2ManyField({required this.field, this.value, required this.readOnly});

  @override
  Widget build(BuildContext context) {
    final count = value is List ? (value as List).length : 0;
    return InputDecorator(
      decoration: InputDecoration(labelText: formLabel(context, field.label), border: formBorder(context)),
      child: Text('$count entries', style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

// ─── Link field (widget="url" / "email" / "callto" / "sip") ──────────────────

class _LinkField extends StatelessWidget {
  final FieldDefinition field;
  final String value;
  final String scheme; // 'url', 'email', 'callto', 'sip'
  final bool readOnly;
  final bool isRequired;
  final void Function(dynamic)? onChanged;
  final VoidCallback? onBlur;

  const _LinkField({
    required this.field,
    required this.value,
    required this.scheme,
    required this.readOnly,
    this.isRequired = false,
    this.onChanged,
    this.onBlur,
  });

  /// The link of [text] (Python `URL`/`Email`/`CallTo`/`SIP` widgets).
  static Uri? buildUri(String scheme, String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    switch (scheme) {
      case 'email':
        return Uri.tryParse('mailto:$t');
      case 'callto':
        return Uri.tryParse('callto:$t');
      case 'sip':
        return Uri.tryParse('sip:$t');
      default:
        // 'url' — ensure scheme present
        if (!t.contains('://')) return Uri.tryParse('http://$t');
        return Uri.tryParse(t);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Button to open the link next to the input (also while editing).
    return _LinkInput(
      field: field,
      initialValue: value,
      readOnly: readOnly,
      isRequired: isRequired,
      onChanged: onChanged,
      onBlur: onBlur,
      button: (text) {
        final uri = buildUri(scheme, text);
        return IconButton(
          key: ValueKey('open-${field.name}'),
          icon: Icon(
            switch (scheme) {
              'email' => Icons.email_outlined,
              'callto' || 'sip' => Icons.phone_outlined,
              _ => Icons.open_in_new,
            },
            size: 18,
            color: uri != null ? cs.primary : cs.outline,
          ),
          tooltip: text,
          onPressed: uri == null
              ? null
              : () async {
                  if (await canLaunchUrl(uri)) launchUrl(uri);
                },
        );
      },
    );
  }
}

/// Text input of a link field whose button follows the typed text.
class _LinkInput extends StatefulWidget {
  final FieldDefinition field;
  final String initialValue;
  final bool readOnly;
  final bool isRequired;
  final void Function(dynamic)? onChanged;
  final VoidCallback? onBlur;
  final Widget Function(String text) button;
  const _LinkInput({
    required this.field,
    required this.initialValue,
    required this.readOnly,
    required this.isRequired,
    required this.button,
    this.onChanged,
    this.onBlur,
  });

  @override
  State<_LinkInput> createState() => _LinkInputState();
}

class _LinkInputState extends State<_LinkInput> {
  late String _text = widget.initialValue;

  @override
  void didUpdateWidget(_LinkInput old) {
    super.didUpdateWidget(old);
    if (old.initialValue != widget.initialValue) _text = widget.initialValue;
  }

  @override
  Widget build(BuildContext context) {
    final f = FieldWidget(field: widget.field, value: null, isRequired: widget.isRequired);
    return _TextInputField(
      initialValue: widget.initialValue,
      decoration: f._decoration(context).copyWith(suffixIcon: widget.button(_text)),
      readOnly: widget.readOnly,
      onChanged: (v) {
        setState(() => _text = '$v');
        widget.onChanged?.call(v);
      },
      onBlur: widget.onBlur,
    );
  }
}

// ─── Progress bar field (widget="progressbar") ───────────────────────────────

class _ProgressBarField extends StatelessWidget {
  final FieldDefinition field;
  final dynamic value;
  const _ProgressBarField({required this.field, required this.value});

  @override
  Widget build(BuildContext context) {
    double? progress;
    if (value is num) progress = (value as num).toDouble().clamp(0.0, 1.0);
    return InputDecorator(
      decoration: InputDecoration(
        labelText: formLabel(context, field.label),
        border: formBorder(context),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          LinearProgressIndicator(value: progress, minHeight: 8, borderRadius: BorderRadius.circular(4)),
          if (progress != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('${(progress * 100).toStringAsFixed(0)} %', style: Theme.of(context).textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}
