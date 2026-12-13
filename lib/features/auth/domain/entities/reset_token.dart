/// Reads the reset token from what the user pastes on the Reset password
/// screen: the whole link from the email or just the token.
///
/// The email links to `<PASSWORD_RESET_URL>?token=<token>`, where the URL may
/// use a hash route (`.../#/reset-password?token=...`), so the token can be
/// in the query or inside the fragment.
abstract final class ResetToken {
  /// The token, or null when [input] has none.
  static String? parse(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;

    if (text.contains('token=')) {
      final uri = Uri.tryParse(text);
      if (uri == null) return null;
      final fromQuery = uri.queryParameters['token'];
      if (fromQuery != null && fromQuery.isNotEmpty) return fromQuery;
      final fragment = uri.fragment;
      final queryStart = fragment.indexOf('?');
      if (queryStart >= 0) {
        final fromFragment = Uri.splitQueryString(fragment.substring(queryStart + 1))['token'];
        if (fromFragment != null && fromFragment.isNotEmpty) return fromFragment;
      }
      return null;
    }

    // A bare token: URL-safe characters only, no spaces or slashes.
    return RegExp(r'^[A-Za-z0-9_\-.~%]+$').hasMatch(text) ? text : null;
  }
}
