import 'package:flutter/material.dart';

import '../../../../core/sky/sky_theme.dart';
import '../../../../core/validation/validators.dart';

/// 0 to 4. Length counts most: long passphrases are encouraged.
int passwordStrength(String password) {
  var score = 0;
  if (password.length >= AuthRules.passwordMin) score++;
  if (password.length >= 12) score++;
  if (RegExp(r'[0-9]').hasMatch(password) || RegExp(r'[^A-Za-z0-9 ]').hasMatch(password)) score++;
  if (RegExp(r'\s').hasMatch(password) || RegExp(r'[A-Z]').hasMatch(password)) score++;
  if (password.length < AuthRules.passwordMin || password.length > AuthRules.passwordMax) {
    score = score > 1 ? 1 : score;
  }
  return score;
}

/// The design's four glowing bars with a word: Faint, Getting there,
/// Bright, Blazing.
class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({super.key, required this.password});

  final String password;

  static const List<String> _labels = ['Too short', 'Faint', 'Getting there', 'Bright', 'Blazing'];

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final score = password.isEmpty ? 0 : passwordStrength(password);
    return Row(
      children: [
        for (var i = 0; i < 4; i++) ...[
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 4,
              decoration: BoxDecoration(
                color: i < score ? tokens.accent : tokens.fg.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(4),
                boxShadow: i < score && !tokens.day ? const [BoxShadow(color: Sky.glow, blurRadius: 10)] : null,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        SizedBox(
          width: 92,
          child: Semantics(
            liveRegion: true,
            label: password.isEmpty ? null : 'Password strength: ${_labels[score]}',
            child: Text(
              password.isEmpty ? '' : _labels[score],
              textAlign: TextAlign.right,
              style: Sky.body2(size: 12, color: tokens.muted),
            ),
          ),
        ),
      ],
    );
  }
}
