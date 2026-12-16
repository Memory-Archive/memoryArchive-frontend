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
    this.coverUrl,
  });

  final String id;
  final Place place;
  final PlaceStatus status;
  final String? notes;
  final DateTime? targetDate;
  final bool isFavourite;
  final DateTime? createdAt;

  /// The cover photo uploaded with `PUT /saved-places/:id/cover` (DAW-143):
  /// a public HTTPS URL, or null when the place has no cover. Only the
  /// owner's own saved places are ever returned, so it's always theirs.
  final String? coverUrl;

  String get name => place.name;

  bool get hasCover => coverUrl != null && coverUrl!.trim().isNotEmpty;

  SavedPlace copyWith({PlaceStatus? status, String? notes, bool? isFavourite, String? coverUrl}) => SavedPlace(
        id: id,
        place: place,
        status: status ?? this.status,
        notes: notes ?? this.notes,
        targetDate: targetDate,
        isFavourite: isFavourite ?? this.isFavourite,
        createdAt: createdAt,
        coverUrl: coverUrl ?? this.coverUrl,
      );
}

/// Body of `POST /places` (find-or-create):
/// `{ name, address?, latitude, longitude, provider?, providerPlaceId? }`.
/// With a `providerPlaceId` the backend returns the existing place for that
/// id; without one it always creates a new row.
class PlaceInput {
  const PlaceInput({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.address,
    this.provider,
    this.providerPlaceId,
  });

  final String name;
  final String? address;
  final double latitude;
  final double longitude;
  final String? provider;
  final String? providerPlaceId;

  Map<String, dynamic> toJson() {
    String? clean(String? text) {
      final value = text?.trim();
      return (value == null || value.isEmpty) ? null : value;
    }

    return {
      'name': name.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'address': ?clean(address),
      'provider': ?clean(provider),
      'providerPlaceId': ?clean(providerPlaceId),
    };
  }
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
    this.provider,
    this.providerPlaceId,
    this.placeId,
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

  /// Set when the place was found on the map (`osm` + the OpenStreetMap id),
  /// so the backend reuses the place if someone already added it.
  final String? provider;
  final String? providerPlaceId;

  /// A place already in our database (`places.id`): saved to the list
  /// as it is, without `POST /places`.
  final String? placeId;
}
