import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/form_status.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/session/app_user.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/validation/validators.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/repositories/profile_repository.dart';
import '../cubit/edit_profile_cubit.dart';

/// Edit profile: display name, username and bio (`PATCH /users/me`). The
/// email can't be changed here. Profile photos aren't in the backend yet.
class EditProfileScreen extends StatelessWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = getIt<SessionManager>().user;
    if (user == null) return const Scaffold(body: AppLoader());
    return BlocProvider(
      create: (_) => EditProfileCubit(getIt<ProfileRepository>(), user),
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

  @override
  void dispose() {
    _displayName.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    context.read<EditProfileCubit>().save(
          username: _username.text,
          displayName: _displayName.text,
          bio: _bio.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return BlocConsumer<EditProfileCubit, EditProfileState>(
      listener: (context, state) {
        if (state.status == FormStatus.success) {
          showAppSnackBar(context, 'Profile saved.');
          context.canPop() ? context.pop() : context.go(AppRoutes.profile);
        }
      },
      builder: (context, state) {
        final error = state.error;
        final cubit = context.read<EditProfileCubit>();
        return Scaffold(
          body: SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                children: [
                  FormHeader(
                    title: 'Edit profile',
                    saving: state.status == FormStatus.submitting,
                    onCancel: () => context.canPop() ? context.pop() : context.go(AppRoutes.profile),
                    onSave: _save,
                  ),
                  AppGap.h20,
                  Center(
                    child: Container(
                      width: 84,
                      height: 84,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: AppColors.green, shape: BoxShape.circle),
                      child: Text(widget.user.initial, style: AppTextStyles.display(size: 36, color: AppColors.card)),
                    ),
                  ),
                  AppGap.h6,
                  Center(
                    child: Text(
                      'Profile photos are coming soon',
                      style: AppTextStyles.body(size: 12, color: palette.muted),
                    ),
                  ),
                  AppGap.h20,
                  AppTextField(
                    label: 'Display name',
                    controller: _displayName,
                    hint: 'Sara Hassan',
                    maxLength: _nameMax,
                    textInputAction: TextInputAction.next,
                    serverError: error?.messageFor('displayName'),
                    onChanged: (_) => cubit.clearError(),
                  ),
                  AppGap.h16,
                  AppTextField(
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
                    onChanged: (_) => cubit.clearError(),
                  ),
                  AppGap.h16,
                  ValueListenableBuilder(
                    valueListenable: _bio,
                    builder: (context, value, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppTextField(
                          label: 'Bio',
                          controller: _bio,
                          hint: 'collecting sunsets since 2019',
                          maxLength: _bioMax,
                          serverError: error?.messageFor('bio'),
                          onChanged: (_) => cubit.clearError(),
                        ),
                        AppGap.h4,
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            '${value.text.length} / $_bioMax',
                            style: AppTextStyles.body(size: 12, color: palette.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppGap.h16,
                  Text('Email', style: AppTextStyles.label()),
                  AppGap.h6,
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                    decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(AppRadii.field),
                      border: Border.all(color: palette.line, width: 1.5),
                    ),
                    child: Text(widget.user.email, style: AppTextStyles.body(size: 16, color: palette.muted)),
                  ),
                  if (error != null && error.fieldErrors.isEmpty) ...[
                    AppGap.h16,
                    FormErrorBanner(message: error.message),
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
