import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart' show XFile;

/// Hands finished pictures to the user.
class PictureSaver {
  const PictureSaver();

  /// Where the pictures go, in words.
  String get place => kIsWeb ? 'your downloads' : 'your gallery';

  /// Saves a PNG picture. [name] is without ".png". Throws
  /// [PictureNotAllowed] when the user keeps the app out of the gallery.
  Future<void> save(Uint8List png, String name) async {
    if (kIsWeb) {
      final file = '$name.png';
      await XFile.fromData(png, name: file, mimeType: 'image/png').saveTo(file);
      return;
    }
    if (!await Gal.requestPermission()) throw const PictureNotAllowed();
    try {
      await Gal.putImageBytes(png, name: name);
    } on GalException catch (error) {
      if (error.type == GalExceptionType.permissionDenied) {
        throw const PictureNotAllowed();
      }
      rethrow;
    }
  }
}

class PictureNotAllowed implements Exception {
  const PictureNotAllowed();
}
