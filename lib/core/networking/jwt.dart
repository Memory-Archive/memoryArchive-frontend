import 'dart:convert';

/// Reads one claim from a JWT's payload without checking the signature
/// (the server does that). Returns null if the token can't be read.
///
/// Used to find which session is "this device": the access token carries
/// the session id as `sid`.
String? readJwtClaim(String? token, String claim) {
  if (token == null) return null;
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
    final json = jsonDecode(payload);
    if (json is! Map) return null;
    final value = json[claim];
    return value?.toString();
  } catch (_) {
    return null;
  }
}
