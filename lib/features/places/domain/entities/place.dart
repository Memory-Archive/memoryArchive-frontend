/// A real-world place. Places are shared by everyone (`/places`); the user's
/// own list is [SavedPlace].
class Place {
  const Place({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.address,
  });

  final String id;
  final String name;
  final String? address;
  final double latitude;
  final double longitude;

  /// "28.5722° N, 34.5372° E"
  String get coordinatesLabel {
    String part(double value, String positive, String negative) =>
        '${value.abs().toStringAsFixed(4)}° ${value >= 0 ? positive : negative}';
    return '${part(latitude, 'N', 'S')}, ${part(longitude, 'E', 'W')}';
  }
}

/// The two statuses the backend allows (`saved_places.status`).
enum PlaceStatus {
  visited('visited', 'Visited'),
  planned('planned', 'Want to visit');

  const PlaceStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static PlaceStatus fromApi(String? value) => value == 'visited' ? visited : planned;
}

/// A place in the user's own list (`/saved-places`).
class SavedPlace {
  const SavedPlace({
    required this.id,
    required this.place,
    required this.status,
    this.notes,
    this.targetDate,
    this.isFavourite = false,
    this.createdAt,
  });

  final String id;
  final Place place;
  final PlaceStatus status;
  final String? notes;
  final DateTime? targetDate;
  final bool isFavourite;
  final DateTime? createdAt;

  String get name => place.name;

  SavedPlace copyWith({PlaceStatus? status, String? notes, bool? isFavourite}) => SavedPlace(
        id: id,
        place: place,
        status: status ?? this.status,
        notes: notes ?? this.notes,
        targetDate: targetDate,
        isFavourite: isFavourite ?? this.isFavourite,
        createdAt: createdAt,
      );
}

/// What the Add place form sends.
class NewPlaceInput {
  const NewPlaceInput({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.status,
    this.address,
    this.notes,
  });

  static const int nameMax = 200;
  static const int addressMax = 500;
  static const int notesMax = 2000;

  final String name;
  final String? address;
  final double latitude;
  final double longitude;
  final PlaceStatus status;
  final String? notes;
}
