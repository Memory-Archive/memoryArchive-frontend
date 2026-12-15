import '../../../../core/media/picked_photo.dart';

/// The limits the backend checks on a saved place's cover photo
/// (`PUT /saved-places/:id/cover`, DAW-143, `middleware/upload.ts`), so a
/// photo it would refuse is stopped on the phone before it's sent.
abstract final class PlaceCover {
  /// 5 MB, the backend's `MAX_PHOTO_BYTES`. Bigger files get a 413.
  static const int maxBytes = 5 * 1024 * 1024;

  /// The backend's `IMAGE_MIME_TYPES`. Anything else gets a 400.
  static const Set<String> allowedTypes = {
    'image/jpeg',
    'image/png',
    'image/webp',
    'image/gif',
    'image/heic',
    'image/heif',
  };

  static const String wrongTypeMessage = 'Use a JPG, PNG, WebP, GIF or HEIC photo.';
  static const String tooBigMessage = 'This photo is too big. Choose one under 5 MB.';
  static const String unreadableMessage = "This photo couldn't be read. Try another one.";

  /// A message if [photo] can't be used as a cover, otherwise null.
  static String? validate(PickedPhoto photo) {
    if (!allowedTypes.contains(photo.mimeType.toLowerCase())) return wrongTypeMessage;
    if (photo.sizeBytes == 0) return unreadableMessage;
    if (photo.sizeBytes > maxBytes) return tooBigMessage;
    return null;
  }
}
