import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/validation/validators.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';
import '../cubit/place_form_cubit.dart';

/// Add place ([placeId] null) or Edit place.
///
/// With [forMemory] (opened from New memory) it only creates the place
/// (`POST /places`) and pops with the created [Place].
class PlaceFormScreen extends StatelessWidget {
  const PlaceFormScreen({super.key, this.placeId, this.forMemory = false});

  /// The saved place's id when editing.
  final String? placeId;
  final bool forMemory;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          PlaceFormCubit(getIt<PlacesRepository>(), savedPlaceId: placeId, forMemory: forMemory)..start(),
      child: const _PlaceFormView(),
    );
  }
}

class _PlaceFormView extends StatefulWidget {
  const _PlaceFormView();

  @override
  State<_PlaceFormView> createState() => _PlaceFormViewState();
}

class _PlaceFormViewState extends State<_PlaceFormView> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  bool _filled = false;

  @override
  void dispose() {
    for (final c in [_name, _address, _notes, _lat, _lng]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onState(BuildContext context, PlaceFormState state) {
    if (!_filled && state.existing != null) {
      _filled = true;
      _name.text = state.existing!.name;
      _address.text = state.existing!.place.address ?? '';
      _notes.text = state.existing!.notes ?? '';
    }
    // Keep the coordinate boxes in step with "Use current".
    if (state.hasLocation) {
      final lat = state.latitude!.toStringAsFixed(6);
      final lng = state.longitude!.toStringAsFixed(6);
      if (double.tryParse(_lat.text) != state.latitude) _lat.text = lat;
      if (double.tryParse(_lng.text) != state.longitude) _lng.text = lng;
    }
    if (state.message != null) showAppSnackBar(context, state.message!);
    if (state.status == PlaceFormStatus.saved) {
      if (context.read<PlaceFormCubit>().forMemory) {
        if (context.canPop()) context.pop<Place>(state.createdPlace);
      } else if (context.canPop()) {
        context.pop(true);
      } else {
        context.go(AppRoutes.places);
      }
    }
  }

  void _coordinatesTyped(PlaceFormCubit cubit) {
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    if (lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180) cubit.setLocation(lat, lng);
  }

  Future<void> _save(PlaceFormCubit cubit) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _coordinatesTyped(cubit);
    await cubit.save(name: _name.text, address: _address.text, notes: _notes.text);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PlaceFormCubit, PlaceFormState>(
      listener: _onState,
      builder: (context, state) {
        final cubit = context.read<PlaceFormCubit>();
        final palette = context.palette;
        if (state.status == PlaceFormStatus.loading) return const Scaffold(body: AppLoader());
        if (state.status == PlaceFormStatus.loadFailed) {
          return Scaffold(
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(children: [
                  const ScreenHeader(title: 'Edit place', fallbackRoute: AppRoutes.places),
                  AppGap.h20,
                  ErrorState(message: state.error?.message ?? '', onRetry: cubit.start),
                ]),
              ),
            ),
          );
        }

        final editing = cubit.isEditing;
        final forMemory = cubit.forMemory;
        return Scaffold(
          body: SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                children: [
                  FormHeader(
                    title: editing ? 'Edit place' : 'Add place',
                    saving: state.status == PlaceFormStatus.saving,
                    onCancel: () => context.canPop() ? context.pop() : context.go(AppRoutes.places),
                    onSave: () => _save(cubit),
                  ),
                  AppGap.h20,
                  AppTextField(
                    label: 'Name',
                    controller: _name,
                    hint: 'Blue Hole',
                    enabled: !editing,
                    maxLength: NewPlaceInput.nameMax,
                    validator: Validators.required('Give the place a name'),
                    serverError: state.error?.messageFor('name'),
                  ),
                  AppGap.h16,
                  AppTextField(
                    label: 'Area or address',
                    controller: _address,
                    hint: 'Dahab, South Sinai',
                    enabled: !editing,
                    maxLength: NewPlaceInput.addressMax,
                  ),
                  if (editing) ...[
                    AppGap.h6,
                    Text(
                      "A place's name and location are shared, so they can't be changed. "
                      'You can change its status and your note.',
                      style: AppTextStyles.body(size: 12, color: palette.muted),
                    ),
                  ],
                  AppGap.h16,
                  Text('Location', style: AppTextStyles.label()),
                  AppGap.h6,
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _lat,
                          enabled: !editing,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          onChanged: (_) => _coordinatesTyped(cubit),
                          decoration: const InputDecoration(hintText: 'Latitude'),
                        ),
                      ),
                      AppGap.w8,
                      Expanded(
                        child: TextFormField(
                          controller: _lng,
                          enabled: !editing,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          onChanged: (_) => _coordinatesTyped(cubit),
                          decoration: const InputDecoration(hintText: 'Longitude'),
                        ),
                      ),
                    ],
                  ),
                  if (!editing) ...[
                    AppGap.h8,
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: state.locating ? null : cubit.useCurrentLocation,
                        icon: state.locating
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.my_location),
                        label: const Text('Use current'),
                      ),
                    ),
                  ],
                  if (!forMemory) ...[
                    AppGap.h16,
                    Text('Status', style: AppTextStyles.label()),
                    AppGap.h6,
                    SegmentedButton<PlaceStatus>(
                      segments: [
                        for (final status in PlaceStatus.values)
                          ButtonSegment(value: status, label: Text(status.label)),
                      ],
                      selected: {state.placeStatus},
                      showSelectedIcon: false,
                      onSelectionChanged: (selection) => cubit.setStatus(selection.first),
                    ),
                    AppGap.h16,
                    AppTextField(
                      label: 'Note (optional)',
                      controller: _notes,
                      hint: 'Go before 9 when the tour buses arrive…',
                      maxLength: NewPlaceInput.notesMax,
                    ),
                  ],
                  if (state.error != null && state.error!.fieldErrors.isEmpty && !state.error!.isNotImplemented) ...[
                    AppGap.h16,
                    FormErrorBanner(message: state.error!.message),
                  ],
                  if (editing) ...[
                    AppGap.h24,
                    TextButton(
                      onPressed: () async {
                        final ok = await confirmAction(
                          context,
                          title: 'Delete this place?',
                          message: 'It will be removed from your places. Your memories there stay.',
                          confirmLabel: 'Delete',
                        );
                        if (!ok) return;
                        final removed = await cubit.remove();
                        if (removed && context.mounted) context.go(AppRoutes.places);
                      },
                      style: TextButton.styleFrom(foregroundColor: AppColors.error),
                      child: const Text('Delete place'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
