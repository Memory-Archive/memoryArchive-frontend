import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'photo_metadata.dart';

/// A photo the user picked from the gallery or camera, kept in memory until
/// the memory is saved.
class PickedPhoto {
  const PickedPhoto({
    required this.name,
    required this.bytes,
    required this.mimeType,
    this.path,
    this.metadata = const PhotoMetadata(),
  });

  final String name;
  final Uint8List bytes;
  final String mimeType;

  /// Where the file is on the device (null on the web). Drafts keep it so the
  /// photo can be loaded again later.
  final String? path;

  /// Date, time and place read from the photo, if it had them.
  final PhotoMetadata metadata;

  int get sizeBytes => bytes.length;

  static Future<PickedPhoto> fromXFile(XFile file) async {
    final bytes = await file.readAsBytes();
    return PickedPhoto(
      name: file.name,
      bytes: bytes,
      mimeType: file.mimeType ?? _mimeFromName(file.name),
      path: file.path.startsWith('blob:') ? null : file.path,
      metadata: await PhotoMetadata.read(bytes),
    );
  }

  static String _mimeFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.heic')) return 'image/heic';
    return 'image/jpeg';
  }
}

/// Opens the gallery (several photos) or the camera (one photo).
class PhotoPicker {
  PhotoPicker([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Up to [limit] photos from the gallery. Returns an empty list if the user
  /// cancels.
  Future<List<PickedPhoto>> pickFromGallery({required int limit}) async {
    if (limit <= 0) return const [];
    // pickMultiImage needs a limit of at least 2.
    if (limit == 1) {
      final one = await pickOne();
      return one == null ? const [] : [one];
    }
    // No resizing here: resizing re-encodes the photo and can drop the EXIF
    // date and GPS position that "Fill in" reads.
    final files = await _picker.pickMultiImage(limit: limit);
    final photos = <PickedPhoto>[];
    for (final file in files.take(limit)) {
      photos.add(await PickedPhoto.fromXFile(file));
    }
    return photos;
  }

  Future<PickedPhoto?> takePhoto() async {
    final file = await _picker.pickImage(source: ImageSource.camera);
    return file == null ? null : PickedPhoto.fromXFile(file);
  }

  /// One photo for the profile picture, from the camera or the gallery.
  /// Unlike memory photos it is made smaller (longest side 1080 px, JPEG
  /// quality 85) so it uploads fast; the EXIF date and place aren't needed.
  Future<PickedPhoto?> pickProfilePhoto({required bool fromCamera}) async {
    final file = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1080,
      maxHeight: 1080,
      imageQuality: 85,
      preferredCameraDevice: CameraDevice.front,
    );
    return file == null ? null : PickedPhoto.fromXFile(file);
  }

  /// One photo for a saved place's cover (DAW-144), from the camera or the
  /// gallery. Made smaller (longest side 2048 px, JPEG quality 85) so most
  /// photos fit the backend's 5 MB limit; a cover needs no EXIF date or place.
  Future<PickedPhoto?> pickCoverPhoto({required bool fromCamera}) async {
    final file = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 85,
    );
    return file == null ? null : PickedPhoto.fromXFile(file);
  }

  /// One photo from the gallery (Then & Now, cover photos).
  Future<PickedPhoto?> pickOne() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    return file == null ? null : PickedPhoto.fromXFile(file);
  }
}
