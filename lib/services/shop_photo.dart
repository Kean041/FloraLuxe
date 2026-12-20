import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

bool get canTakeShopPhoto =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

const maxShopPhotoBytes = 300 * 1024;

typedef ShopPhotoPicker = Future<Uint8List?> Function(ImageSource source);

Future<Uint8List?> pickShopPhoto(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1100,
    maxHeight: 1100,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  if (await file.length() > 15 * 1024 * 1024) {
    throw const FormatException('Select a photo under 15 MB.');
  }
  return compute(prepareShopPhoto, await file.readAsBytes());
}

// Desktop pickers can return full-size originals. Apply orientation before
// removing camera metadata, including any GPS coordinates.
Uint8List prepareShopPhoto(Uint8List bytes) {
  final input = img.decodeImage(bytes, frame: 0);
  if (input == null) throw const FormatException('Unsupported image');
  var photo = img.bakeOrientation(input);
  photo.exif.clear();
  if (photo.width > 900 || photo.height > 900) {
    photo = img.copyResize(
      photo,
      width: photo.width >= photo.height ? 900 : null,
      height: photo.width < photo.height ? 900 : null,
    );
  }
  for (final quality in [86, 70, 52]) {
    final encoded = img.encodeJpg(photo, quality: quality);
    if (encoded.length <= maxShopPhotoBytes) return encoded;
  }
  throw const FormatException(
    'The photo is too large. Choose a smaller photo.',
  );
}
