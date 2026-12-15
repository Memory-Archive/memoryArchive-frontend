import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/helpers/date_format.dart';
import '../../../../core/media/picked_photo.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_images.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/widgets/photo_views.dart';
import '../../../places/presentation/widgets/place_picker_sheet.dart';
import '../../domain/entities/memory.dart';
import '../cubit/memory_form_cubit.dart';

/// New memory ("Make a star") and Edit memory.
///
/// New memory: photos orbit a drop slot; drag one in to make it the cover.
/// "✦ Fill in from photo" scans the cover and flies its date and place into
/// the fields. "Next" opens the throw: fling the card up into the sky to
/// save it.
///
/// Edit memory: thumbnails, the same fields with the note, Save, and
/// "Hold to delete", which opens a black hole (with a few seconds to undo).
class MemoryFormView extends StatefulWidget {
  const MemoryFormView({super.key, this.onDelete});

  /// Edit memory only: deletes the memory for real. Called after the hold
  /// and the few seconds to undo.
  final Future<void> Function()? onDelete;

  @override
  State<MemoryFormView> createState() => _MemoryFormViewState();
}

class _Fly {
  _Fly(this.text, this.from, this.to);

  final String text;
  final Offset from;
  final Offset to;
  double t = 0;
}

class _MemoryFormViewState extends State<MemoryFormView> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  final _sky = SkyController();
  final _images = SkyImages();
  final _dateKey = GlobalKey();
  final _placeKey = GlobalKey();
  bool _filled = false;
  bool _throwing = false;
  int _shake = 0;

  // Orbit (design frame).
  static const double _cx = Sky.designWidth / 2, _cy = 290;
  double _rot = 0;
  final Map<int, Offset> _pos = {};
  int? _held;
  Offset? _downAt;
  bool _downOnSlot = false;
  double _coverK = 1;
  int _lastCover = -1;
  double _scanT = -1;
  final List<_Fly> _flies = [];

  // Delete (Edit memory).
  double _hole = 0;
  bool _gone = false;
  Timer? _deleteTimer;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _sky.hints([
      GhostHint(GhostKind.drag, [() => _pos.isEmpty ? null : _pos.values.first, () => _sky.at(_cx, _cy)],
          label: 'drop', when: () => !_throwing && _pos.isNotEmpty && !_editing),
      GhostHint(GhostKind.tap, [() => _sky.at(_cx, _cy)], label: 'add photos',
          when: () => !_throwing && !_editing && context.read<MemoryFormCubit>().state.allPhotoCount == 0),
    ], max: 3);
  }

  bool get _editing => context.read<MemoryFormCubit>().isEditing;

  @override
  void dispose() {
    // Left the screen during the few seconds to undo: the memory was released,
    // so the delete still goes through (the screen is gone, so nothing is shown).
    if (_deleteTimer?.isActive ?? false) {
      _deleteTimer!.cancel();
      if (!_deleting) widget.onDelete?.call();
    }
    _title.dispose();
    _note.dispose();
    _images.dispose();
    _sky.dispose();
    super.dispose();
  }

  void _fillControllers(MemoryFormState state) {
    if (_filled || state.status == MemoryFormStatus.loading) return;
    _filled = true;
    if (_title.text != state.title) _title.text = state.title;
    if (_note.text != state.description) _note.text = state.description;
  }

  Future<void> _cancel(BuildContext context) async {
    final cubit = context.read<MemoryFormCubit>();
    final kept = await cubit.keepDraftOnCancel();
    if (!context.mounted) return;
    if (kept) showSkyToast(context, 'Saved to Drafts.');
    context.canPop() ? context.pop() : context.go(AppRoutes.home);
  }

  void _onState(BuildContext context, MemoryFormState state) {
    _fillControllers(state);
    if (state.message != null) showSkyToast(context, state.message!);
    if (state.status == MemoryFormStatus.saved && state.savedMemoryId != null) {
      if (state.photosNotUploaded) {
        showSkyToast(context, "Memory saved, but its photos couldn't be uploaded. Add them again from Edit.");
      } else if (state.photoChangesFailed) {
        showSkyToast(context, "Memory saved, but some photo changes didn't go through. Try again from Edit.");
      }
      final cubit = context.read<MemoryFormCubit>();
      if (cubit.isEditing) {
        context.pop(true);
      } else if (!_throwing) {
        context.pushReplacement(AppRoutes.memoryDetailsPath(state.savedMemoryId!));
      }
      // While throwing, the throw stage shows the landing and its buttons.
    }
  }

  // ── Photos ──────────────────────────────────────────────────────────

  dynamic _imageFor(MemoryFormState s, int i) {
    if (i < s.existingPhotos.length) return _images.image(s.existingPhotos[i]);
    final PickedPhoto p = s.photos[i - s.existingPhotos.length];
    return _images.bytes(p, p.bytes);
  }

  Future<void> _choosePhotoSource(BuildContext context) async {
    final cubit = context.read<MemoryFormCubit>();
    if (!cubit.state.canAddPhotos) {
      showSkyToast(context, 'A memory can have up to ${MemoryFormState.maxPhotos} photos.');
      return;
    }
    final choice = await _sheet(context, [
      ('gallery', '◫  Choose from your photos'),
      ('camera', '◉  Take a photo'),
    ]);
    if (choice == 'gallery') await cubit.addFromGallery();
    if (choice == 'camera') await cubit.takePhoto();
  }

  Future<void> _photoOptions(BuildContext context, int index) async {
    final cubit = context.read<MemoryFormCubit>();
    final isCover = index == cubit.state.coverIndex;
    final choice = await _sheet(context, [
      if (!isCover) ('cover', '✦  Make it the cover'),
      ('remove', '✕  Remove photo'),
    ]);
    if (choice == 'cover') {
      cubit.setCover(index);
      _sky.burst(_sky.at(_cx, _cy), 40, speed: 4);
    }
    if (choice == 'remove') cubit.removePhoto(index);
  }

  Future<String?> _sheet(BuildContext context, List<(String, String)> items) {
    final tokens = SkyTokens.of(context);
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: tokens.day ? Colors.white : const Color(0xF20D161E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (id, label) in items) ...[
                GlassRow(title: label, onTap: () => Navigator.of(context).pop(id)),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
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

  Future<void> _pickPlace(BuildContext context) async {
    final cubit = context.read<MemoryFormCubit>();
    final place = await showPlacePicker(context);
    if (place != null) cubit.placeChanged(ChosenPlace.fromPlace(place));
  }

  /// "✦ Fill in from photo": scan the cover, then fly the found date and
  /// place into their fields.
  Future<void> _scan(BuildContext context) async {
    final cubit = context.read<MemoryFormCubit>();
    final state = cubit.state;
    if (state.allPhotoCount == 0) {
      await _choosePhotoSource(context);
      return;
    }
    if (state.suggestion != PhotoSuggestion.ask) {
      showSkyToast(
        context,
        state.suggestion == PhotoSuggestion.used
            ? 'Already filled in from your photo.'
            : 'Your photos have no date or place saved in them.',
      );
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _scanT = 0);
    await cubit.useSuggestion();
    if (!mounted) return;
    final s = cubit.state;
    final from = _sky.at(_cx, _cy);
    final targets = <(String, GlobalKey)>[
      if (s.memoryDate != null) (AppDateFormat.shortDate(s.memoryDate!), _dateKey),
      if (s.place != null) (s.place!.name, _placeKey),
    ];
    for (var i = 0; i < targets.length; i++) {
      final (text, key) = targets[i];
      Future<void>.delayed(Duration(milliseconds: 700 + i * 380), () {
        if (!mounted) return;
        final box = key.currentContext?.findRenderObject() as RenderBox?;
        if (box == null || !box.attached) return;
        final to = box.localToGlobal(box.size.center(Offset.zero));
        _flies.add(_Fly(text, from, to));
      });
    }
  }

  // ── Compose canvas ──────────────────────────────────────────────────

  List<int> _orbiting(MemoryFormState s) => [for (var i = 0; i < s.allPhotoCount; i++) if (i != s.coverIndex) i];

  int? _pick(Offset p) {
    for (final e in _pos.entries) {
      if ((e.value - p).distance < 38 * _sky.s) return e.key;
    }
    return null;
  }

  void _down(PointerDownEvent e) {
    _downAt = e.position;
    _held = _pick(e.position);
    _downOnSlot = (e.position - _sky.at(_cx, _cy)).distance < 72 * _sky.s;
  }

  void _move(PointerMoveEvent e) {
    final h = _held;
    if (h != null) _pos[h] = e.position;
  }

  void _up(PointerEvent e) {
    final cubit = context.read<MemoryFormCubit>();
    final tap = _downAt != null && (e.position - _downAt!).distance < 8;
    final h = _held;
    _held = null;
    _downAt = null;
    if (h != null) {
      if (tap) {
        _photoOptions(context, h);
      } else if ((e.position - _sky.at(_cx, _cy)).distance < 70 * _sky.s) {
        cubit.setCover(h);
        _sky.burst(_sky.at(_cx, _cy), 50, speed: 5);
        HapticFeedback.mediumImpact();
        _sky.ghost?.retire();
      }
      return;
    }
    if (tap && _downOnSlot) {
      if (cubit.state.allPhotoCount == 0) {
        _choosePhotoSource(context);
      } else {
        _photoOptions(context, cubit.state.coverIndex);
      }
    }
  }

  static double _ease(double t) => t < .5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3).toDouble() / 2;

  void _drawCircle(Canvas canvas, dynamic image, Offset c, double r, double a, {bool day = false}) {
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.save();
    canvas.clipPath(Path()..addOval(rect));
    if (image != null) {
      drawCover(canvas, image, rect, paint: Paint()..color = Color.fromRGBO(255, 255, 255, a));
    } else {
      canvas.drawOval(rect, Paint()..color = (day ? Sky.dayBgGlow : Sky.bgGlow).withValues(alpha: a));
    }
    canvas.restore();
    canvas.drawOval(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = (day ? Sky.dayStar : Sky.soft).withValues(alpha: a));
  }

  void _paintCompose(Canvas canvas, Size size, SkyController sky, MemoryFormState state) {
    final dt = sky.dt;
    final t = sky.t;
    final u = sky.s;
    final day = sky.day > .5;
    final accent = day ? Sky.dayStar : Sky.mint;
    final c = sky.at(_cx, _cy);
    _rot += .004 * dt;

    // Nebula and orbit ring.
    canvas.drawCircle(
        c,
        160 * u,
        Paint()
          ..shader = RadialGradient(colors: const [Color(0x2E6EF0C2), Color(0x143C50B4), Color(0x00000000)], stops: const [0, .6, 1])
              .createShader(Rect.fromCircle(center: c, radius: 160 * u)));
    canvas.drawOval(
        Rect.fromCenter(center: c, width: 260 * u, height: 216 * u),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = accent.withValues(alpha: .18));

    final hasCover = state.allPhotoCount > 0;
    if (state.coverIndex != _lastCover) {
      _lastCover = state.coverIndex;
      _coverK = 0;
    }
    if (!hasCover) {
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..color = accent.withValues(alpha: (.5 + .3 * math.sin(t * 3)).clamp(0.0, 1.0));
      final r = 56 * u;
      final n = (2 * math.pi * r / 11).floor();
      for (var i = 0; i < n; i++) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: r), i * 11 / r, 5 / r, false, ring);
      }
      drawSkyText(canvas, 'add photos', c + const Offset(0, 5), Sky.body2(size: 12, weight: FontWeight.w600, color: day ? Sky.dayAccent : Sky.softer),
          alpha: .8);
    } else {
      _coverK = math.min(1, _coverK + .06 * dt);
      _drawCircle(canvas, _imageFor(state, state.coverIndex.clamp(0, state.allPhotoCount - 1)), c, 70 * u * _ease(_coverK), 1, day: day);
    }
    final held = _held;
    if (held != null && _pos[held] != null && (_pos[held]! - c).distance < 70 * u) {
      canvas.drawCircle(
          c,
          74 * u,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = (day ? Sky.dayStar : Sky.softer).withValues(alpha: .8));
    }

    final orbit = _orbiting(state);
    _pos.removeWhere((k, _) => !orbit.contains(k));
    final n = orbit.length + (state.canAddPhotos && state.allPhotoCount > 0 ? 1 : 0);
    for (var j = 0; j < orbit.length; j++) {
      final i = orbit[j];
      final a = j / math.max(1, n) * 6.28 + _rot;
      final target = Offset(c.dx + math.cos(a) * 130 * u, c.dy + math.sin(a) * 108 * u);
      final p = _pos[i] ?? target;
      if (held == i) {
        canvas.drawLine(p, c, Paint()..color = accent.withValues(alpha: .4));
      } else {
        _pos[i] = Offset(p.dx + (target.dx - p.dx) * math.min(1, .12 * dt), p.dy + (target.dy - p.dy) * math.min(1, .12 * dt));
      }
      _drawCircle(canvas, _imageFor(state, i), _pos[i]!, (held == i ? 36 : 28) * u, 1, day: day);
    }
    if (n > orbit.length) {
      // The "+" bubble that adds more photos.
      final a = orbit.length / math.max(1, n) * 6.28 + _rot;
      final p = Offset(c.dx + math.cos(a) * 130 * u, c.dy + math.sin(a) * 108 * u);
      _addBubble = p;
      canvas.drawCircle(p, 22 * u, Paint()..color = accent.withValues(alpha: .14));
      canvas.drawCircle(
          p,
          22 * u,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = accent.withValues(alpha: .6));
      drawSkyText(canvas, '+', p + Offset(0, 7 * u), Sky.body2(size: 20 * u, weight: FontWeight.w600, color: accent));
    } else {
      _addBubble = null;
    }

    // Scan beam.
    if (_scanT >= 0 && hasCover) {
      _scanT += .012 * dt;
      final r = 70 * u;
      final yy = c.dy - r + ((_scanT * 2) % 1) * r * 2;
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
      final band = Rect.fromLTRB(c.dx - r, yy - 20 * u, c.dx + r, yy + 4 * u);
      canvas.drawRect(
          band,
          Paint()
            ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x006EF0C2), Color(0xCC6EF0C2)])
                .createShader(band));
      canvas.restore();
      drawStar(canvas, c.dx - r + sky.rnd() * r * 2, yy, 1.2, 1, day: sky.day);
      if (_scanT > 1.6) _scanT = -1;
    }

    // Found details flying into their fields.
    for (var i = _flies.length - 1; i >= 0; i--) {
      final f = _flies[i];
      f.t += .03 * dt;
      final k = _ease(math.min(1, f.t));
      final p = Offset(f.from.dx + (f.to.dx - f.from.dx) * k, f.from.dy + (f.to.dy - f.from.dy) * k - math.sin(k * 3.14) * 60);
      final tp = TextPainter(
        text: TextSpan(text: f.text, style: Sky.body2(size: 13, weight: FontWeight.w700, color: Sky.onMint)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 220);
      final w = tp.width + 24;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: p, width: w, height: 30), const Radius.circular(15)),
          Paint()..color = const Color(0xE66EF0C2));
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
      sky.particles.add(SkyParticle(p.dx, p.dy, sky.rnd() - .5, sky.rnd() - .5)..life = .7);
      if (f.t >= 1) {
        _flies.removeAt(i);
        sky.burst(f.to, 12, speed: 2.5);
      }
    }
  }

  Offset? _addBubble;

  // ── Delete (Edit memory) ────────────────────────────────────────────

  void _released() {
    setState(() => _gone = true);
    _deleteTimer = Timer(const Duration(seconds: 5), _deleteNow);
  }

  void _undo() {
    _deleteTimer?.cancel();
    setState(() {
      _gone = false;
      _hole = 0;
    });
  }

  Future<void> _deleteNow() async {
    _deleteTimer?.cancel();
    // "Delete now" and the timer can both fire: send the delete once.
    if (_deleting) return;
    _deleting = true;
    try {
      await widget.onDelete?.call();
    } finally {
      _deleting = false;
    }
    // Still here: the delete failed (the screen showed why), so bring the
    // memory back.
    if (mounted) _undo();
  }

  void _paintHole(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt;
    if (_gone) _hole = math.min(1.4, _hole + .01 * dt);
    final k = _hole;
    if (k <= 0) return;
    final h = sky.at(Sky.designWidth / 2, 560);
    final u = sky.s;
    final r = (16 + 34 * math.min(1, k)) * u;
    for (var i = 0; i < 3; i++) {
      final a = sky.t * 3 + i * 2.1;
      canvas.save();
      canvas.translate(h.dx, h.dy);
      canvas.rotate(math.sin(sky.t) * .2);
      canvas.drawArc(
          Rect.fromCenter(center: Offset.zero, width: r * (1.8 + i * .5) * 2, height: r * (.5 + i * .12) * 2),
          a,
          4,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = (i == 0 ? const Color(0xFFFFC9A8) : Sky.mint).withValues(alpha: .5 * math.min(1, k * 2)));
      canvas.restore();
    }
    canvas.drawCircle(
        h,
        r * 1.6,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.black.withValues(alpha: math.min(1, k * 3)), Colors.black.withValues(alpha: .9 * math.min(1, k * 3)), Colors.transparent],
            stops: const [.375, .7, 1],
          ).createShader(Rect.fromCircle(center: h, radius: r * 1.6)));
    if (sky.rnd() < k) {
      final a = sky.rnd() * 6.28;
      const d = 140.0;
      sky.particles.add(SkyParticle(h.dx + math.cos(a) * d * u, h.dy + math.sin(a) * d * .4 * u, -math.cos(a) * 3 - math.sin(a) * 2,
          -math.sin(a) * 1.2 + math.cos(a) * .8)
        ..life = .8);
    }
  }

  // ── Build ───────────────────────────────────────────────────────────

  void _next(BuildContext context, MemoryFormState state) {
    final cubit = context.read<MemoryFormCubit>();
    if (!state.canSave) {
      setState(() => _shake++);
      HapticFeedback.mediumImpact();
      showSkyToast(context, state.title.trim().isEmpty ? 'Give it a name first.' : 'Add the day it happened first.');
      return;
    }
    if (cubit.isEditing) {
      cubit.save();
    } else {
      FocusScope.of(context).unfocus();
      setState(() => _throwing = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MemoryFormCubit, MemoryFormState>(
      listenWhen: (previous, current) =>
          current.message != null ||
          previous.status != current.status ||
          (previous.draftSavedAt == null && current.draftSavedAt != null),
      listener: _onState,
      builder: (context, state) {
        final cubit = context.read<MemoryFormCubit>();
        if (state.status == MemoryFormStatus.loading) {
          return SkyPage(controller: _sky, child: const Center(child: SkyLoader()));
        }
        if (state.status == MemoryFormStatus.loadFailed) {
          return SkyPage(
            controller: _sky,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SkyTopBar(symbol: '✕', tooltip: 'Close', fallbackRoute: AppRoutes.timeline),
                  const Spacer(),
                  SkyMessage(
                    title: "This memory didn't load",
                    message: state.error?.message ?? '',
                    action: 'Try again',
                    onAction: cubit.start,
                  ),
                  const Spacer(),
                ],
              ),
            ),
          );
        }
        if (_throwing) {
          return _ThrowStage(
            state: state,
            cover: state.allPhotoCount == 0 ? null : (_imageFor(state, state.coverIndex.clamp(0, state.allPhotoCount - 1))),
            onBack: () => setState(() => _throwing = false),
            onThrow: cubit.save,
          );
        }
        return cubit.isEditing ? _buildEdit(context, state) : _buildCompose(context, state);
      },
    );
  }

  Widget _fields(BuildContext context, MemoryFormState state, {required bool note}) {
    final cubit = context.read<MemoryFormCubit>();
    final dateText = state.memoryDate == null
        ? null
        : [AppDateFormat.shortDate(state.memoryDate!), if (state.memoryTime != null) state.memoryTime!].join(' · ');
    return Shake(
      trigger: _shake,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SkyField(
            label: 'Title',
            controller: _title,
            hint: 'What happened?',
            onChanged: cubit.titleChanged,
            maxLength: MemoryInput.titleMax,
            textCapitalization: TextCapitalization.sentences,
            serverError: state.error?.messageFor('title'),
            autovalidate: false,
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 10,
                child: _TapField(
                  key: _dateKey,
                  label: 'Date',
                  value: dateText,
                  hint: 'When?',
                  error: state.error?.messageFor('memoryDate'),
                  onTap: () => _pickDateTime(context, state),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 13,
                child: _TapField(
                  key: _placeKey,
                  label: 'Place',
                  value: state.place?.name,
                  hint: 'Where?',
                  onTap: () => _pickPlace(context),
                  onClear: state.place == null ? null : () => cubit.placeChanged(null),
                ),
              ),
            ],
          ),
          if (note) ...[
            const SizedBox(height: 10),
            SkyField(
              label: 'Note',
              controller: _note,
              hint: 'Write what you remember…',
              onChanged: cubit.descriptionChanged,
              maxLength: MemoryInput.descriptionMax,
              maxLines: 6,
              minLines: 3,
              textCapitalization: TextCapitalization.sentences,
              autovalidate: false,
            ),
          ],
          if (state.error != null && state.error!.fieldErrors.isEmpty && !state.error!.isNotImplemented) ...[
            const SizedBox(height: 12),
            SkyErrorNote(state.error!.message),
          ],
        ],
      ),
    );
  }

  Widget _buildCompose(BuildContext context, MemoryFormState state) {
    final tokens = SkyTokens.of(context);
    final cubit = context.read<MemoryFormCubit>();
    final hint = state.draftSavedAt != null
        ? 'Draft saved · ${AppDateFormat.time(state.draftSavedAt!.hour, state.draftSavedAt!.minute)}'
        : (state.allPhotoCount == 0 ? 'Add photos, then pick a cover' : (state.coverIndex >= 0 ? 'Lovely cover ✦' : 'Pick a cover'));
    final canScan = state.suggestion == PhotoSuggestion.ask;
    return SkyPage(
      controller: _sky,
      layers: [(c, s, sky) => _paintCompose(c, s, sky, state)],
      resizeToAvoidBottomInset: false,
      child: LayoutBuilder(
        builder: (context, box) {
          final keyboard = MediaQuery.viewInsetsOf(context).bottom;
          return Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    final add = _addBubble;
                    if (add != null && (e.position - add).distance < 26 * _sky.s) {
                      _choosePhotoSource(context);
                      return;
                    }
                    _down(e);
                  },
                  onPointerMove: _move,
                  onPointerUp: _up,
                  onPointerCancel: _up,
                ),
              ),
              Positioned(
                left: 22,
                right: 22,
                top: 22,
                child: Row(
                  children: [
                    GhostButton.round(symbol: '✕', tooltip: 'Cancel', onPressed: () => _cancel(context)),
                    const Spacer(),
                    SkyLink(
                      label: 'Save draft',
                      weight: FontWeight.w700,
                      onTap: () async {
                        await cubit.saveDraft();
                        if (context.mounted) showSkyToast(context, 'Saved to Drafts.');
                      },
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 22,
                right: 22,
                top: 78,
                child: IgnorePointer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SkyHeading(before: 'Make a ', accent: 'star', size: 36),
                      const SizedBox(height: 4),
                      Text(hint, style: Sky.body2(size: 13, color: tokens.muted)),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                top: math.max(140, box.maxHeight * 430 / Sky.designHeight - keyboard),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(22, 0, 22, 24 + keyboard),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ScanButton(enabled: canScan, pulse: canScan && state.memoryDate == null, onTap: () => _scan(context)),
                      const SizedBox(height: 10),
                      _fields(context, state, note: true),
                      const SizedBox(height: 16),
                      SkyButton(
                        label: 'Next · throw it into the sky',
                        dimmed: !state.canSave,
                        loading: state.isSaving,
                        onPressed: () => _next(context, state),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEdit(BuildContext context, MemoryFormState state) {
    final tokens = SkyTokens.of(context);
    final cubit = context.read<MemoryFormCubit>();
    return SkyPage(
      controller: _sky,
      layers: [_paintHole],
      child: Stack(
        children: [
          AnimatedOpacity(
            opacity: _gone ? 0 : 1,
            duration: const Duration(milliseconds: 1100),
            curve: const Cubic(.6, 0, .9, .4),
            child: AnimatedScale(
              scale: _gone ? .02 : 1,
              duration: const Duration(milliseconds: 1100),
              curve: const Cubic(.6, 0, .9, .4),
              alignment: const Alignment(0, .4),
              child: AnimatedRotation(
                turns: _gone ? 1.5 : 0,
                duration: const Duration(milliseconds: 1100),
                curve: const Cubic(.6, 0, .9, .4),
                child: IgnorePointer(
                  ignoring: _gone,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 120),
                    children: [
                      Row(
                        children: [
                          GhostButton.round(symbol: '✕', tooltip: 'Cancel', onPressed: () => context.pop()),
                          const Spacer(),
                          state.isSaving
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : SkyLink(label: 'Save', weight: FontWeight.w700, onTap: () => _next(context, state)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const SkyHeading(before: 'Edit ', accent: 'memory', size: 36),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 76,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: state.allPhotoCount + (state.canAddPhotos ? 1 : 0),
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, i) {
                            if (i == state.allPhotoCount) {
                              return _Thumb(
                                onTap: () => _choosePhotoSource(context),
                                tooltip: 'Add photos',
                                child: Center(child: Text('+', style: Sky.body2(size: 24, color: tokens.accent))),
                              );
                            }
                            return _Thumb(
                              cover: i == state.coverIndex,
                              tooltip: i == state.coverIndex ? 'Cover photo' : 'Photo ${i + 1}',
                              onTap: () => _photoOptions(context, i),
                              child: i < state.existingPhotos.length
                                  ? AppImage(state.existingPhotos[i])
                                  : LocalPhoto(state.photos[i - state.existingPhotos.length].bytes),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (state.suggestion == PhotoSuggestion.ask) ...[
                        _ScanButton(enabled: true, pulse: false, onTap: () => _scan(context)),
                        const SizedBox(height: 10),
                      ],
                      _fields(context, state, note: true),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!_gone && widget.onDelete != null)
            Positioned(
              left: 22,
              right: 22,
              bottom: 40,
              child: HoldToDelete(
                enabled: !state.isSaving,
                onProgress: (p) => _hole = p * .35,
                onDone: _released,
              ),
            ),
          if (_gone)
            Positioned(
              left: 22,
              right: 22,
              bottom: 60,
              child: Rise(
                delay: const Duration(milliseconds: 1400),
                child: Column(
                  children: [
                    const SkyHeading(before: 'Released into ', accent: 'the dark.', size: 34, align: TextAlign.center),
                    const SizedBox(height: 8),
                    Text(
                      cubit.state.place == null
                          ? 'It leaves your sky in a few seconds.'
                          : 'It leaves your ${cubit.state.place!.name} constellation in a few seconds.',
                      textAlign: TextAlign.center,
                      style: Sky.body2(size: 14, color: tokens.muted),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: GhostButton(label: 'Undo', height: 54, expand: true, onPressed: _undo)),
                        const SizedBox(width: 10),
                        Expanded(child: SkyButton(label: 'Delete now', onPressed: _deleteNow)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A box that looks like a `.field` but opens a picker (date, place).
class _TapField extends StatelessWidget {
  const _TapField({super.key, required this.label, required this.value, required this.hint, required this.onTap, this.error, this.onClear});

  final String label;
  final String? value;
  final String hint;
  final String? error;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final filled = value != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkyLabel(label),
        const SizedBox(height: 6),
        Semantics(
          button: true,
          label: '$label: ${value ?? hint}',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 52,
              padding: EdgeInsets.only(left: 14, right: onClear == null ? 14 : 2),
              decoration: BoxDecoration(
                color: tokens.field,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: filled ? tokens.accent : (error != null ? Sky.error : tokens.fieldBorder)),
                boxShadow: filled && !tokens.day ? const [BoxShadow(color: Color(0x802FE0A0), blurRadius: 18)] : null,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      value ?? hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Sky.body2(size: 15, color: filled ? tokens.fg : tokens.muted),
                    ),
                  ),
                  if (onClear != null)
                    IconButton(
                      tooltip: 'Remove $label',
                      onPressed: onClear,
                      icon: Icon(Icons.close, size: 16, color: tokens.muted),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(error!, style: Sky.body2(size: 12, color: tokens.day ? const Color(0xFFC0392B) : Sky.error)),
        ],
      ],
    );
  }
}

class _ScanButton extends StatelessWidget {
  const _ScanButton({required this.enabled, required this.pulse, required this.onTap});

  final bool enabled;
  final bool pulse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final button = GhostButton(
      label: '✦ Fill in from photo',
      expand: true,
      color: tokens.day ? tokens.accent : Sky.softer,
      borderColor: enabled ? tokens.accent : tokens.fieldBorder,
      glow: pulse ? const Color(0x662FE0A0) : null,
      onPressed: onTap,
    );
    return Opacity(opacity: enabled ? 1 : .6, child: button);
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.child, required this.onTap, required this.tooltip, this.cover = false});

  final Widget child;
  final VoidCallback onTap;
  final String tooltip;
  final bool cover;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Semantics(
      button: true,
      label: tooltip,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: tokens.accent.withValues(alpha: .08),
            border: Border.all(color: cover ? tokens.accent : tokens.fieldBorder, width: cover ? 2 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ),
    );
  }
}

/// The throw: fling the memory card up into its constellation to save it.
class _ThrowStage extends StatefulWidget {
  const _ThrowStage({required this.state, required this.cover, required this.onBack, required this.onThrow});

  final MemoryFormState state;
  final dynamic cover;
  final VoidCallback onBack;
  final Future<void> Function() onThrow;

  @override
  State<_ThrowStage> createState() => _ThrowStageState();
}

enum _Phase { idle, ret, flying, landed }

class _ThrowStageState extends State<_ThrowStage> {
  final _sky = SkyController();
  final _images = SkyImages();
  _Phase _phase = _Phase.idle;
  bool _weak = false;
  bool _drag = false;
  Offset _card = Offset.zero;
  Offset _v = Offset.zero;
  Offset _grab = Offset.zero;
  double _rot = 0, _scale = 1, _flyT = 0;
  bool _homed = false;
  final List<(Offset, Duration)> _hist = [];
  final _clock = Stopwatch()..start();
  Duration? _landedAt;
  bool _saveDone = false;

  static const _cl = Offset(200, 210);
  static const _cs = [[-90.0, 20.0], [-30.0, -30.0], [40.0, 0.0], [90.0, 50.0], [10.0, 70.0], [-50.0, 80.0]];
  static const _links = [(0, 1), (1, 2), (2, 3), (2, 4), (4, 5), (5, 0)];

  Offset get _home => _sky.at(Sky.designWidth / 2, 640);
  Offset get _target => _sky.at(_cl.dx + 100, _cl.dy - 50);

  @override
  void initState() {
    super.initState();
    _sky.hints([
      GhostHint(GhostKind.flick, [() => _sky.at(195, 660), () => _sky.at(195, 330)], label: 'fling', when: () => _phase == _Phase.idle),
    ], max: 3);
  }

  @override
  void dispose() {
    _images.dispose();
    _sky.dispose();
    super.dispose();
  }

  bool _onCard(Offset p) => (p.dx - _card.dx).abs() < 90 * _sky.s && (p.dy - _card.dy).abs() < 115 * _sky.s;

  void _down(PointerDownEvent e) {
    if ((_phase == _Phase.idle || _phase == _Phase.ret) && _onCard(e.position)) {
      _drag = true;
      _phase = _Phase.idle;
      _grab = e.position - _card;
      _hist
        ..clear()
        ..add((e.position, _clock.elapsed));
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_drag) return;
    final next = e.position - _grab;
    _rot += ((next.dx - _card.dx) * .02 - _rot) * .3;
    _card = next;
    _hist.add((e.position, _clock.elapsed));
    if (_hist.length > 6) _hist.removeAt(0);
  }

  Future<void> _up(PointerEvent e) async {
    if (!_drag) return;
    _drag = false;
    final a = _hist.first, b = _hist.last;
    final ms = math.max(16, (b.$2 - a.$2).inMilliseconds).toDouble();
    final v = (b.$1 - a.$1) / ms * 16 / _sky.s;
    if (v.dy < -9 && _card.dy < _home.dy + 40 * _sky.s) {
      setState(() {
        _phase = _Phase.flying;
        _flyT = 0;
        _v = v * _sky.s;
      });
      HapticFeedback.lightImpact();
      _sky.ghost?.retire();
      await widget.onThrow();
      if (!mounted) return;
      final s = context.read<MemoryFormCubit>().state;
      if (s.status == MemoryFormStatus.saved) {
        setState(() => _saveDone = true);
      } else {
        // Didn't save: bring the card back.
        setState(() {
          _phase = _Phase.ret;
          _card = _home + Offset(0, 300 * _sky.s);
          _v = Offset(0, -18 * _sky.s);
          _scale = 1;
          _rot = 0;
        });
      }
    } else {
      setState(() {
        _phase = _Phase.ret;
        _v = v * .5 * _sky.s;
        _weak = v.dy < -2;
      });
    }
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt;
    final t = sky.t;
    final u = sky.s;
    final day = sky.day > .5;
    if (!_homed) {
      _card = _home;
      _homed = true;
    }
    final home = _home;
    final target = _target;
    if (_phase == _Phase.ret) {
      _v += (home - _card) * .08;
      _v *= .78;
      _card += _v * dt;
      _rot *= .85;
      if ((_card - home).distance < .5 && _v.distance < .2) _phase = _Phase.idle;
    } else if (_phase == _Phase.flying) {
      _flyT += dt / 60;
      final d = target - _card;
      final dist = math.max(1.0, d.distance);
      final steer = math.min(1.0, _flyT * 1.4);
      _v += (d / dist * 14 * u - _v) * .08 * steer;
      _card += _v * dt;
      _scale = math.max(.04, _scale * .955);
      _rot += .12 * dt;
      sky.particles.add(SkyParticle(_card.dx + (sky.rnd() - .5) * 30 * _scale, _card.dy + (sky.rnd() - .5) * 30 * _scale, -_v.dx * .1, -_v.dy * .1)
        ..life = .8);
      if ((dist < 14 || _scale < .06) && _saveDone) {
        _phase = _Phase.landed;
        _landedAt = _clock.elapsed;
        sky.burst(target, 60, speed: 4);
        HapticFeedback.mediumImpact();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
      } else if (dist < 14 || _scale < .06) {
        _card = target;
        _v = Offset.zero;
      }
    } else if (_phase == _Phase.idle && !_drag) {
      _card = Offset(home.dx, home.dy + math.sin(t * 2) * 4);
      _rot = math.sin(t * 1.3) * .015;
    }

    final lift = ((home.dy - _card.dy) / (400 * u)).clamp(0.0, 1.0);
    final excite = _phase == _Phase.flying ? 1.0 : lift;
    final accent = day ? Sky.dayStar : Sky.mint;
    final pts = [for (final c in _cs) sky.at(_cl.dx + c[0], _cl.dy + c[1])];
    final link = Paint()..color = accent.withValues(alpha: .3 + excite * .4);
    for (final (a, b) in _links) {
      canvas.drawLine(pts[a], pts[b], link);
    }
    for (var i = 0; i < pts.length; i++) {
      drawStar(canvas, pts[i].dx + math.sin(t + i) * excite * 2, pts[i].dy, 2.2 + excite * 1.2, .8 + .2 * math.sin(t * 2 + i), day: sky.day);
    }
    final place = widget.state.place?.name ?? 'Your sky';
    drawSkyText(canvas, place, sky.at(_cl.dx, _cl.dy + 120), Sky.heading(size: 16, color: day ? Sky.dayText : Sky.text, height: 1), alpha: .8);
    if (_phase != _Phase.landed && excite > .05) {
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..color = accent.withValues(alpha: (excite * (.5 + .3 * math.sin(t * 6))).clamp(0.0, 1.0));
      final r = (16 + math.sin(t * 4) * 3) * u;
      for (var i = 0; i < 12; i++) {
        canvas.drawArc(Rect.fromCircle(center: target, radius: r), i * .524, .25, false, ring);
      }
      canvas.drawLine(pts[2], target, Paint()..color = accent.withValues(alpha: excite * .35));
    }
    if (_phase == _Phase.landed && _landedAt != null) {
      final age = math.min(1.0, (_clock.elapsed - _landedAt!).inMilliseconds / 900);
      canvas.drawLine(pts[2], Offset.lerp(pts[2], target, age)!,
          Paint()
            ..strokeWidth = 1.6
            ..color = (day ? Sky.dayStar : Sky.softer).withValues(alpha: .7));
      drawStar(canvas, target.dx, target.dy, 3.4 + (1 - age) * 9, 1, day: sky.day);
      drawSkyText(canvas, widget.state.title, target + Offset(12, -8), Sky.body2(size: 11, weight: FontWeight.w600, color: day ? Sky.dayText : Sky.text),
          align: TextAlign.left, alpha: age, maxWidth: 160);
    }

    if (_phase != _Phase.landed) {
      canvas.save();
      canvas.translate(_card.dx, _card.dy);
      canvas.rotate(_rot);
      canvas.scale(_scale * u);
      drawStar(canvas, 0, 0, 18 * (1 + lift), (.25 + lift * .6 + (_phase == _Phase.flying ? .6 : 0)) * .6, day: sky.day);
      const rect = Rect.fromLTWH(-82, -105, 164, 214);
      canvas.drawRect(rect, Paint()..color = day ? Colors.white : const Color(0xFF0D161E));
      canvas.drawRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = accent.withValues(alpha: .3 + lift * .7));
      const photo = Rect.fromLTWH(-74, -97, 148, 148);
      final image = widget.cover;
      if (image != null) {
        drawCover(canvas, image, photo);
      } else {
        canvas.drawRect(photo, Paint()..color = day ? Sky.dayBgGlow : Sky.bgGlow);
        drawSkyText(canvas, '✦', photo.center + const Offset(0, 10), Sky.body2(size: 30, color: accent));
      }
      drawSkyText(canvas, widget.state.title, const Offset(-74, 72), Sky.heading(size: 15, color: day ? Sky.dayText : Sky.text, height: 1),
          align: TextAlign.left, maxWidth: 148);
      final meta = [
        if (widget.state.memoryDate != null) AppDateFormat.shortDate(widget.state.memoryDate!),
        if (widget.state.place != null) widget.state.place!.name,
      ].join(' · ');
      drawSkyText(canvas, meta, const Offset(-74, 91), Sky.body2(size: 11, color: day ? Sky.dayMuted : Sky.muted), align: TextAlign.left, maxWidth: 148);
      canvas.restore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final s = widget.state;
    final landed = _phase == _Phase.landed;
    final saving = s.isSaving || (_phase == _Phase.flying && !_saveDone);
    return SkyPage(
      controller: _sky,
      layers: [_paint],
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: 'Drag the memory card and throw it up into the sky to save it as a star.',
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _down,
                onPointerMove: _move,
                onPointerUp: _up,
                onPointerCancel: _up,
              ),
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            top: 22,
            child: Row(
              children: [
                if (!landed && !saving) GhostButton.round(symbol: '←', tooltip: 'Back', onPressed: widget.onBack),
                const Spacer(),
                Flexible(
                  child: Text(
                    'NEW MEMORY${s.place == null ? '' : ' · ${s.place!.name.toUpperCase()}'}',
                    overflow: TextOverflow.ellipsis,
                    style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16),
                  ),
                ),
              ],
            ),
          ),
          if (landed)
            Positioned(
              left: 22,
              right: 22,
              top: MediaQuery.sizeOf(context).height * 470 / Sky.designHeight,
              child: Rise(
                child: Column(
                  children: [
                    const SkyHeading(before: 'A new star in\n', accent: 'your sky', size: 40, align: TextAlign.center),
                    const SizedBox(height: 12),
                    Text(
                      s.place == null ? '${s.title} is saved.' : '${s.title} joined ${s.place!.name}.',
                      textAlign: TextAlign.center,
                      style: Sky.body2(size: 14, color: tokens.muted),
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SkyButton(
                          label: 'Open the memory',
                          expand: false,
                          height: 48,
                          onPressed: () => context.pushReplacement(AppRoutes.memoryDetailsPath(s.savedMemoryId!)),
                        ),
                        GhostButton(label: 'See it in your sky', onPressed: () => context.go(AppRoutes.home)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (!landed)
            Positioned(
              left: 0,
              right: 0,
              bottom: 30,
              child: Column(
                children: [
                  if (_phase == _Phase.idle || _phase == _Phase.ret) ...[
                    Text('↑', style: Sky.body2(size: 22, color: tokens.accent)),
                    const SizedBox(height: 6),
                    Text(_weak ? 'Harder!' : 'Fling it up to save', style: Sky.body2(size: 13, color: tokens.body)),
                    const SizedBox(height: 10),
                    SkyLink(label: 'Save without throwing', size: 13, onTap: () async {
                      final cubit = context.read<MemoryFormCubit>();
                      setState(() {
                        _phase = _Phase.flying;
                        _flyT = 0;
                        _v = Offset(0, -14 * _sky.s);
                      });
                      await widget.onThrow();
                      if (!mounted) return;
                      if (cubit.state.status == MemoryFormStatus.saved) {
                        setState(() => _saveDone = true);
                      } else {
                        setState(() {
                          _phase = _Phase.ret;
                          _scale = 1;
                        });
                      }
                    }),
                  ] else if (saving)
                    Text('Saving…', style: Sky.body2(size: 13, color: tokens.body)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
