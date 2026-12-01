import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/helpers/date_format.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/widgets/photo_views.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../places/presentation/widgets/place_picker_sheet.dart';
import '../../domain/entities/memory.dart';
import '../cubit/memory_form_cubit.dart';

/// The New memory / Edit memory screen, photo first:
/// cover photo edge to edge, thumbnails, "found in your photo", a large
/// title without a box, date and place rows, and an open note.
class MemoryFormView extends StatefulWidget {
  const MemoryFormView({super.key, this.onDelete});

  /// Edit memory only: shows "Delete memory" at the bottom.
  final Future<void> Function()? onDelete;

  @override
  State<MemoryFormView> createState() => _MemoryFormViewState();
}

class _MemoryFormViewState extends State<MemoryFormView> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  bool _filled = false;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Puts loaded values (Edit memory, or a reopened draft) into the text
  /// fields once.
  void _fillControllers(MemoryFormState state) {
    if (_filled || state.status == MemoryFormStatus.loading) return;
    _filled = true;
    // Only when different, so the cursor doesn't jump while typing.
    if (_title.text != state.title) _title.text = state.title;
    if (_note.text != state.description) _note.text = state.description;
  }

  Future<void> _cancel(BuildContext context) async {
    final cubit = context.read<MemoryFormCubit>();
    final kept = await cubit.keepDraftOnCancel();
    if (!context.mounted) return;
    if (kept) showAppSnackBar(context, 'Saved to Drafts.');
    context.canPop() ? context.pop() : context.go(AppRoutes.home);
  }

  void _onState(BuildContext context, MemoryFormState state) {
    _fillControllers(state);
    if (state.message != null) showAppSnackBar(context, state.message!);
    if (state.status == MemoryFormStatus.saved && state.savedMemoryId != null) {
      if (state.photosNotUploaded) {
        showAppSnackBar(context, "Memory saved. Photos aren't uploaded yet: the server can't receive photo files yet.");
      }
      final cubit = context.read<MemoryFormCubit>();
      if (cubit.isEditing) {
        context.pop(true);
      } else {
        context.pushReplacement(AppRoutes.memoryDetailsPath(state.savedMemoryId!));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MemoryFormCubit, MemoryFormState>(
      listenWhen: (previous, current) =>
          current.message != null ||
          previous.status != current.status ||
          // A reopened draft arrives with its saved time.
          (previous.draftSavedAt == null && current.draftSavedAt != null),
      listener: _onState,
      builder: (context, state) {
        final cubit = context.read<MemoryFormCubit>();
        final palette = context.palette;

        if (state.status == MemoryFormStatus.loading) {
          return const Scaffold(body: AppLoader());
        }
        if (state.status == MemoryFormStatus.loadFailed) {
          return Scaffold(
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const ScreenHeader(title: 'Edit memory'),
                    AppGap.h20,
                    ErrorState(message: state.error?.message ?? '', onRetry: cubit.start),
                  ],
                ),
              ),
            ),
          );
        }

        final subtitle = cubit.isEditing
            ? null
            : state.draftSavedAt == null
                ? 'Nothing saved yet'
                : 'Draft saved · ${AppDateFormat.time(state.draftSavedAt!.hour, state.draftSavedAt!.minute)}';

        // Leaving with the back gesture is fine: the draft is saved as the
        // user types (and once more when the screen closes).
        return Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: FormHeader(
                      title: cubit.isEditing ? 'Edit memory' : 'New memory',
                      subtitle: subtitle,
                      saving: state.isSaving,
                      onCancel: () => _cancel(context),
                      onSave: state.canSave ? cubit.save : null,
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 32),
                      children: [
                        if (state.allPhotoCount == 0)
                          _AddPhotosBox(onTap: () => _choosePhotoSource(context))
                        else ...[
                          _CoverPhoto(state: state),
                          _Thumbnails(state: state, onAdd: () => _choosePhotoSource(context)),
                        ],
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (state.suggestion == PhotoSuggestion.ask) ...[
                                _SuggestionBar(
                                  onUse: cubit.useSuggestion,
                                  onDismiss: cubit.dismissSuggestion,
                                ),
                                AppGap.h8,
                              ],
                              TextField(
                                controller: _title,
                                onChanged: cubit.titleChanged,
                                maxLength: MemoryInput.titleMax,
                                textCapitalization: TextCapitalization.sentences,
                                style: AppTextStyles.display(size: 26, color: palette.ink),
                                decoration: InputDecoration(
                                  hintText: 'Give it a name',
                                  hintStyle: AppTextStyles.display(size: 26, color: AppColors.hint),
                                  filled: false,
                                  counterText: '',
                                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                  border: UnderlineInputBorder(borderSide: BorderSide(color: palette.line)),
                                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: palette.line)),
                                  focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: palette.accent, width: 2)),
                                  errorText: state.error?.messageFor('title'),
                                ),
                              ),
                              _DetailRow(
                                icon: Icons.calendar_today_outlined,
                                text: state.memoryDate == null
                                    ? 'Add date'
                                    : [
                                        AppDateFormat.shortDate(state.memoryDate!),
                                        if (state.memoryTime != null) state.memoryTime!,
                                      ].join(' · '),
                                placeholder: state.memoryDate == null,
                                error: state.error?.messageFor('memoryDate'),
                                onTap: () => _pickDateTime(context, state),
                              ),
                              _DetailRow(
                                icon: Icons.location_on_outlined,
                                text: state.place?.name ?? 'Choose a place',
                                subtitle: state.place?.subtitle ?? (state.place == null ? 'From your places or search' : null),
                                placeholder: state.place == null,
                                onTap: () async {
                                  final place = await showPlacePicker(context);
                                  if (place != null) cubit.placeChanged(ChosenPlace.fromPlace(place));
                                },
                                onClear: state.place == null ? null : () => cubit.placeChanged(null),
                              ),
                              AppGap.h10,
                              TextField(
                                controller: _note,
                                onChanged: cubit.descriptionChanged,
                                minLines: 3,
                                maxLines: null,
                                maxLength: MemoryInput.descriptionMax,
                                textCapitalization: TextCapitalization.sentences,
                                style: AppTextStyles.body(size: 16, height: 1.5, color: palette.ink),
                                decoration: const InputDecoration(
                                  hintText: 'Write what you remember…',
                                  filled: false,
                                  counterText: '',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                              if (state.error != null && state.error!.fieldErrors.isEmpty && !state.error!.isNotImplemented) ...[
                                AppGap.h12,
                                FormErrorBanner(message: state.error!.message),
                              ],
                              if (widget.onDelete != null) ...[
                                AppGap.h24,
                                TextButton(
                                  onPressed: state.isSaving ? null : widget.onDelete,
                                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                                  child: const Text('Delete memory'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        );
      },
    );
  }

  Future<void> _choosePhotoSource(BuildContext context) async {
    final cubit = context.read<MemoryFormCubit>();
    if (!cubit.state.canAddPhotos) {
      showAppSnackBar(context, 'A memory can have up to ${MemoryFormState.maxPhotos} photos.');
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from your photos'),
              onTap: () => Navigator.of(context).pop('gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(context).pop('camera'),
            ),
          ],
        ),
      ),
    );
    if (choice == 'gallery') await cubit.addFromGallery();
    if (choice == 'camera') await cubit.takePhoto();
  }

  Future<void> _pickDateTime(BuildContext context, MemoryFormState state) async {
    final cubit = context.read<MemoryFormCubit>();
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: state.memoryDate ?? now,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'When did it happen?',
    );
    if (date == null || !context.mounted) return;
    cubit.dateChanged(date);

    final current = state.memoryTime;
    final time = await showTimePicker(
      context: context,
      helpText: 'Time (optional)',
      cancelText: 'Skip',
      initialTime: current == null
          ? TimeOfDay.fromDateTime(now)
          : TimeOfDay(hour: int.parse(current.substring(0, 2)), minute: int.parse(current.substring(3, 5))),
    );
    if (time != null) cubit.timeChanged(time.hour, time.minute);
  }
}

