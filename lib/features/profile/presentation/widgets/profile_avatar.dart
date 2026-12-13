import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/networking/media_url.dart';
import '../../../../core/sky/sky_theme.dart';

/// The round profile picture used on Profile and Edit profile.
///
/// Shows, in order: [preview] (a photo just picked, from memory), then
/// [photoUrl] (the saved photo), then the [initials]. If the saved photo
/// can't load it falls back to the initials. While [progress] is not null
/// a ring around the picture fills from 0 to 1 and the photo is dimmed.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.size,
    required this.initials,
    this.photoUrl,
    this.preview,
    this.progress,
    this.initialsSize,
    this.glow = .45,
  });

  final double size;
  final String initials;
  final String? photoUrl;
  final Uint8List? preview;
  final double? progress;
  final double? initialsSize;
  final double glow;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final url = resolveMediaUrl(photoUrl);

    Widget letters() => Center(
          child: Text(initials, style: Sky.heading(size: initialsSize ?? size * .38, color: tokens.accent)),
        );

    Widget picture;
    if (preview != null) {
      picture = Image.memory(preview!, key: const ValueKey('preview'), fit: BoxFit.cover, gaplessPlayback: true);
    } else if (url != null) {
      Widget errorBuilder(BuildContext context, Object error, StackTrace? stack) => letters();
      picture = url.startsWith('assets/')
          ? Image.asset(url, key: ValueKey(url), fit: BoxFit.cover, errorBuilder: errorBuilder)
          : Image.network(
              url,
              key: ValueKey(url),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: errorBuilder,
              loadingBuilder: (context, child, loading) => loading == null ? child : letters(),
            );
    } else {
      picture = KeyedSubtree(key: ValueKey(initials), child: letters());
    }

    final uploading = progress != null;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tokens.day ? Colors.white : const Color(0xFF0B1220),
              border: Border.all(color: tokens.accent, width: 2),
              boxShadow: [
                BoxShadow(color: tokens.accent.withValues(alpha: .08), spreadRadius: 6),
                BoxShadow(color: tokens.accent.withValues(alpha: glow), blurRadius: 40),
              ],
            ),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: uploading ? .55 : 1,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(scale: Tween(begin: .9, end: 1.0).animate(a), child: child),
                ),
                child: SizedBox.expand(child: picture),
              ),
            ),
          ),
          if (uploading) ...[
            Positioned(
              left: -6,
              top: -6,
              width: size + 12,
              height: size + 12,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: progress!.clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 180),
                builder: (context, value, _) => CircularProgressIndicator(
                  value: value == 0 ? null : value,
                  strokeWidth: 3,
                  color: tokens.accent,
                  backgroundColor: tokens.accent.withValues(alpha: .15),
                ),
              ),
            ),
            Center(
              child: Semantics(
                liveRegion: true,
                label: 'Uploading photo, ${(progress! * 100).round()} percent',
                child: ExcludeSemantics(
                  child: Text(
                    '${(progress! * 100).round()}%',
                    style: Sky.body2(size: size * .16, color: tokens.fg).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
