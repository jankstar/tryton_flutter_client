import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../core/icons/tryton_icon.dart';
import '../../core/l10n/locale_provider.dart';
import '../../core/model/model.dart' hide TextField;
import '../../core/serialization/tryton_serializer.dart';
import '../../shared/utils/file_actions.dart';
import '../../shared/utils/heic_to_jpeg.dart';
import '../../shared/dialogs/tryton_dialogs.dart' show showMessage;
import '../auth/user_preferences_provider.dart' show numberLocaleProvider;
import 'record_field_widgets.dart';
import '../../shared/errors/error_dialogs.dart';
import '../../core/theme/tryton_sizes.dart';

// Binary widgets on the record (spec 9.2.4, Python form_gtk/binary.py,
// image.py, document.py): the value is the size (int) until the content
// is read with `BinaryField.getData` (separate `read`).

/// Largest image shown as preview (Python `image.max_size`).
const imageMaxSize = 1000000;

/// Content of a binary value (bytes) or null.
Uint8List? binaryBytes(dynamic value) => switch (value) {
      TrytonBytes() => Uint8List.fromList(value.bytes),
      Uint8List() => value,
      List<int>() => Uint8List.fromList(value),
      String() => Uint8List.fromList(value.codeUnits),
      _ => null,
    };

/// A binary field of a record with its filename field (Python
/// `BinaryMixin` without the widget): size, content and the file
/// actions, shared by the form widgets and the list cells (`TreeView`).
class BinaryValue {
  BinaryValue(this.record, this.field,
      {Object? filenameAttr,
      required this.fallbackName,
      this.formNames = false})
      : filenameName = _name(filenameAttr) ??
            _name(field.description['filename']);

  /// The names of the form widget (Python 8.2 `BinaryMixin`): without a
  /// file name the record's `rec_name`, the field's `filename_ext` added
  /// on Open/Save As and removed from a selected file's name. The list
  /// cells keep the plain filename (Python list_gtk `_BinaryOpen`/
  /// `_BinarySave`).
  final bool formNames;

  /// The extension of the field's files (trytond 8.2 `filename_ext`, e.g.
  /// `jpg` of `res.user.avatar`), or null.
  String? get filenameExt => _name(field.description['filename_ext']);

  final Record record;
  final Field field;

  /// Name of the file without a filename field: the field's label.
  final String fallbackName;

  /// The field holding the file name (`filename` attribute), or null.
  final String? filenameName;

  static String? _name(Object? f) => f is String && f.isNotEmpty ? f : null;

  Field? get filenameField =>
      filenameName == null ? null : record.model.fields[filenameName];

  String? get filename {
    final v = filenameField?.get(record);
    return v is String && v.isNotEmpty ? v : null;
  }

  /// Size of the value (`get_size`): null without a file, 0 for an empty
  /// file (trytond 8.2 sends None for an empty field; Python 8.2 tests
  /// `size is not None`).
  int? get size {
    final f = field;
    final s = f is BinaryField ? f.getSize(record) : null;
    return s is int ? s : null;
  }

  /// The field holds a file (possibly empty).
  bool get hasFile => size != null;

  /// The content, read separately (only this record and field) when only
  /// the size is loaded.
  Future<Uint8List?> data() async {
    final f = field;
    final value = f is BinaryField ? await f.getData(record) : f.get(record);
    return binaryBytes(value);
  }

  /// The filename field loaded (a list may show the binary column only).
  Future<void> _loadFilename() async {
    final name = filenameName;
    if (name != null &&
        record.id >= 0 &&
        record.model.fields.containsKey(name) &&
        !record.isLoaded(name)) {
      await record.load(name, processException: false);
    }
  }

  /// The name of the file for Open/Save As: the filename field's;
  /// [formNames]: else the record's `rec_name`, with `.<filename_ext>`.
  Future<String> _fileName() async {
    var name = filename;
    if (!formNames) return name ?? fallbackName;
    if (name == null && record.id >= 0) {
      try {
        final recName = await record.recName();
        if (recName.isNotEmpty) name = recName;
      } catch (_) {
        // the fallback name
      }
    }
    name ??= fallbackName;
    final ext = filenameExt;
    return ext == null ? name : '$name.$ext';
  }

  /// „Save As…“ with the file name of the filename field.
  Future<void> saveAs() async {
    await _loadFilename();
    final bytes = await data();
    if (bytes == null) return;
    await FileActions.instance.save(await _fileName(), bytes);
  }

  /// „Open…“: written to a temporary file with its name (and extension)
  /// and opened with the system's program (mobile: shared).
  Future<void> openFile() async {
    await _loadFilename();
    final bytes = await data();
    if (bytes == null) return;
    final path =
        await FileActions.instance.writeTemp(await _fileName(), bytes);
    await FileActions.instance.open(path);
  }

