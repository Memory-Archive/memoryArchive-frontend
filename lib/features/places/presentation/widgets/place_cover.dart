import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/media_url.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../cubit/place_cover_cubit.dart';

/// Whether "Take a photo" can open a camera. Phones can; so can a phone's
/// browser (the file input's `capture`). A computer's browser has no camera
/// option and would only show the same file chooser, so it isn't offered.
bool get coverCameraAvailable =>
    !kIsWeb || defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

/// Gallery or camera, then the preview, then the upload (DAW-144).
/// Cancelling the picker or the preview changes nothing. Without a camera
/// ([cameraAvailable] false) it goes straight to the photos.
Future<void> changePlaceCover(BuildContext context, {bool? cameraAvailable}) async {
  final cubit = context.read<PlaceCoverCubit>();
  if (cubit.isBusy) return;
  final fromCamera = (cameraAvailable ?? coverCameraAvailable) ? await _chooseSource(context) : false;
  if (fromCamera == null || !context.mounted) return;
  await cubit.pick(fromCamera: fromCamera);
  if (!context.mounted || !cubit.state.isPreview) return;
  final confirmed = await _confirmPreview(context, cubit.state.photo!.bytes);
  if (confirmed == true) {
    await cubit.confirm();
  } else {
    cubit.cancelPreview();
  }
}

Color _sheetColor(SkyTokens tokens) => tokens.day ? Colors.white : const Color(0xF20D161E);

const _sheetShape = RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22)));

/// True for the camera, false for the gallery, null if dismissed.
Future<bool?> _chooseSource(BuildContext context) {
  final tokens = SkyTokens.of(context);
  return showModalBottomSheet<bool>(
    context: context,
    backgroundColor: _sheetColor(tokens),
    shape: _sheetShape,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassRow(title: '◫  Choose from your photos', onTap: () => Navigator.of(sheet).pop(false)),
            const SizedBox(height: 8),
            GlassRow(title: '◉  Take a photo', onTap: () => Navigator.of(sheet).pop(true)),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}

/// The picked photo with "Upload cover" and "Cancel". True to upload.
Future<bool?> _confirmPreview(BuildContext context, Uint8List bytes) {
  final tokens = SkyTokens.of(context);
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _sheetColor(tokens),
    shape: _sheetShape,
    builder: (sheet) => CoverPreviewSheet(
      bytes: bytes,
      onCancel: () => Navigator.of(sheet).pop(false),
      onUpload: () => Navigator.of(sheet).pop(true),
    ),
  );
}

class CoverPreviewSheet extends StatelessWidget {
  const CoverPreviewSheet({super.key, required this.bytes, required this.onCancel, required this.onUpload});

