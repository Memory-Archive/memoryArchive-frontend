import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/form_status.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/session/app_user.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/validation/validators.dart';
import '../../domain/repositories/profile_repository.dart';
import '../cubit/edit_profile_cubit.dart';
import '../cubit/profile_photo_cubit.dart';
import '../widgets/profile_avatar.dart';

/// Edit profile: display name, username and bio (`PATCH /users/me`). The
/// email can't be changed here. The camera button changes the profile photo
/// (`PUT /users/me/photo`, DAW-133): it uploads right away, on its own,
/// without waiting for Save.
///
/// A glowing orb carries your initials; it pulses and sends a star into
/// orbit as you type, and its light leans toward your finger.
class EditProfileScreen extends StatelessWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = getIt<SessionManager>().user;
    if (user == null) return SkyPage(child: const Center(child: SkyLoader()));
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => EditProfileCubit(getIt<ProfileRepository>(), user)),
        BlocProvider(create: (_) => ProfilePhotoCubit(getIt<ProfileRepository>(), photoUrl: user.photoUrl)),
      ],
      child: _EditProfileView(user: user),
    );
  }
}

class _EditProfileView extends StatefulWidget {
  const _EditProfileView({required this.user});

  final AppUser user;

  @override
  State<_EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<_EditProfileView> {
  static const int _bioMax = 500;
  static const int _nameMax = 80;

  final _formKey = GlobalKey<FormState>();
  late final _displayName = TextEditingController(text: widget.user.displayName ?? '');
  late final _username = TextEditingController(text: widget.user.username);
  late final _bio = TextEditingController(text: widget.user.bio ?? '');
  late final _email = TextEditingController(text: widget.user.email);
  final _sky = SkyController();
  double _pulse = 0;
  final List<List<double>> _orb = []; // [angle, radius, life]
  late String _ini = _initials(widget.user.nameToShow);

  static const double _cy = 215;

  static String _initials(String v) {
    final s = v.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).map((w) => w[0]).join();
    return s.isEmpty ? '✦' : s.substring(0, math.min(2, s.length)).toUpperCase();
  }

  @override
  void dispose() {
    _displayName.dispose();
    _username.dispose();
    _bio.dispose();
    _email.dispose();
    _scroll.dispose();
    _sky.dispose();
    super.dispose();
  }

