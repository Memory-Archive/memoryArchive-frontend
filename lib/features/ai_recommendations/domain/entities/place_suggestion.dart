/// A place the AI suggests the user might like ("Suggested for you").
class PlaceSuggestion {
  const PlaceSuggestion({
    required this.id,
    required this.name,
    required this.reason,
    this.area,
    this.placeId,
    this.provider,
    this.providerPlaceId,
    this.latitude,
    this.longitude,
  });

  /// Stable key for the card (the provider's id when there is one).
  final String id;
  final String name;

  /// The neighbourhood or city, shown under the name.
  final String? area;

  /// One line on why it's suggested.
  final String reason;

  /// `places.id` when the place already exists on the server.
  final String? placeId;
  final String? provider;
  final String? providerPlaceId;
  final double? latitude;
  final double? longitude;

  /// What `POST .../feedback` sends as `providerPlaceId`.
  String get feedbackId => providerPlaceId ?? placeId ?? id;
}
