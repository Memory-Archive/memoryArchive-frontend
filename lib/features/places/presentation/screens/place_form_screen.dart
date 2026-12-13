import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/validation/validators.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';
import '../cubit/place_form_cubit.dart';

/// Add place ([placeId] null) or Edit place.
///
/// A radar sits over the form. "◎ Use my current location" sweeps it and
/// fills in the coordinates. The place's star is a dashed seed while it's
/// "✧ Want to go" and lights up with rays when it's "✦ Visited".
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
      create: (_) => PlaceFormCubit(getIt<PlacesRepository>(), savedPlaceId: placeId, forMemory: forMemory)..start(),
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
  final _scroll = ScrollController();
  final _sky = SkyController();
  bool _filled = false;

  // Radar.
  double _sweep = -1, _lit = 0, _litT = 0;
  bool _litSet = false;
  final List<(Offset, double)> _blips = [
    for (final (x, y) in const [(-55.0, -35.0), (62.0, -10.0), (28.0, 52.0), (-70.0, 44.0), (8.0, -72.0)]) (Offset(x, y), 0.0),
  ];

  @override
  void dispose() {
    for (final c in [_name, _address, _notes, _lat, _lng]) {
      c.dispose();
    }
    _scroll.dispose();
    _sky.dispose();
    super.dispose();
  }

  void _setLit(bool visited, {bool celebrate = true}) {
    _litT = visited ? 1 : 0;
    if (visited && celebrate) {
      final c = _center;
      _sky.burst(c, 70, speed: 6);
      for (var i = 0; i < 2; i++) {
        Future<void>.delayed(Duration(milliseconds: 150 + i * 150), () {
          if (mounted) _sky.burst(_center, 40, speed: 4);
        });
      }
      HapticFeedback.mediumImpact();
    }
  }

  Offset get _center => _sky.at(Sky.designWidth / 2, 240) - Offset(0, _scroll.hasClients ? _scroll.offset : 0);

  void _onState(BuildContext context, PlaceFormState state) {
    if (!_filled && state.existing != null) {
      _filled = true;
      _name.text = state.existing!.name;
      _address.text = state.existing!.place.address ?? '';
      _notes.text = state.existing!.notes ?? '';
    }
    if (!_litSet && state.status != PlaceFormStatus.loading) {
      _litSet = true;
      _litT = _lit = state.placeStatus == PlaceStatus.visited ? 1 : 0;
    }
    // Keep the coordinate boxes in step with "Use my current location".
    if (state.hasLocation) {
      final lat = state.latitude!.toStringAsFixed(6);
      final lng = state.longitude!.toStringAsFixed(6);
      if (double.tryParse(_lat.text) != state.latitude) _lat.text = lat;
      if (double.tryParse(_lng.text) != state.longitude) _lng.text = lng;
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

  void _locate(PlaceFormCubit cubit) {
    _sweep = 0;
    for (var i = 0; i < _blips.length; i++) {
      _blips[i] = (_blips[i].$1, 0);
    }
    cubit.useCurrentLocation();
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt, t = sky.t, u = sky.s;
    final day = sky.day > .5;
    final c = _center;
    if (c.dy < -140) return;
    final accent = day ? Sky.dayStar : Sky.mint;
    _lit += (_litT - _lit) * .08 * dt;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = accent.withValues(alpha: .15);
    for (var r = 34.0; r <= 102; r += 34) {
      canvas.drawCircle(c, r * u, ring);
    }
    final cross = Paint()..color = accent.withValues(alpha: .12);
    canvas.drawLine(c - Offset(102 * u, 0), c + Offset(102 * u, 0), cross);
    canvas.drawLine(c - Offset(0, 102 * u), c + Offset(0, 102 * u), cross);
    final locating = context.read<PlaceFormCubit>().state.locating;
    if (_sweep < 0 && locating) _sweep = 0;
    if (_sweep >= 0) {
      _sweep += .045 * dt;
      final a = _sweep;
      final rect = Rect.fromCircle(center: c, radius: 102 * u);
      for (var i = 0; i < 24; i++) {
        canvas.drawArc(rect, a - i * .03 - .03, .03, true, Paint()..color = accent.withValues(alpha: (1 - i / 24) * .25));
      }
      for (var i = 0; i < _blips.length; i++) {
        final b = _blips[i];
        final ba = math.atan2(b.$1.dy, b.$1.dx);
        final diff = ((a - ba) % 6.28 + 6.28) % 6.28;
        if (diff < .2 && b.$2 < .1) {
          _blips[i] = (b.$1, 1);
          sky.burst(c + b.$1 * u, 6, speed: 1.5);
        }
      }
      // Keep sweeping while the phone looks for the location.
      if (_sweep > 6.28 * 1.5 && !locating) _sweep = -1;
    }
    for (var i = 0; i < _blips.length; i++) {
      final b = _blips[i];
      final k = b.$2 * math.pow(.985, dt).toDouble();
      _blips[i] = (b.$1, k);
      if (k > .05) {
        final p = c + b.$1 * u;
        drawStar(canvas, p.dx, p.dy, 1.5, k, day: sky.day);
      }
    }
    final pul = math.sin(t * 3) * .5;
    if (_lit < .5) {
      final r = (14 + pul * 2) * u;
      final dash = Paint()
        ..style = PaintingStyle.stroke
        ..color = (day ? Sky.dayStar : Sky.soft).withValues(alpha: .6);
      final n = (2 * math.pi * r / 8).floor();
      for (var i = 0; i < n; i++) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: r), i * 8 / r, 3 / r, false, dash);
      }
    }
    drawStar(canvas, c.dx, c.dy, 1.4 + _lit * 5 + pul * (.3 + _lit), .5 + _lit * .5, day: sky.day);
    if (_lit > .3) {
      final ray = Paint()..color = (day ? Sky.dayAccent : Sky.softer).withValues(alpha: _lit * .5);
      for (var i = 0; i < 8; i++) {
        final a = i * .785 + t * .3;
        canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * 18 * u, c + Offset(math.cos(a), math.sin(a)) * (30 + _lit * 20) * u, ray);
      }
    }
  }

  String _statusChip(PlaceFormState state) {
    if (state.locating) return 'Scanning the sky…';
    if (state.hasLocation && _sweep >= 0) {
      final lat = state.latitude!, lng = state.longitude!;
      return 'Found you · ${lat.abs().toStringAsFixed(2)}°${lat >= 0 ? 'N' : 'S'} ${lng.abs().toStringAsFixed(2)}°${lng >= 0 ? 'E' : 'W'}';
    }
    return state.placeStatus == PlaceStatus.visited ? 'Visited · your star is lit' : 'Want to go · a seed star';
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PlaceFormCubit, PlaceFormState>(
      listener: _onState,
      builder: (context, state) {
        final cubit = context.read<PlaceFormCubit>();
        final tokens = SkyTokens.of(context);
        if (state.status == PlaceFormStatus.loading) {
          return SkyPage(controller: _sky, child: const Center(child: SkyLoader()));
        }
        if (state.status == PlaceFormStatus.loadFailed) {
          return SkyPage(
            controller: _sky,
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
        final h = MediaQuery.sizeOf(context).height;
        return SkyPage(
          controller: _sky,
          layers: [_paint],
          child: Stack(
            children: [
              NotificationListener<ScrollNotification>(
                onNotification: (_) => false,
                child: Form(
                  key: _formKey,
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 32),
                    children: [
                      Row(
                        children: [
                          GhostButton.round(
                            symbol: '✕',
                            tooltip: 'Cancel',
                            onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.places),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SkyHeading(before: editing ? 'Edit ' : 'Add a ', accent: 'place', size: 36),
                      SizedBox(height: math.max(200, h * 352 / Sky.designHeight - 150)),
                      Center(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: SkyChip(_statusChip(state), key: ValueKey(_statusChip(state))),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (!editing) ...[
                        GhostButton(
                          label: state.locating ? '◎ Finding you…' : '◎ Use my current location',
                          expand: true,
                          color: tokens.day ? tokens.accent : Sky.softer,
                          borderColor: tokens.accent,
                          onPressed: state.locating ? null : () => _locate(cubit),
                        ),
                        const SizedBox(height: 12),
                      ],
                      SkyField(
                        label: 'Name',
                        controller: _name,
                        hint: 'e.g. Wadi El Rayan',
                        readOnly: editing,
                        maxLength: NewPlaceInput.nameMax,
                        textCapitalization: TextCapitalization.words,
                        validator: Validators.required('Give the place a name'),
                        serverError: state.error?.messageFor('name'),
                      ),
                      const SizedBox(height: 12),
                      SkyField(
                        label: 'City · Country',
                        controller: _address,
                        hint: 'Matrouh, Egypt',
                        readOnly: editing,
                        maxLength: NewPlaceInput.addressMax,
                        textCapitalization: TextCapitalization.words,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: SkyField(
                              label: 'Latitude',
                              controller: _lat,
                              hint: '29.19',
                              readOnly: editing,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                              onChanged: (_) => _coordinatesTyped(cubit),
                              autovalidate: false,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SkyField(
                              label: 'Longitude',
                              controller: _lng,
                              hint: '30.41',
                              readOnly: editing,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                              onChanged: (_) => _coordinatesTyped(cubit),
                              autovalidate: false,
                            ),
                          ),
                        ],
                      ),
                      if (editing) ...[
                        const SizedBox(height: 6),
                        Text(
                          "A place's name and location are shared, so they can't be changed. "
                          'You can change its status and your note.',
                          style: Sky.body2(size: 12, color: tokens.muted),
                        ),
                      ],
                      if (!forMemory) ...[
                        const SizedBox(height: 14),
                        const SkyLabel('Status'),
                        const SizedBox(height: 6),
                        _StatusToggle(
                          visited: visited,
                          onChanged: (v) {
                            cubit.setStatus(v ? PlaceStatus.visited : PlaceStatus.planned);
                            _setLit(v);
                          },
                        ),
                        const SizedBox(height: 12),
                        SkyField(
                          label: 'Note (optional)',
                          controller: _notes,
                          hint: 'Go before 9 when the tour buses arrive…',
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
                      const SizedBox(height: 18),
                      SkyButton(label: editing ? 'Save changes' : 'Save place', loading: saving, onPressed: () => _save(cubit)),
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
              ),
            ],
          ),
        );
      },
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