  void _typed({bool name = false}) {
    context.read<EditProfileCubit>().clearError();
    _pulse = name ? 1 : math.max(_pulse, .6);
    _orb.add([_sky.rnd() * 6.28, (name ? 70 : 60) + _sky.rnd() * (name ? 20 : 30), 1]);
    if (name) {
      setState(() => _ini = _initials(_displayName.text.trim().isEmpty ? _username.text : _displayName.text));
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    context.read<EditProfileCubit>().save(
          username: _username.text,
          displayName: _displayName.text,
          bio: _bio.text,
        );
  }

  Future<void> _changePhoto() async {
    final cubit = context.read<ProfilePhotoCubit>();
    if (cubit.state.isUploading) return;
    final tokens = SkyTokens.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: tokens.day ? Colors.white : const Color(0xF20D161E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassRow(title: '◫  Choose from your photos', onTap: () => Navigator.of(sheet).pop('gallery')),
              const SizedBox(height: 8),
              GlassRow(title: '◉  Take a photo', onTap: () => Navigator.of(sheet).pop('camera')),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    _pulse = 1;
    await cubit.pick(fromCamera: choice == 'camera');
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt, t = sky.t, u = sky.s;
    final c = Offset(size.width / 2, sky.at(0, _cy).dy - (_scroll.hasClients ? _scroll.offset : 0));
    final col = sky.day > .5 ? Sky.dayStar : Sky.mint;
    _pulse *= math.pow(.92, dt).toDouble();
    final p = sky.pointer;
    var o = Offset.zero;
    if (p != null) {
      final d = p - c;
      final look = math.min(1.0, 120 / (d.distance + 1));
      o = d / (d.distance + 1) * 6 * look;
    }
    final r = (54 + _pulse * 10 + math.sin(t * 2) * 2) * u;
    canvas.drawCircle(
        c,
        r * 2.2,
        Paint()
          ..shader = RadialGradient(
            center: Alignment(o.dx / (r * 2.2), o.dy / (r * 2.2)),
            colors: [col.withValues(alpha: .9), col.withValues(alpha: .36), col.withValues(alpha: 0)],
            stops: const [0, .35, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r * 2.2)));
    for (var i = 0; i < 5; i++) {
      final a = t * .6 + i * 1.256;
      drawStar(canvas, c.dx + math.cos(a) * (r + 22 * u), c.dy + math.sin(a) * (r + 22 * u) * .4, 1.3, .7, day: sky.day);
    }
    for (var i = _orb.length - 1; i >= 0; i--) {
      final o = _orb[i];
      o[0] += .05 * dt;
      o[2] -= .012 * dt;
      if (o[2] <= 0) {
        _orb.removeAt(i);
        continue;
      }
      drawStar(canvas, c.dx + math.cos(o[0]) * o[1] * u, c.dy + math.sin(o[0]) * o[1] * u, 1.6, o[2], day: sky.day);
    }
  }

  final _scroll = ScrollController();

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final h = MediaQuery.sizeOf(context).height;
    return BlocConsumer<EditProfileCubit, EditProfileState>(
      listener: (context, state) {
        if (state.status == FormStatus.success) {
          showSkyToast(context, 'Profile saved.');
          context.canPop() ? context.pop() : context.go(AppRoutes.profile);
        }
      },
      builder: (context, state) {
        final error = state.error;
        final saving = state.status == FormStatus.submitting;
        return SkyPage(
          controller: _sky,
          layers: [_paint],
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
                      onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.profile),
                    ),
                    const Spacer(),
                    saving
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : SkyLink(label: 'Save', weight: FontWeight.w700, onTap: _save),
                  ],
                ),
                const SizedBox(height: 16),
                const SkyHeading(before: 'Edit ', accent: 'profile', size: 36),
                SizedBox(
                  height: math.max(200, h * 340 / Sky.designHeight - 130),
                  child: Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        BlocBuilder<ProfilePhotoCubit, ProfilePhotoState>(
                          builder: (context, photo) => Semantics(
                            button: true,
                            label: 'Your profile picture. Change photo',
                            child: GestureDetector(
                              onTap: _changePhoto,
                              child: ProfileAvatar(
                                size: 108,
                                initials: _ini,
                                initialsSize: 40,
                                photoUrl: photo.photoUrl,
                                preview: photo.preview,
                                progress: photo.isUploading ? photo.progress : null,
                                glow: .53,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: -12,
                          bottom: -8,
                          child: Tooltip(
                            message: 'Change photo',
                            child: GestureDetector(
                              onTap: _changePhoto,
                              child: Container(
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: tokens.accent,
                                  border: Border.all(color: tokens.day ? Colors.white : Sky.bg, width: 2),
                                ),
                                child: Icon(Icons.photo_camera_outlined, size: 18, color: tokens.day ? Colors.white : Sky.onMint),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const _PhotoStatus(),
                SkyField(
                  label: 'Name',
                  controller: _displayName,
                  hint: 'Sara Hassan',
                  maxLength: _nameMax,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  serverError: error?.messageFor('displayName'),
                  onChanged: (_) => _typed(name: true),
                ),
                const SizedBox(height: 12),
                SkyField(
                  label: 'Username',
                  controller: _username,
                  hint: 'sara.h',
                  helper: '3 to 30 characters: letters, numbers, dots and underscores',
                  textInputAction: TextInputAction.next,
                  validator: Validators.compose([
                    Validators.required('Enter a username'),
                    Validators.username(),
                  ]),
                  serverError: error?.messageFor('username'),
                  onChanged: (_) => _typed(name: _displayName.text.trim().isEmpty),
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder(
                  valueListenable: _bio,
                  builder: (context, value, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SkyField(
                        label: 'Bio',
                        controller: _bio,
                        hint: 'Collecting the small moments.',
                        maxLength: _bioMax,
                        maxLines: 4,
                        minLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        serverError: error?.messageFor('bio'),
                        onChanged: (_) => _typed(),
                      ),
                      const SizedBox(height: 4),
                      Text('${value.text.length} / $_bioMax', textAlign: TextAlign.right, style: Sky.body2(size: 12, color: tokens.muted)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SkyField(
                  label: 'Email',
                  controller: _email,
                  readOnly: true,
                  helper: "Your email can't be changed here.",
                  autovalidate: false,
                ),
                if (error != null && error.fieldErrors.isEmpty) ...[
                  const SizedBox(height: 16),
                  SkyErrorNote(error.message),
                ],
                const SizedBox(height: 20),
                SkyButton(label: 'Save', loading: saving, onPressed: _save),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Under the profile picture: upload progress, or the error with "Try again".
/// Shows a toast when the new photo is saved.
class _PhotoStatus extends StatelessWidget {
  const _PhotoStatus();

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocConsumer<ProfilePhotoCubit, ProfilePhotoState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, state) {
        if (state.status == PhotoUploadStatus.success) showSkyToast(context, 'Profile photo updated.');
      },
      builder: (context, state) {
        final cubit = context.read<ProfilePhotoCubit>();
        final error = state.error;
        final Widget child;
        if (state.isUploading) {
          child = Text(
            'Uploading photo… ${(state.progress * 100).round()}%',
            textAlign: TextAlign.center,
            style: Sky.body2(size: 13, color: tokens.muted),
          );
        } else if (state.status == PhotoUploadStatus.failure && error != null) {
          final retryable = cubit.canRetry && !error.isNotImplemented && error.type != ApiErrorType.validation;
          child = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SkyErrorNote(error.message),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (retryable) ...[
                    SkyLink(label: 'Try again', weight: FontWeight.w700, onTap: cubit.retry),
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
        return AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: Padding(
            padding: EdgeInsets.only(bottom: state.isUploading || error != null ? 14 : 0),
            child: child,
          ),
        );
      },
    );
  }
}