/// Big dashed box shown before any photo is added.
class _AddPhotosBox extends StatelessWidget {
  const _AddPhotosBox({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: palette.card,
        child: InkWell(
          onTap: onTap,
          child: CustomPaint(
            painter: _DashedBorderPainter(color: AppColors.hint),
            child: SizedBox(
              height: 250,
              width: double.infinity,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(color: palette.accentSoft, shape: BoxShape.circle),
                    child: Icon(Icons.photo_camera_outlined, color: palette.accent, size: 30),
                  ),
                  AppGap.h10,
                  Text('Add photos', style: AppTextStyles.body(size: 16, weight: FontWeight.w700, color: palette.ink)),
                  AppGap.h4,
                  Text(
                    'Up to ${MemoryFormState.maxPhotos}. The first one becomes the cover.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(size: 13, color: palette.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The cover photo, edge to edge, with a COVER tag.
class _CoverPhoto extends StatelessWidget {
  const _CoverPhoto({required this.state});

  final MemoryFormState state;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 250,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _PhotoAt(state: state, index: state.coverIndex < state.allPhotoCount ? state.coverIndex : 0),
          Positioned(
            left: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              color: AppColors.card,
              child: Text('COVER', style: AppTextStyles.body(size: 11, weight: FontWeight.w700, color: AppColors.greenDark)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small square thumbnails; tap one to make it the cover or remove it.
class _Thumbnails extends StatelessWidget {
  const _Thumbnails({required this.state, required this.onAdd});

  final MemoryFormState state;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final cubit = context.read<MemoryFormCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 62,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: state.allPhotoCount + (state.canAddPhotos ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  if (index == state.allPhotoCount) {
                    return InkWell(
                      onTap: onAdd,
                      child: CustomPaint(
                        painter: _DashedBorderPainter(color: AppColors.hint),
                        child: SizedBox(width: 56, height: 56, child: Icon(Icons.add, color: palette.ink)),
                      ),
                    );
                  }
                  final isCover = index == state.coverIndex;
                  return Padding(
                    padding: const EdgeInsets.all(3),
                    child: InkWell(
                      onTap: () => _photoOptions(context, cubit, index, isCover),
                      child: Container(
                        decoration: isCover
                            ? BoxDecoration(border: Border.all(color: palette.accent, width: 2))
                            : null,
                        padding: isCover ? const EdgeInsets.all(2) : EdgeInsets.zero,
                        child: SizedBox(width: 52, height: 52, child: _PhotoAt(state: state, index: index)),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          AppGap.w8,
          Text(
            '${state.allPhotoCount} of ${MemoryFormState.maxPhotos}',
            style: AppTextStyles.body(size: 12, color: palette.muted),
          ),
        ],
      ),
    );
  }

  Future<void> _photoOptions(BuildContext context, MemoryFormCubit cubit, int index, bool isCover) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isCover)
              ListTile(
                leading: const Icon(Icons.star_outline),
                title: const Text('Make it the cover'),
                onTap: () => Navigator.of(context).pop('cover'),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.error),
              title: const Text('Remove photo'),
              onTap: () => Navigator.of(context).pop('remove'),
            ),
          ],
        ),
      ),
    );
    if (choice == 'cover') cubit.setCover(index);
    if (choice == 'remove') cubit.removePhoto(index);
  }
}

/// Shows photo [index]: existing (server) photos first, then new ones.
class _PhotoAt extends StatelessWidget {
  const _PhotoAt({required this.state, required this.index});

  final MemoryFormState state;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (index < state.existingPhotos.length) {
      return AppImage(state.existingPhotos[index]);
    }
    final photo = state.photos[index - state.existingPhotos.length];
    return LocalPhoto(photo.bytes, label: photo.name);
  }
}

/// "Date and place found in your photo." with Fill in and ×.
class _SuggestionBar extends StatelessWidget {
  const _SuggestionBar({required this.onUse, required this.onDismiss});