  /// „Select…“: the file becomes the value ([onValue]), its name the
  /// filename field.
  ///
  /// [images] without [filters] (the image widget without its own): a
  /// photo; HEIC/HEIF is stored as JPEG (`heicToJpeg`, throws
  /// [HeicConversionException]).
  Future<void> select(void Function(dynamic value) onValue,
      {String? filters, bool images = false}) async {
    final files =
        await FileActions.instance.pick(filters: filters, images: images);
    if (files.isEmpty) return;
    var file = files.first;
    if (images && filters == null) file = await heicToJpeg(file);
    final f = filenameField;
    if (f != null) {
      var name = file.name;
      final ext = filenameExt;
      if (formNames && ext != null && name.endsWith('.$ext')) {
        name = name.substring(0, name.length - ext.length - 1);
      }
      await f.setClient(record, name);
    }
    onValue(TrytonBytes(file.bytes));
  }

  /// „Clear“: value and filename.
  Future<void> clear(void Function(dynamic value) onValue) async {
    final f = filenameField;
    if (f != null) await f.setClient(record, null);
    onValue(null);
  }
}

/// [humanSize] with the decimal point of the user's language
/// (`preferences.locale`, like Python `locale.localize`).
String localizedSize(BuildContext context, num size) {
  final point = ProviderScope.containerOf(context, listen: false)
          .read(numberLocaleProvider)
          ?.decimalPoint ??
      '.';
  return humanSize(size, decimalPoint: point);
}

/// Shared actions of the binary widgets (Python `BinaryMixin`).
mixin _BinaryActions<T extends StatefulWidget> on State<T> {
  RecordFieldArgs get args;

  BinaryValue get _value => BinaryValue(args.record, args.field,
      filenameAttr: args.node.filename,
      fallbackName: args.fd.name,
      formNames: true);

  String? get _filenameName => _value.filenameName;

  Field? get _filenameField => _value.filenameField;

  String? get filename => _value.filename;

  /// Size of the value (`get_size`).
  int? get size => _value.size;

  /// The content, read separately when only the size is loaded.
  Future<Uint8List?> data() => _value.data();

  Future<void> run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) await showErrorDialog(context, e);
    }
    if (mounted) setState(() {});
  }

  /// „Select…“: the file becomes the value, its name the filename field.
  /// The `filters` attribute; the image widget without it chooses a photo
  /// ([FileActions.pick] `images`, HEIC converted to JPEG).
  Future<void> select({bool images = false}) => run(() async {
        try {
          await _value.select(args.onValue,
              filters: args.node.filters, images: images);
        } on HeicConversionException {
          if (mounted) {
            await showMessage(context, context.l10n.heicNotConvertible);
          }
        }
      });

  /// „Save As…“.
  Future<void> saveAs() => run(_value.saveAs);

  /// „Open…“ (with a filename: written to a temporary file and opened).
  Future<void> openFile() => run(_value.openFile);

  /// „Clear“: value and filename.
  Future<void> clear() => run(() => _value.clear(args.onValue));

  Widget toolButton(IconData icon, String iconName, String tip,
          VoidCallback? onPressed,
          {Key? key}) =>
      IconButton(
        key: key,
        icon: TrytonIcon(iconName: iconName, size: TrytonSizes.of(context).icon(18), fallback: icon),
        tooltip: tip,
        visualDensity: VisualDensity.compact,
        onPressed: onPressed,
      );

  /// Save As / Select / Clear like the Python toolbar: with a value Save
  /// and Clear, without one Select.
  List<Widget> toolbar(BuildContext context, {bool images = false}) {
    final l = context.l10n;
    final hasValue = size != null;
    final name = args.node.name;
    return [
      if (hasValue)
        toolButton(Icons.download, 'tryton-download', l.saveAs, saveAs,
            key: ValueKey('binary-save-$name')),
      if (!hasValue && !args.readOnly)
        toolButton(Icons.search, 'tryton-search', l.selectFile,
            () => select(images: images),
            key: ValueKey('binary-select-$name')),
      if (hasValue && !args.readOnly)
        toolButton(Icons.clear, 'tryton-clear', l.clear, clear,
            key: ValueKey('binary-clear-$name')),
    ];
  }
}

/// `binary`: size, optionally the filename (`filename_visible`, editable,
/// with an Open icon), Save As / Select / Clear.
class RecordBinaryField extends StatefulWidget {
  final RecordFieldArgs args;
  const RecordBinaryField({super.key, required this.args});

  @override
  State<RecordBinaryField> createState() => _RecordBinaryFieldState();
}

