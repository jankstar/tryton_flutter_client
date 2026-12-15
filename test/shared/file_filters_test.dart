import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/shared/utils/file_actions.dart';

/// `filters` of binary/image fields (trytond 8.2, Python `BinaryMixin.
/// filters`) for the file picker, which knows only extensions.
void main() {
  test('no filters: every file', () {
    expect(fileTypeOf(null), (type: FileType.any, extensions: null));
    expect(fileTypeOf(' '), (type: FileType.any, extensions: null));
  });

  test('extensions and known MIME types become extensions', () {
    final r = fileTypeOf('.CSV, text/plain,application/pdf');
    expect(r.type, FileType.custom);
    expect(r.extensions, ['csv', 'txt', 'pdf']);
  });

  test('the image default: Python 8.2 plus WebP and HEIC/HEIF (converted '
      'to JPEG on upload)', () {
    final r = fileTypeOf(imageDefaultFilters);
    expect(r.type, FileType.custom);
    expect(r.extensions,
        ['png', 'jpg', 'jpeg', 'gif', 'webp', 'heic', 'heif', 'tif', 'xpm']);
    expect(imageDefaultFilters, contains('image/webp'));
    expect(imageDefaultFilters, contains('image/heic'));
  });

  test('image/* alone: the picker\'s image type; with others its '
      'extensions', () {
    expect(fileTypeOf('image/*'), (type: FileType.image, extensions: null));
    final r = fileTypeOf('image/*,.pdf');
    expect(r.type, FileType.custom);
    expect(r.extensions, containsAll(['png', 'jpg', 'pdf']));
  });

  test('an unknown MIME type or wildcard lets every file through', () {
    expect(fileTypeOf('.png,application/x-unknown'),
        (type: FileType.any, extensions: null));
    expect(fileTypeOf('video/*'), (type: FileType.any, extensions: null));
  });
}
