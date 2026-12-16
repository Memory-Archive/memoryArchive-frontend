import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/map/app_map.dart';
import '../../../../core/map/map_start_location.dart';
import '../../../../core/map/place_lookup.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';
import '../cubit/place_form_cubit.dart';
import '../cubit/place_pin_cubit.dart';
import '../widgets/place_fine_tune_view.dart';
import '../widgets/place_pin_map.dart';
import '../widgets/place_search_view.dart';

/// Add place ([placeId] null) or Edit place.
///
/// Adding: the map replaces the coordinate boxes. Move the map and the star
/// pin stays in the middle; the name and area under it fill themselves in
/// (rename if you like). Or search a place by name and the map flies there.
///
/// Editing: a place's name and position are shared, so the map is a still
/// preview and only the status and note change.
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
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => PlaceFormCubit(getIt<PlacesRepository>(), savedPlaceId: placeId, forMemory: forMemory)..start(),
        ),
        BlocProvider(
          lazy: false,
          create: (_) {
            final cubit = PlacePinCubit(getIt<PlaceLookup>(), getIt<PlacesRepository>(), startLocation: getIt<MapStartLocation>());
            if (placeId == null) cubit.start();
            return cubit;
          },
        ),
      ],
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
  final _notes = TextEditingController();
  final _nameFocus = FocusNode();
  bool _filled = false;

  /// The user typed their own name instead of the one from the map.
  bool _renamed = false;
  bool _renaming = false;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _onForm(BuildContext context, PlaceFormState state) {
    if (!_filled && state.existing != null) {
      _filled = true;
      _name.text = state.existing!.name;
      _notes.text = state.existing!.notes ?? '';
    }
    if (state.message != null) showSkyToast(context, state.message!);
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

  void _onPin(BuildContext context, PlacePinState state) {
    if (context.read<PlaceFormCubit>().isEditing) return;
    context.read<PlaceFormCubit>().setLocation(state.center.latitude, state.center.longitude);
    if (!_renamed) {
      _name.text = state.spot?.name ?? '';
      // Nothing named there: the user names it.
      if (state.name == PinName.none && !_renaming) setState(() => _renaming = true);
      if (state.name == PinName.found && _renaming) setState(() => _renaming = false);
    }
    if (state.message != null) showSkyToast(context, state.message!);
  }

  void _rename() {
    setState(() => _renaming = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _nameFocus.requestFocus();
      _name.selection = TextSelection(baseOffset: 0, extentOffset: _name.text.length);
    });
  }

  Future<void> _openSearch() async {
    final pin = context.read<PlacePinCubit>();
    final choice = await showPlaceSearch(context);
    if (!mounted || choice == null) return;
    switch (choice) {
      case PickedOnMap(:final place):
        _renamed = false;
        pin.pick(place);
        await _openFineTune();
      case PickedSaved(:final saved):
        if (context.read<PlaceFormCubit>().forMemory) {
          context.pop<Place>(saved.place);
        } else {
          showSkyToast(context, '${saved.place.name} is already one of your places ✦');
          context.pushReplacement(AppRoutes.placeDetailsPath(saved.id));
        }
      case PickedMyLocation():
        _renamed = false;
        await pin.useMyLocation();
      case PickOnMapInstead():
        await _openFineTune();
    }
  }

  Future<void> _openFineTune() async {
    final pin = context.read<PlacePinCubit>();
    await showPlaceFineTune(
      context,
      onSearch: () {
        Navigator.of(context).pop(false);
        _openSearch();
      },
    );
    // The card's map shows where the pin ended up.
    if (mounted) pin.recenter();
  }

  Future<void> _save() async {
    final form = context.read<PlaceFormCubit>();
    final pin = context.read<PlacePinCubit>().state;
    if (!form.isEditing) {
      if (pin.name == PinName.moving || pin.name == PinName.finding || pin.name == PinName.starting) {
        showSkyToast(context, 'One moment, finding the name of this spot…');
        return;
      }
      if (_name.text.trim().isEmpty) {
        _rename();
        WidgetsBinding.instance.addPostFrameCallback((_) => _formKey.currentState?.validate());
        return;
      }
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final spot = pin.spot;
    final known = !_renamed && spot != null && (spot.placeId != null || spot.providerPlaceId != null);
    // A known place is saved where it is, not where the pin sits near it.
    if (known && !form.isEditing) form.setLocation(spot.point.latitude, spot.point.longitude);
    await form.save(
      name: _name.text,
      address: spot?.area,
      notes: _notes.text,
      providerPlaceId: known ? spot.providerPlaceId : null,
      placeId: known ? spot.placeId : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<PlacePinCubit, PlacePinState>(
      listenWhen: (a, b) => a.center != b.center || a.spot != b.spot || a.name != b.name || b.message != null,
      listener: _onPin,
      child: BlocConsumer<PlaceFormCubit, PlaceFormState>(
        listener: _onForm,
        builder: (context, state) {
          final cubit = context.read<PlaceFormCubit>();
          final tokens = SkyTokens.of(context);
          if (state.status == PlaceFormStatus.loading) {
            return const SkyPage(child: Center(child: SkyLoader()));
          }
          if (state.status == PlaceFormStatus.loadFailed) {
            return SkyPage(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SkyTopBar(symbol: '✕', tooltip: 'Cancel', fallbackRoute: AppRoutes.places),
                    const Spacer(),
                    SkyMessage(title: "This place didn't load", message: state.error?.message ?? '', action: 'Try again', onAction: cubit.start),
                    const Spacer(),
                  ],
                ),
              ),
            );
          }

          final editing = cubit.isEditing;
          final forMemory = cubit.forMemory;
          final saving = state.status == PlaceFormStatus.saving;
          final visited = state.placeStatus == PlaceStatus.visited;
          return SkyPage(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 32),
                children: [
                  Row(
                    children: [
                      GhostButton.round(
                        symbol: '←',
                        tooltip: 'Back',
                        onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.places),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: SkyHeading(before: editing ? 'Edit ' : 'Add a ', accent: 'place', size: 30)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Container(
                      height: 300,
                      foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: tokens.cardBorder),
                      ),
                      child: editing
                          ? _StillMap(place: state.existing?.place)
                          // flutter_map keeps drags on the map from scrolling the page.
                          : PlacePinMap(overlay: Positioned.fill(child: _CardOverlay(onSearch: _openSearch))),
                    ),
                  ),
                  const SizedBox(height: 14),
                  editing ? _SavedName(saved: state.existing) : _nameCard(tokens, state),
                  if (!forMemory) ...[
                    const SizedBox(height: 16),
                    const SkyLabel('Status'),
                    const SizedBox(height: 6),
                    _StatusToggle(
                      visited: visited,
                      onChanged: (v) {
                        cubit.setStatus(v ? PlaceStatus.visited : PlaceStatus.planned);
                        if (v) HapticFeedback.mediumImpact();
                      },
                    ),
                    const SizedBox(height: 14),
                    SkyField(
                      label: 'Note (optional)',
                      controller: _notes,
                      hint: 'Camping under the stars with the girls',
                      maxLength: NewPlaceInput.notesMax,
                      maxLines: 3,
                      minLines: 1,
                      textCapitalization: TextCapitalization.sentences,
                      autovalidate: false,
                    ),
                  ],
                  if (state.error != null && state.error!.fieldErrors.isEmpty && !state.error!.isNotImplemented) ...[
                    const SizedBox(height: 12),
                    SkyErrorNote(state.error!.message),
                  ],
                  const SizedBox(height: 20),
                  SkyButton(
                    label: editing
                        ? 'Save changes'
                        : forMemory
                            ? 'Use this place'
                            : (visited ? '✦ Light this star' : '✧ Save to Want to go'),
                    loading: saving,
                    onPressed: _save,
                  ),
                  if (editing) ...[
                    const SizedBox(height: 18),
                    HoldToDelete(
                      label: 'Hold to remove place',
                      enabled: !saving,
                      onDone: () async {
                        final removed = await cubit.remove();
                        if (removed && context.mounted) context.go(AppRoutes.places);
                      },
                    ),
                    const SizedBox(height: 6),
                    Text('Your memories there stay.', textAlign: TextAlign.center, style: Sky.body2(size: 12, color: tokens.muted)),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// NAME: the name from the map with Rename, or a field to type one.
  Widget _nameCard(SkyTokens tokens, PlaceFormState form) {
    return BlocBuilder<PlacePinCubit, PlacePinState>(
      builder: (context, pin) {
        final spot = pin.spot;
        final busy = pin.name == PinName.moving || pin.name == PinName.finding || pin.name == PinName.starting;
        return GlassCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SkyKicker('Name'),
              const SizedBox(height: 8),
              if (_renaming)
                SkyField(
                  controller: _name,
                  focusNode: _nameFocus,
                  hint: 'e.g. Wadi El Rayan',
                  maxLength: NewPlaceInput.nameMax,
                  textCapitalization: TextCapitalization.words,
                  autovalidate: false,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Give the place a name' : null,
                  serverError: form.error?.messageFor('name'),
                  onChanged: (_) => _renamed = true,
                  helper: spot?.area == null ? null : '${spot!.area} · from the pin',
                )
              else
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: tokens.field, borderRadius: BorderRadius.circular(10)),
                      child: SkyIconView(SkyIcon.pin, color: tokens.accent, size: 17),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            busy ? 'Finding name…' : (_name.text.isEmpty ? 'Move the map to your spot' : _name.text),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Sky.body2(size: 15, weight: FontWeight.w700, color: busy ? tokens.muted : tokens.fg),
                          ),
                          if (!busy && spot?.area != null)
                            Text(
                              '${spot!.area} · from the pin',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Sky.body2(size: 11, color: tokens.muted),
                            ),
                        ],
                      ),
                    ),
                    if (!busy && _name.text.isNotEmpty) SkyChip('Rename', onTap: _rename),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Over the card's map: the search box on top and the hint at the bottom.
class _CardOverlay extends StatelessWidget {
  const _CardOverlay({required this.onSearch});

  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final glass = tokens.day ? const Color(0xF2FFFFFF) : const Color(0xE60A1219);
    return Stack(
      children: [
        Positioned(
          left: 10,
          right: 10,
          top: 10,
          child: Semantics(
            button: true,
            label: 'Search a place',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onSearch,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: glass,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tokens.fieldBorder),
                ),
                child: Row(
                  children: [
                    SkyIconView(SkyIcon.search, color: tokens.muted, size: 15),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Search a place, or move the map',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Sky.body2(size: 12, color: tokens.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 10,
          bottom: 30,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: glass, borderRadius: BorderRadius.circular(999), border: Border.all(color: tokens.cardBorder)),
              child: Text('Drag the map · your star stays centred', style: Sky.body2(size: 10, color: tokens.body)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Edit place: the place's position, not movable.
class _StillMap extends StatelessWidget {
  const _StillMap({required this.place});

  final Place? place;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final p = place;
    if (p == null) return const SizedBox();
    final point = LatLng(p.latitude, p.longitude);
    return AppMap(
      initialCenter: point,
      initialZoom: 13,
      interactive: false,
      children: [
        MarkerLayer(markers: [
          Marker(
            point: point,
            width: 34,
            height: 44,
            alignment: Alignment.topCenter,
            child: StarPin(color: tokens.accent, ink: tokens.day ? Colors.white : Sky.onMint),
          ),
        ]),
      ],
    );
  }
}

/// Edit place: the shared name and area, which can't change.
class _SavedName extends StatelessWidget {
  const _SavedName({required this.saved});

  final SavedPlace? saved;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkyKicker('Name'),
          const SizedBox(height: 6),
          Text(saved?.place.name ?? '', style: Sky.body2(size: 15, weight: FontWeight.w700, color: tokens.fg)),
          if (saved?.place.address != null) Text(saved!.place.address!, style: Sky.body2(size: 11, color: tokens.muted)),
          const SizedBox(height: 8),
          Text(
            "A place's name and location are shared, so they can't be changed. You can change its status and your note.",
            style: Sky.body2(size: 12, color: tokens.muted),
          ),
        ],
      ),
    );
  }
}

/// "✧ Want to go | ✦ Visited" pill toggle.
class _StatusToggle extends StatelessWidget {
  const _StatusToggle({required this.visited, required this.onChanged});

  final bool visited;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    Widget half(String label, bool on, bool value) => Expanded(
          child: Semantics(
            button: true,
            selected: on,
            child: GestureDetector(
              onTap: () => onChanged(value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: on ? tokens.accent.withValues(alpha: .9) : Colors.transparent,
                ),
                child: Text(label, style: Sky.body2(size: 14, weight: FontWeight.w700, color: on ? (tokens.day ? Colors.white : Sky.onMint) : tokens.body)),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: tokens.field,
        border: Border.all(color: tokens.fieldBorder),
      ),
      child: Row(children: [half('✧ Want to go', !visited, false), half('✦ Visited', visited, true)]),
    );
  }
}