  final Uint8List bytes;
  final VoidCallback onCancel;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final maxPhotoHeight = MediaQuery.sizeOf(context).height * .5;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('New cover', style: Sky.heading(size: 28, color: tokens.fg)),
            const SizedBox(height: 6),
            Text('It shows on this place and in your places list.', style: Sky.body2(size: 14, color: tokens.muted)),
            const SizedBox(height: 14),
            // Photos have square corners, as in the designs.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxPhotoHeight),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Semantics(
                  image: true,
                  label: 'Preview of the new cover photo',
                  child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: GhostButton(label: 'Cancel', expand: true, onPressed: onCancel)),
                const SizedBox(width: 10),
                Expanded(child: SkyButton(label: 'Upload cover', height: 48, onPressed: onUpload)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The cover photo on Place details. Tap it to add or change the cover.
///
/// Shows, in order: the photo being uploaded (dimmed, with progress), the
/// saved [coverUrl], or an empty "+ Cover" box. A cover that can't load
/// falls back to the empty box, never a broken image.
class PlaceCoverTile extends StatelessWidget {
  const PlaceCoverTile({super.key, required this.coverUrl, this.size = 84});

  final String? coverUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocBuilder<PlaceCoverCubit, PlaceCoverState>(
      builder: (context, cover) {
        final url = resolveMediaUrl(coverUrl);
        final uploading = cover.isUploading;
        final hasCover = url != null;

        Widget empty() => Container(
              key: const ValueKey('cover-empty'),
              color: tokens.card,
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('+', style: Sky.body2(size: 22, color: tokens.accent, height: 1)),
                  const SizedBox(height: 4),
                  Text('COVER', style: Sky.label(color: tokens.muted, size: 10).copyWith(letterSpacing: 10 * .16)),
                ],
              ),
            );

        // The photo just uploaded, while its URL loads.
        final local = cover.status == CoverUploadStatus.success ? cover.photo?.bytes : null;

        Widget picture;
        if (uploading && cover.photo != null) {
          picture = Opacity(
            opacity: .55,
            child: Image.memory(cover.photo!.bytes, key: const ValueKey('cover-uploading'), fit: BoxFit.cover, gaplessPlayback: true),
          );
        } else if (url != null) {
          Widget fallback() => local != null ? Image.memory(local, fit: BoxFit.cover, gaplessPlayback: true) : empty();
          picture = url.startsWith('assets/')
              ? Image.asset(url, key: ValueKey(url), fit: BoxFit.cover, errorBuilder: (_, _, _) => empty())
              : Image.network(
                  url,
                  key: ValueKey(url),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => empty(),
                  loadingBuilder: (context, child, loading) => loading == null ? child : fallback(),
                );
        } else {
          picture = empty();
        }

        final label = hasCover ? 'Change cover photo' : 'Add a cover photo';
        return Semantics(
          button: true,
          enabled: !uploading,
          label: uploading ? 'Uploading cover photo, ${(cover.progress * 100).round()} percent' : label,
          excludeSemantics: true,
          child: Tooltip(
            message: label,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: uploading ? null : () => changePlaceCover(context),
              child: Container(
                width: size,
                height: size,
                // Square corners: photos have no rounding in the designs.
                decoration: BoxDecoration(
                  border: Border.all(color: hasCover || uploading ? tokens.accent.withValues(alpha: .7) : tokens.cardBorder, width: 1.5),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    picture,
                    if (uploading) ...[
                      Center(
                        child: Text('${(cover.progress * 100).round()}%',
                            style: Sky.body2(size: 15, weight: FontWeight.w700, color: Colors.white)),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(
                          key: const ValueKey('cover-progress'),
                          value: cover.progress == 0 ? null : cover.progress,
                          minHeight: 3,
                          color: tokens.accent,
                          backgroundColor: tokens.accent.withValues(alpha: .2),
                        ),
                      ),
                    ] else if (hasCover)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          color: const Color(0x99060914),
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text('CHANGE',
                              textAlign: TextAlign.center,
                              style: Sky.label(color: Colors.white, size: 9).copyWith(letterSpacing: 9 * .16)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Under the header: upload progress, or the error with "Try again".
/// Shows a toast when the new cover is saved.
class PlaceCoverStatus extends StatelessWidget {
  const PlaceCoverStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocConsumer<PlaceCoverCubit, PlaceCoverState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, state) {
        if (state.status == CoverUploadStatus.success) showSkyToast(context, 'Cover photo updated.');
      },
      builder: (context, state) {
        final cubit = context.read<PlaceCoverCubit>();
        final error = state.error;
        final Widget child;
        if (state.isUploading) {
          child = Text(
            'Uploading cover… ${(state.progress * 100).round()}%',
            style: Sky.body2(size: 13, color: tokens.muted),
          );
        } else if (state.isFailure && error != null) {
          child = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              error.isNotImplemented
                  ? SkyComingSoon(message: error.message)
                  : SkyErrorNote(error.message),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (cubit.isRetryable) ...[
                    // After a "busy" answer the server says how long to wait.
                    state.waitingToRetry
                        ? Opacity(opacity: .5, child: SkyLink(label: 'Try again in a moment', onTap: null))
                        : SkyLink(label: 'Try again', weight: FontWeight.w700, onTap: cubit.retry),
                    const SizedBox(width: 18),
                  ],
                  SkyLink(label: 'Dismiss', onTap: cubit.clearError),
                ],
              ),
            ],
          );
        } else {
          child = const SizedBox.shrink();
        }
        // Full width, so only the height animates as the note opens.
        return SizedBox(
          width: double.infinity,
          child: AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.only(top: state.isUploading || (state.isFailure && error != null) ? 10 : 0),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
