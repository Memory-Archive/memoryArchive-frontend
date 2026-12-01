import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/helpers/form_status.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/session/app_user.dart';
import '../../domain/repositories/profile_repository.dart';

class EditProfileState {
  const EditProfileState({this.status = FormStatus.idle, this.error});

  final FormStatus status;
  final ApiError? error;
}

/// Edit profile: `PATCH /users/me` with only the fields that changed.
class EditProfileCubit extends Cubit<EditProfileState> {
  EditProfileCubit(this._profile, this.original) : super(const EditProfileState());

  final ProfileRepository _profile;
  final AppUser original;

  Future<void> save({required String username, required String displayName, required String bio}) async {
    if (state.status == FormStatus.submitting) return;

    String? changed(String value, String? before) => value.trim() == (before ?? '').trim() ? null : value;
    final newUsername = changed(username, original.username);
    final newDisplayName = changed(displayName, original.displayName);
    final newBio = changed(bio, original.bio);

    if (newUsername == null && newDisplayName == null && newBio == null) {
      emit(const EditProfileState(status: FormStatus.success));
      return;
    }

    emit(const EditProfileState(status: FormStatus.submitting));
    final result = await _profile.updateMe(username: newUsername, displayName: newDisplayName, bio: newBio);
    if (isClosed) return;
    emit(switch (result) {
      ApiSuccess() => const EditProfileState(status: FormStatus.success),
      ApiFailure(:final error) => EditProfileState(status: FormStatus.failure, error: error),
    });
  }

  void clearError() {
    if (state.error != null) emit(const EditProfileState());
  }
}
