import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import 'file_actions.dart';

/// HEIC/HEIF photos (iPhone, newer Android) are stored as JPEG: SAO, the
/// Python client and reports cannot show HEIC. A deliberate extension of
/// the image widget (Python 8.2 allows neither format).

/// Quality of the JPEG written for a HEIC photo.
const heicJpegQuality = 90;

/// The image cannot be converted (the platform does not decode HEIC, e.g.
/// Windows and Linux).
class HeicConversionException implements Exception {
  const HeicConversionException(this.name, [this.cause]);

  final String name;
  final Object? cause;

  @override
  String toString() => 'HeicConversionException($name, $cause)';
}

/// Brands of the ISO base media `ftyp` box of HEIC/HEIF images.
const _heifBrands = {
  'heic', 'heix', 'heim', 'heis', 'hevc', 'hevx', 'hevm', 'hevs', 'mif1',
  'msf1',
};

/// [file] is a HEIC/HEIF image: by its extension or its `ftyp` brand.
bool isHeic(PickedFile file) {
  final name = file.name.toLowerCase();
  if (name.endsWith('.heic') || name.endsWith('.heif')) return true;
  final b = file.bytes;
  if (b.length < 12) return false;
  final box = String.fromCharCodes(b.sublist(4, 8));
  final brand = String.fromCharCodes(b.sublist(8, 12));
  return box == 'ftyp' && _heifBrands.contains(brand);
}

/// [file] as JPEG (`name.jpg`) when it is HEIC/HEIF, else unchanged. The
/// platform decodes it (`ui.instantiateImageCodec`: Apple ImageIO,
/// Android ImageDecoder); the `image` package writes the JPEG. Throws
/// [HeicConversionException] when the platform cannot decode it.
Future<PickedFile> heicToJpeg(PickedFile file) async {
  if (!isHeic(file)) return file;
  final Uint8List rgba;
  final int width, height;
  try {
    final codec = await ui.instantiateImageCodec(file.bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    width = image.width;
    height = image.height;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    codec.dispose();
    if (data == null) throw const FormatException('no pixels');
    rgba = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (e) {
    throw HeicConversionException(file.name, e);
  }
  final picture = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: rgba.buffer,
      bytesOffset: rgba.offsetInBytes,
      numChannels: 4,
      order: img.ChannelOrder.rgba);
  final jpeg = img.encodeJpg(picture, quality: heicJpegQuality);
  final dot = file.name.lastIndexOf('.');
  final stem = dot > 0 ? file.name.substring(0, dot) : file.name;
  return (name: '$stem.jpg', bytes: jpeg);
}
