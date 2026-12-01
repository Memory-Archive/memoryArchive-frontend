import 'package:exif/exif.dart';
import 'package:flutter/foundation.dart';

/// The date, time and GPS position saved inside a photo (EXIF), used by
/// "Date and place found in your photo. Fill in?".
///
/// Everything is read on the device; nothing is sent anywhere. Photos without
/// EXIF (screenshots, many downloads) just return empty metadata.
class PhotoMetadata {
  const PhotoMetadata({this.takenAt, this.latitude, this.longitude});

  final DateTime? takenAt;
  final double? latitude;
  final double? longitude;

  bool get hasDate => takenAt != null;
  bool get hasLocation => latitude != null && longitude != null;
  bool get isEmpty => !hasDate && !hasLocation;

  static Future<PhotoMetadata> read(Uint8List bytes) async {
    try {
      final tags = await readExifFromBytes(bytes);
      if (tags.isEmpty) return const PhotoMetadata();

      final taken = _parseDate(
        tags['EXIF DateTimeOriginal']?.printable ?? tags['Image DateTime']?.printable,
      );
      final lat = _parseCoordinate(
        tags['GPS GPSLatitude']?.printable,
        tags['GPS GPSLatitudeRef']?.printable,
      );
      final lng = _parseCoordinate(
        tags['GPS GPSLongitude']?.printable,
        tags['GPS GPSLongitudeRef']?.printable,
      );
      final validLocation = lat != null && lng != null && !(lat == 0 && lng == 0);
      return PhotoMetadata(
        takenAt: taken,
        latitude: validLocation ? lat : null,
        longitude: validLocation ? lng : null,
      );
    } catch (error) {
      if (kDebugMode) debugPrint('EXIF read failed: $error');
      return const PhotoMetadata();
    }
  }

  /// EXIF dates look like "2023:11:15 09:00:00".
  static DateTime? _parseDate(String? raw) {
    if (raw == null) return null;
    final match = RegExp(r'(\d{4}):(\d{2}):(\d{2})[ T](\d{2}):(\d{2})').firstMatch(raw);
    if (match == null) return null;
    final parts = [for (var i = 1; i <= 5; i++) int.parse(match.group(i)!)];
    if (parts[0] < 1900) return null;
    return DateTime(parts[0], parts[1], parts[2], parts[3], parts[4]);
  }

  /// GPS values are printed like "[28, 34, 1951/50]" (degrees, minutes,
  /// seconds) and a reference letter (N/S/E/W).
  static double? _parseCoordinate(String? raw, String? ref) {
    if (raw == null) return null;
    final numbers = <double>[];
    for (final part in raw.replaceAll(RegExp(r'[\[\]]'), '').split(',')) {
      final value = _fraction(part.trim());
      if (value == null) return null;
      numbers.add(value);
    }
    if (numbers.isEmpty) return null;
    var degrees = numbers[0];
    if (numbers.length > 1) degrees += numbers[1] / 60;
    if (numbers.length > 2) degrees += numbers[2] / 3600;
    final reference = (ref ?? '').trim().toUpperCase();
    if (reference == 'S' || reference == 'W') degrees = -degrees;
    return degrees;
  }

  static double? _fraction(String text) {
    if (text.isEmpty) return null;
    final slash = text.indexOf('/');
    if (slash < 0) return double.tryParse(text);
    final top = double.tryParse(text.substring(0, slash));
    final bottom = double.tryParse(text.substring(slash + 1));
    if (top == null || bottom == null || bottom == 0) return null;
    return top / bottom;
  }
}
