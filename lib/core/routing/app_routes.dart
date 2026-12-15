/// Every route path in the app. Navigate with these, never with string
/// literals.
abstract final class AppRoutes {
  // Logged out.
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';

  /// Opened by the link in the password reset email, with `?token=...`.
  static const String resetPassword = '/reset-password';

  /// App lock: shown by the router while the app is locked.
  static const String lock = '/lock';

  // Logged in: main tabs.
  static const String home = '/home';
  static const String timeline = '/timeline';

  /// The Timeline with its search box focused (Home's search button).
  static const String timelineSearch = '/timeline?search=1';
  static const String places = '/places';
  static const String profile = '/profile';

  // Memories. Query parameters for New memory: `draft` (continue a draft),
  // `placeId` + `placeName` ("Add a memory here").
  static const String createMemory = '/memories/new';
  static const String memoryDetails = '/memories/:memoryId';
  static const String editMemory = '/memories/:memoryId/edit';

  // Places. `:placeId` is the saved place's id (`saved_places.id`).
  static const String addPlace = '/places/new';

  /// Map of my places (the Places tab's map view).
  static const String placesMap = '/places/map';
  static const String placeDetails = '/places/:placeId';
  static const String editPlace = '/places/:placeId/edit';
  static const String thenNow = '/places/:placeId/then-now';

  // Profile and settings.
  static const String editProfile = '/profile/edit';
  static const String favourites = '/profile/favourites';
  static const String drafts = '/profile/drafts';
  static const String settings = '/settings';

  /// Set or change the app lock PIN.
  static const String appLock = '/settings/app-lock';

  /// Active sessions: sign out one device or all the others.
  static const String devices = '/settings/devices';

  /// Routes a logged-out user may see.
  static const Set<String> loggedOutRoutes = {onboarding, login, register, forgotPassword};

  /// Routes anyone may see, logged in or not (a reset link can be opened
  /// on a device where someone is logged in).
  static const Set<String> publicRoutes = {resetPassword};

  static String memoryDetailsPath(String id) => '/memories/$id';
  static String editMemoryPath(String id) => '/memories/$id/edit';
  static String continueDraftPath(String draftId) =>
      Uri(path: createMemory, queryParameters: {'draft': draftId}).toString();
  static String createMemoryAtPlacePath(String placeId, String placeName) =>
      Uri(path: createMemory, queryParameters: {'placeId': placeId, 'placeName': placeName}).toString();
  static String placeDetailsPath(String id) => '/places/$id';
  static String editPlacePath(String id) => '/places/$id/edit';
  static String thenNowPath(String placeId) => '/places/$placeId/then-now';
}
