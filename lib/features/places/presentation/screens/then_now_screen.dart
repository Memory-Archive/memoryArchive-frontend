import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/accent_title.dart';
import '../../../../core/widgets/photo_views.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/repositories/places_repository.dart';

/// Then & Now: two photos of the same spot side by side, with the date each
/// was taken (read from the photo).
///
/// Comparisons are made on the phone. Saving them needs
/// `POST /media-comparisons`, which answers 501 for now, and photos that are
/// already uploaded, which the server can't receive yet.
class ThenNowScreen extends StatefulWidget {
  const ThenNowScreen({super.key, required this.placeId});

  /// The saved place's id.
  final String placeId;

  @override
  State<ThenNowScreen> createState() => _ThenNowScreenState();
}

class _ThenNowScreenState extends State<ThenNowScreen> {
  final _picker = PhotoPicker();
  PickedPhoto? _then;
  PickedPhoto? _now;
  String? _placeName;

  @override
  void initState() {
    super.initState();
    _loadPlace();
  }

  Future<void> _loadPlace() async {
    final result = await getIt<PlacesRepository>().getSavedPlace(widget.placeId);
    if (!mounted) return;
    if (result case ApiSuccess(:final data)) setState(() => _placeName = data.name);
  }

  Future<void> _pick(bool isThen) async {
    try {
      final photo = await _picker.pickOne();
      if (photo == null || !mounted) return;
      setState(() {
        if (isThen) {
          _then = photo;
        } else {
          _now = photo;
        }
      });
    } catch (_) {
      if (mounted) showAppSnackBar(context, "Couldn't open your photos.");
    }
  }

  String _gap() {
    final a = _then?.metadata.takenAt;
    final b = _now?.metadata.takenAt;
    if (a == null || b == null) return 'Then and now.';
    final years = AppDateFormat.yearsAgo(a, b);
    if (years >= 1) return years == 1 ? 'One year apart.' : '${_spell(years)} years apart.';
    final months = (b.year - a.year) * 12 + b.month - a.month;
    return months <= 1 ? 'A few weeks apart.' : '$months months apart.';
  }

  static String _spell(int n) =>
      const ['Zero', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten'].elementAtOrNull(n) ??
      '$n';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          children: [
            const ScreenHeader(title: 'Then & Now', fallbackRoute: AppRoutes.places),
            AppGap.h16,
            Text(
              'THEN & NOW${_placeName == null ? '' : ' · ${_placeName!.toUpperCase()}'}',
              style: AppTextStyles.eyebrow(color: palette.accent),
            ),
            AppGap.h6,
            AccentTitle(before: 'Same spot. ', accent: _gap(), size: 26, color: palette.ink),
            AppGap.h20,
            Row(
              children: [
                Expanded(child: _Side(label: 'Then', photo: _then, onPick: () => _pick(true))),
                AppGap.w8,
                Expanded(child: _Side(label: 'Now', photo: _now, onPick: () => _pick(false))),
              ],
            ),
            AppGap.h20,
            const ComingSoonNote(
              message: "Comparisons aren't saved yet: the server can't store photos or comparisons so far.",
            ),
          ],
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.label, required this.photo, required this.onPick});

  final String label;
  final PickedPhoto? photo;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final taken = photo?.metadata.takenAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onPick,
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: photo == null
                ? Container(
                    color: palette.card,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined, color: palette.accent),
                        AppGap.h6,
                        Text('Choose photo', style: AppTextStyles.body(size: 13, color: palette.muted)),
                      ],
                    ),
                  )
                : LocalPhoto(photo!.bytes, label: label),
          ),
        ),
        AppGap.h8,
        Text(label, style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: palette.ink)),
        Text(
          taken == null ? (photo == null ? '' : 'No date in this photo') : AppDateFormat.shortMonthYear(taken),
          style: AppTextStyles.body(size: 12, color: palette.muted),
        ),
      ],
    );
  }
}
