import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tryton_flutter_client/shared/utils/heic_to_jpeg.dart';

/// HEIC/HEIF photos of the image widget are stored as JPEG (deliberate
/// extension; decoded by the platform – the test engine on macOS uses
/// ImageIO like the app).
void main() {
  final heic = File('test/fixtures/photo.heic').readAsBytesSync();
  final decodes = Platform.isMacOS;

  test('HEIC by extension or ftyp brand', () {
    expect(isHeic((name: 'IMG_0001.HEIC', bytes: Uint8List(0))), isTrue);
    expect(isHeic((name: 'a.heif', bytes: Uint8List(0))), isTrue);
    expect(isHeic((name: 'photo', bytes: heic)), isTrue, reason: 'brand');
    expect(isHeic((name: 'a.jpg', bytes: Uint8List.fromList([0xFF, 0xD8]))),
        isFalse);
  });

  test('HEIC becomes JPEG: name .jpg, JPEG content, same size', () async {
    final out = await heicToJpeg((name: 'IMG_0001.HEIC', bytes: heic));
    expect(out.name, 'IMG_0001.jpg');
    expect(out.bytes.sublist(0, 3), [0xFF, 0xD8, 0xFF], reason: 'JPEG SOI');
    final image = img.decodeJpg(out.bytes)!;
    expect((image.width, image.height), (16, 24));
  }, skip: decodes ? false : 'the platform decodes HEIC (macOS here)');

  test('other files stay unchanged', () async {
    final png = (name: 'a.png', bytes: Uint8List.fromList([0x89, 0x50, 1]));
    expect(identical(await heicToJpeg(png), png), isTrue);
  });

  test('an undecodable HEIC: HeicConversionException', () async {
    await expectLater(
        heicToJpeg((name: 'broken.heic', bytes: Uint8List.fromList([1, 2]))),
        throwsA(isA<HeicConversionException>()));
  });
}
