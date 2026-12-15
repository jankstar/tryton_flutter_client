import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// A file chosen by the user: name and content.
typedef PickedFile = ({String name, Uint8List bytes});

/// The `filters` of the image widget without its own (desktop; mobile
/// platforms open the photo library, see [FileActions.pick]): those of the
/// Python client 8.2 (`Image.default_filters`, SAO the same) plus – a
/// deliberate extension – WebP (Flutter decodes it on every platform) and
/// HEIC/HEIF, which the image widget converts to JPEG on upload
/// (`heicToJpeg`: SAO, the Python client and reports cannot show HEIC).
const imageDefaultFilters =
    'image/png,image/jpeg,image/gif,image/webp,image/heic,image/heif,'
    '.png,.jpg,.gif,.webp,.heic,.heif,.tif,.xpm';

/// Extensions of the MIME types a `filters` attribute may name (the file
/// picker filters by extension only).
const _mimeExtensions = <String, List<String>>{
  'image/png': ['png'],
  'image/jpeg': ['jpg', 'jpeg'],
  'image/gif': ['gif'],
  'image/tiff': ['tif', 'tiff'],
  'image/bmp': ['bmp'],
  'image/webp': ['webp'],
  'image/svg+xml': ['svg'],
  'image/x-xpixmap': ['xpm'],
  'image/heic': ['heic'],
  'image/heif': ['heif'],
  'application/pdf': ['pdf'],
  'application/zip': ['zip'],
  'application/json': ['json'],
  'application/xml': ['xml'],
  'text/xml': ['xml'],
  'text/plain': ['txt'],
  'text/csv': ['csv'],
  'text/html': ['html', 'htm'],
  'application/msword': ['doc'],
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document': [
    'docx'
  ],
  'application/vnd.ms-excel': ['xls'],
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': [
    'xlsx'
  ],
  'application/vnd.oasis.opendocument.text': ['odt'],
  'application/vnd.oasis.opendocument.spreadsheet': ['ods'],
};

/// Extensions of `image/*`.
const _imageExtensions = [
  'png', 'jpg', 'jpeg', 'gif', 'tif', 'tiff', 'bmp', 'webp', 'svg', 'heic',
];

/// The file types of a `filters` attribute (trytond 8.2, Python
/// `BinaryMixin.filters` „All Supported Types“): comma separated MIME
/// types and extensions (`.png`). The file picker knows only extensions:
/// known MIME types and `image/*` become theirs; any other MIME type or
/// wildcard lets every file through (better than hiding allowed ones).
/// Without filters every file.
({FileType type, List<String>? extensions}) fileTypeOf(String? filters) {
  const any = (type: FileType.any, extensions: null);
  if (filters == null || filters.trim().isEmpty) return any;
  final types = [
    for (final t in filters.split(','))
      if (t.trim().isNotEmpty) t.trim().toLowerCase()
  ];
  if (types.length == 1 && types.single == 'image/*') {
    return (type: FileType.image, extensions: null);
  }
  final extensions = <String>{};
  for (final t in types) {
    if (t.startsWith('.')) {
      extensions.add(t.substring(1));
    } else if (t == 'image/*') {
      extensions.addAll(_imageExtensions);
    } else if (_mimeExtensions[t] case final known?) {
      extensions.addAll(known);
    } else {
      return any;
    }
  }
  return extensions.isEmpty
      ? any
      : (type: FileType.custom, extensions: extensions.toList());
}

/// File operations of the client (Python `common.file_open` /
/// `file_write`, SAO downloads): choosing, saving, opening, sharing and
/// printing. [instance] is replaced in tests.
class FileActions {
  static FileActions instance = FileActions();

  /// Desktop platforms open files with the system; mobile ones share them
  /// (preview and „open in …“ of the share sheet).
  bool get desktop =>
      !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

  /// iOS and Android: photos come from the photo library / gallery.
  bool get mobile => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  /// Chooses files ([multiple]; [filters] the types of a `filters`
  /// attribute, see [fileTypeOf]); empty when cancelled. [images] without
  /// [filters]: a photo – on iOS/Android from the photo library (iOS hands
  /// out a compatible representation, i.e. JPEG instead of HEIC), elsewhere
  /// by the extensions of [imageDefaultFilters]. With [filters] the Files
  /// picker also on mobile platforms (the field's own types).
  Future<List<PickedFile>> pick(
      {bool multiple = false, bool images = false, String? filters}) async {
    final photos = images && filters == null && mobile;
    final (:type, :extensions) = photos
        ? (type: FileType.image, extensions: null)
        : fileTypeOf(filters ?? (images ? imageDefaultFilters : null));
    final darwin = photos
        ? const DarwinOptions(
            assetRepresentationMode: DarwinAssetRepresentationMode.compatible)
        : const DarwinOptions();
    final files = multiple
        ? await FilePicker.pickFiles(
            type: type, allowedExtensions: extensions, darwinOptions: darwin)
        : [
            ?await FilePicker.pickFile(
                type: type,
                allowedExtensions: extensions,
                darwinOptions: darwin)
          ];
    return [
      for (final f in files) (name: f.name, bytes: await f.xFile.readAsBytes())
    ];
  }

  /// Asks where to save [bytes] as [name] and writes them; false when
  /// cancelled.
  Future<bool> save(String name, Uint8List bytes) async =>
      await FilePicker.saveFile(fileName: name, bytes: bytes) != null;

  /// Writes [bytes] to a new temporary directory as [name] (Python
  /// `file_write`); returns the path.
  Future<String> writeTemp(String name, List<int> bytes) async {
    final dir = await Directory.systemTemp.createTemp('tryton');
    final safe = name.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}${safe.isEmpty ? 'file' : safe}');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// Opens the file at [path] (desktop: system application, mobile: share
  /// sheet with preview).
  Future<void> open(String path) async {
    if (desktop) {
      final result = await OpenFilex.open(path);
      if (result.type != ResultType.done) {
        throw FileSystemException(result.message, path);
      }
      return;
    }
    await share(path);
  }

  /// Shares the file at [path].
  Future<void> share(String path) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
  }

  /// Prints [bytes] (PDF through the system print dialog); other types are
  /// opened.
  Future<void> print(String name, String type, Uint8List bytes, String path) async {
    if (type.toLowerCase() == 'pdf') {
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
      return;
    }
    await open(path);
  }
}

/// Size like Python `common.humanize(size, 'B')`: `950B`, `1.2kB`,
/// `3MB` (decimal units, at most 2 decimals).
String humanSize(num size, {String decimalPoint = '.'}) {
  const units = ['', 'k', 'M', 'G', 'T', 'P'];
  var value = size.toDouble();
  var unit = 0;
  while (value.abs() > 1000 && unit < units.length - 1) {
    value /= 1000;
    unit++;
  }
  final text = value == value.roundToDouble()
      ? value.toInt().toString()
      : value
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'\.?0+$'), '')
          .replaceFirst('.', decimalPoint);
  return '$text${units[unit]}B';
}
