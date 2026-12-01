import 'dart:typed_data';

import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

/// Slika izabrana za otpremanje.
class PickedPhoto {
  const PickedPhoto({required this.bytes, required this.filename, required this.contentType});

  final Uint8List bytes;
  final String filename;
  final MediaType contentType;
}

/// Izbor slike iz galerije; iza interfejsa da se ekran moze testirati bez sistemskog birača.
abstract class PhotoPicker {
  /// Izabrana slika, ili null kad korisnik odustane.
  Future<PickedPhoto?> pickFromGallery();
}

class GalleryPhotoPicker implements PhotoPicker {
  GalleryPhotoPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  /// Slika profila ne treba biti veca od ovoga; manja velicina drzi otpremanje ispod ogranicenja servera (5 MB).
  static const _maxSide = 1200.0;
  static const _quality = 85;

  final ImagePicker _picker;

  @override
  Future<PickedPhoto?> pickFromGallery() async {
    final file = await _picker.pickImage(source: ImageSource.gallery, maxWidth: _maxSide, maxHeight: _maxSide, imageQuality: _quality);
    if (file == null) return null;
    return PickedPhoto(bytes: await file.readAsBytes(), filename: file.name, contentType: _contentType(file));
  }

  /// Server provjerava i stvarni sadrzaj (magic bytes); ovdje se samo oznacava tip prema izvoru slike.
  static MediaType _contentType(XFile file) {
    final mime = file.mimeType;
    if (mime != null && mime.startsWith('image/')) return MediaType.parse(mime);
    final name = file.name.toLowerCase();
    if (name.endsWith('.png')) return MediaType('image', 'png');
    if (name.endsWith('.webp')) return MediaType('image', 'webp');
    return MediaType('image', 'jpeg');
  }
}
