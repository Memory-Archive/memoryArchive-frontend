/// Paths of the Express backend, relative to [Env.apiBaseUrl].
///
/// Routes start at `/` with no `/api` prefix. Checked against the backend's
/// `main` branch (merge of PR #8, `api/user`). "Working" means the handler is
/// built; "501" means the route exists but answers 501 Not Implemented, and
/// the app shows a "coming soon" state for it.
abstract final class ApiEndpoints {
  // Auth.
  static const String signup = '/auth/signup'; // working
  static const String login = '/auth/login'; // working
  static const String refresh = '/auth/refresh'; // working
  static const String logout = '/auth/logout'; // working
  // Password reset: 501 on main, built in backend PR #14.
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';

  /// Requests under this prefix never carry the access token and never
  /// trigger an automatic token refresh.
  static const String authPrefix = '/auth/';

  // Users.
  static const String me = '/users/me'; // GET, PATCH: working
  static const String myPassword = '/users/me/password'; // PATCH: working
  // Profile photo (DAW-69, not on the backend yet). PUT multipart/form-data,
  // one file in the field `photo` (JPG, PNG or WebP, up to 5 MB).
  // Answers `{ message, data: { user } }` with `user.photoUrl` set.
  static const String myPhoto = '/users/me/photo';
  static const String profilePhotoField = 'photo';
  // Sessions (DAW-36): 501 on main. GET lists active sessions; DELETE
  // /users/me/sessions/:id signs one out. "Sign out all other devices" calls
  // the DELETE once for each other session.
  static const String mySessions = '/users/me/sessions';
  static String mySession(String id) => '/users/me/sessions/$id';

  // Memories. All 501 on main; `GET /memories` is built on the
  // `api/memories` branch. Query: page, limit (1–100), from, to, placeId,
  // tagId, q, sort (newest | oldest).
  static const String memories = '/memories';
  static String memory(String id) => '/memories/$id';

  /// Memories from this month and day in earlier years (`?date=YYYY-MM-DD`,
  /// the phone's local today). Response: `{ date, items }`.
  static const String memoriesOnThisDay = '/memories/on-this-day';

  /// Semantic search through the AI service (DAW-88): `?q=` (1-500 chars),
  /// optional `from` / `to` (`YYYY-MM-DD`), `limit` (1-50). Answers
  /// `{ items: [memory + score] }`, best match first; 503 when the AI
  /// service can't answer. Limited to 30 requests a minute.
  static const String memoriesSearch = '/memories/search';
  // POST stars the memory, DELETE unstars it (owner only).
  static String memoryFavourite(String id) => '/memories/$id/favourite';
  // POST multipart/form-data: 1-10 images in the repeated `photo` field, plus
  // `isCover=true` to make the first one the cover. JPG, PNG, WebP or HEIC, up to 5 MB each.
  static String memoryMedia(String id) => '/memories/$id/media';
  // One photo: DELETE removes it, PUT .../cover makes it the memory's cover.
  static String media(String id) => '/media/$id';
  static String mediaCover(String id) => '/media/$id/cover';

  // Places (shared, found or created by everyone).
  static const String places = '/places'; // GET search, POST find-or-create: working
  static String place(String id) => '/places/$id'; // GET: working

  /// Add place: search by name (`saved` + `external`) and what's at the pin.
  /// On the backend's `feature/place-search` branch until it's merged; the
  /// app falls back to Photon directly while they're missing.
  static const String placesLookup = '/places/lookup';
  static const String placesReverse = '/places/reverse';

  // The user's own list of places (status planned | visited, notes,
  // isFavourite, coverUrl). Working on backend main; only the owner's own
  // saved places are ever returned (anyone else's id is a 404).
  static const String savedPlaces = '/saved-places';
  static String savedPlace(String id) => '/saved-places/$id';
  // PUT multipart/form-data with one image in the `cover` field (DAW-143):
  // JPG, PNG, WebP, GIF or HEIC, up to 5 MB. Replaces any earlier cover.
  static String savedPlaceCover(String id) => '/saved-places/$id/cover';
  static const String savedPlaceCoverField = 'cover'; // DELETE the same path removes it

  // Then & Now comparisons. 501.
  static const String mediaComparisons = '/media-comparisons';

  // Place picks from the AI service (DAW-88). GET answers
  // `{ items: [{ place, reason, score, distanceKm? }] }`, best first
  // (query: lat + lng together, radiusKm, limit 1-50); 503 when the AI
  // service is down. POST /feedback takes `{ providerPlaceId, rating }`.
  static const String recommendations = '/recommendations';
  static const String recommendationsFeedback = '/recommendations/feedback';
}