  final VoidCallback onUse;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome_outlined, color: AppColors.greenDark, size: 20),
          AppGap.w10,
          Expanded(
            child: Text(
              'Date and place found in your photo.',
              style: AppTextStyles.body(size: 13, color: AppColors.greenDark),
            ),
          ),
          FilledButton(
            onPressed: onUse,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.greenDark,
              foregroundColor: AppColors.card,
              minimumSize: const Size(0, 36),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: const Text('Fill in'),
          ),
          IconButton(
            tooltip: 'Not now',
            onPressed: onDismiss,
            icon: const Icon(Icons.close, color: AppColors.greenDark, size: 20),
          ),
        ],
      ),
    );
  }
}

/// A row with an icon, a value and an arrow (Date, Place).
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.text,
    required this.onTap,
    this.subtitle,
    this.placeholder = false,
    this.error,
    this.onClear,
  });

  final IconData icon;
  final String text;
  final String? subtitle;
  final bool placeholder;
  final String? error;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: palette.line))),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: palette.accent, size: 20),
            AppGap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text,
                    style: AppTextStyles.body(
                      size: 15,
                      weight: placeholder ? FontWeight.w400 : FontWeight.w700,
                      color: placeholder ? AppColors.hint : palette.ink,
                    ),
                  ),
                  if (subtitle != null)
                    Text(subtitle!, style: AppTextStyles.body(size: 12, color: palette.muted)),
                  if (error != null)
                    Text(error!, style: AppTextStyles.body(size: 12, color: AppColors.error)),
                ],
              ),
            ),
            if (onClear != null)
              IconButton(
                tooltip: 'Remove place',
                onPressed: onClear,
                icon: Icon(Icons.close, size: 18, color: palette.muted),
              )
            else
              Icon(Icons.chevron_right, color: palette.muted),
          ],
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    const dash = 6.0;
    const gap = 4.0;
    void line(Offset start, Offset end) {
      final length = (end - start).distance;
      final direction = (end - start) / length;
      var drawn = 0.0;
      while (drawn < length) {
        final next = (drawn + dash).clamp(0, length).toDouble();
        canvas.drawLine(start + direction * drawn, start + direction * next, paint);
        drawn = next + gap;
      }
    }

    line(Offset.zero, Offset(size.width, 0));
    line(Offset(size.width, 0), Offset(size.width, size.height));
    line(Offset(size.width, size.height), Offset(0, size.height));
    line(Offset(0, size.height), Offset.zero);
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => oldDelegate.color != color;
}
