import '../constants/env.dart';

/// Turns a photo address from the backend into one the app can load.
///
/// The backend may return a full URL (`https://...`) or a path on its own
/// server (`/uploads/users/abc.jpg`); a path gets [Env.apiBaseUrl] in front.
/// Asset paths (`assets/...`, used by the mock data) are left as they are.
String? resolveMediaUrl(String? raw) {
  final url = raw?.trim();
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('http://') || url.startsWith('https://') || url.startsWith('assets/')) return url;
  return '${Env.apiBaseUrl}${url.startsWith('/') ? '' : '/'}$url';
}