class _RecordBinaryFieldState extends State<RecordBinaryField>
    with _BinaryActions {
  @override
  RecordFieldArgs get args => widget.args;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final showName = _filenameName != null && args.node.filenameVisible;
    return InputDecorator(
      decoration: args.decoration(context),
      child: Row(children: [
        if (showName)
          Expanded(
            child: RecordTextInput(
              key: ValueKey('binary-filename-${args.node.name}'),
              format: () => filename ?? '',
              parse: (t) => (ok: true, value: t.isEmpty ? null : t),
              readOnly: args.readOnly,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                prefixIcon: size != null
                    ? IconButton(
                        icon: TrytonIcon(
                            iconName: 'tryton-open', size: TrytonSizes.of(context).icon(16), fallback: Icons.open_in_new),
                        tooltip: l.openFile,
                        onPressed: openFile,
                      )
                    : null,
              ),
              onText: (v) {
                final f = _filenameField;
                if (f != null) f.setClient(args.record, v);
              },
            ),
          ),
        Expanded(
          flex: showName ? 0 : 1,
          // Python 8.2: empty without a file, „0B“ for an empty one
          child: Text(size == null ? '' : localizedSize(context, size!),
              key: ValueKey('binary-size-${args.node.name}'),
              textAlign: TextAlign.end),
        ),
        ...toolbar(context),
      ]),
    );
  }
}

/// `image`: preview (`width`/`height`, default 300×100; `border`
/// rounded/circle; at most [imageMaxSize]), Save As / Select / Clear.
class RecordImageField extends StatefulWidget {
  final RecordFieldArgs args;
  const RecordImageField({super.key, required this.args});

  @override
  State<RecordImageField> createState() => _RecordImageFieldState();
}

class _RecordImageFieldState extends State<RecordImageField>
    with _BinaryActions {
  @override
  RecordFieldArgs get args => widget.args;

  Uint8List? _bytes;
  Object? _shown;

  /// Loads the image when the value changed (only up to [imageMaxSize]).
  void _update() {
    final value = args.field.get(args.record);
    if (identical(value, _shown)) return;
    _shown = value;
    _bytes = binaryBytes(value);
    if (_bytes == null && value is int && value > 0 && value <= imageMaxSize) {
      data().then((bytes) {
        if (mounted) setState(() => _bytes = bytes);
      }).catchError((Object _) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    _update();
    final width = (args.node.width ?? 300).toDouble();
    final height = (args.node.height ?? 100).toDouble();
    Widget image = _bytes == null || _bytes!.isEmpty
        ? Icon(Icons.image_outlined,
            size: height * 0.6, color: Theme.of(context).colorScheme.outline)
        : Image.memory(_bytes!,
            key: ValueKey('image-${args.node.name}'),
            width: width,
            height: height,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined));
    switch (args.node.attrs['border']) {
      case 'circle':
        image = ClipOval(child: SizedBox(width: height, height: height, child: image));
      case 'rounded':
        image = ClipRRect(borderRadius: BorderRadius.circular(8), child: image);
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(width: width, height: height, child: Center(child: image)),
      Row(mainAxisSize: MainAxisSize.min, children: toolbar(context, images: true)),
    ]);
  }
}

/// `document`: preview of a PDF (printing) or an image, Open externally,
/// Save As / Select / Clear.
/// [bytes] start with `%PDF`.
bool isPdf(Uint8List b) =>
    b.length > 4 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46;

/// Preview of a document (widget `document`, attachment preview): a PDF
/// with its pages, else an image (or the size when it is none).
Widget documentPreview(Uint8List bytes, {required String keyName}) => isPdf(bytes)
    ? PdfPreview(
        key: ValueKey('document-pdf-$keyName'),
        build: (_) async => bytes,
        useActions: false,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
      )
    : Image.memory(bytes,
        key: ValueKey('document-image-$keyName'),
        fit: BoxFit.contain,
        errorBuilder: (context, _, _) =>
            Center(child: Text(localizedSize(context, bytes.length))));

class RecordDocumentField extends StatefulWidget {
  final RecordFieldArgs args;
  const RecordDocumentField({super.key, required this.args});

  @override
  State<RecordDocumentField> createState() => _RecordDocumentFieldState();
}

class _RecordDocumentFieldState extends State<RecordDocumentField>
    with _BinaryActions {
  @override
  RecordFieldArgs get args => widget.args;

  Uint8List? _bytes;
  Object? _shown;

  void _update() {
    final value = args.field.get(args.record);
    if (identical(value, _shown)) return;
    _shown = value;
    _bytes = binaryBytes(value);
    if (_bytes == null && value is int && value > 0) {
      data().then((bytes) {
        if (mounted) setState(() => _bytes = bytes);
      }).catchError((Object _) {});
    }
  }


  @override
  Widget build(BuildContext context) {
    _update();
    final bytes = _bytes;
    final height = (args.node.height ?? 400).toDouble();
    final preview = bytes == null || bytes.isEmpty
        ? const SizedBox(height: 40)
        : SizedBox(
            height: height,
            child: documentPreview(bytes, keyName: args.node.name));
    return InputDecorator(
      decoration: args.decoration(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        preview,
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (size != null)
            toolButton(Icons.open_in_new, 'tryton-open', context.l10n.openFile, openFile,
                key: ValueKey('document-open-${args.node.name}')),
          ...toolbar(context),
        ]),
      ]),
    );
  }
}
