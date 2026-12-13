import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/repositories/profile_repository.dart';

enum PhotoUploadStatus { idle, uploading, success, failure }

class ProfilePhotoState {
  const ProfilePhotoState({
    this.status = PhotoUploadStatus.idle,
    this.photoUrl,
    this.preview,
    this.progress = 0,
    this.error,
  });

  final PhotoUploadStatus status;

  /// The saved photo on the server (null = no photo, show initials).
  final String? photoUrl;

  /// The photo the user just picked, shown straight away while it uploads,
  /// and kept after success so the new photo appears without a reload.
  final Uint8List? preview;

  /// 0 to 1 while uploading.
  final double progress;
  final ApiError? error;

  bool get isUploading => status == PhotoUploadStatus.uploading;
}

/// Profile photo (DAW-133): pick from the gallery or camera, preview it,
/// upload it with `PUT /users/me/photo` showing progress, and keep the new
/// `photoUrl`. If the upload fails the old photo comes back and [retry]
/// sends the same photo again.
class ProfilePhotoCubit extends Cubit<ProfilePhotoState> {
  ProfilePhotoCubit(this._profile, {PhotoPicker? picker, String? photoUrl})
      : _picker = picker ?? PhotoPicker(),
        super(ProfilePhotoState(photoUrl: photoUrl));

  /// Same limits the backend checks (DAW-69).
  static const int maxBytes = 5 * 1024 * 1024;
  static const Set<String> allowedTypes = {'image/jpeg', 'image/png', 'image/webp'};

  final ProfileRepository _profile;
  final PhotoPicker _picker;
  PickedPhoto? _lastPhoto;

  bool get canRetry => _lastPhoto != null && state.status == PhotoUploadStatus.failure;

  /// Opens the camera or gallery; uploads the photo if the user picks one.
  Future<void> pick({required bool fromCamera}) async {
    if (state.isUploading) return;
    final PickedPhoto? photo;
    try {
      photo = await _picker.pickProfilePhoto(fromCamera: fromCamera);
    } catch (exception) {
      // Usually a denied camera or photos permission.
      if (kDebugMode) debugPrint('Photo picker failed: $exception');
      if (isClosed) return;
      _lastPhoto = null; // nothing to retry
      emit(_failed(ApiError(
        type: ApiErrorType.unknown,
        message: fromCamera
            ? "Couldn't open the camera. Check that Dawenha may use it in your phone's settings."
            : "Couldn't open your photos. Check that Dawenha may use them in your phone's settings.",
      )));
      return;
    }
    if (photo == null || isClosed) return; // Cancelled.
    await upload(photo);
  }

  Future<void> upload(PickedPhoto photo) async {
    if (state.isUploading) return;
    _lastPhoto = photo;

    final problem = validate(photo);
    if (problem != null) {
      emit(_failed(ApiError(type: ApiErrorType.validation, message: problem)));
      return;
    }

    emit(ProfilePhotoState(
      status: PhotoUploadStatus.uploading,
      photoUrl: state.photoUrl,
      preview: photo.bytes,
    ));

    final result = await _profile.uploadPhoto(photo, onProgress: (progress) {
      if (isClosed || !state.isUploading) return;
      emit(ProfilePhotoState(
        status: PhotoUploadStatus.uploading,
        photoUrl: state.photoUrl,
        preview: state.preview,
        progress: progress,
      ));
    });
    if (isClosed) return;

    emit(switch (result) {
      ApiSuccess(:final data) => ProfilePhotoState(
          status: PhotoUploadStatus.success,
          photoUrl: data.photoUrl,
          preview: photo.bytes,
          progress: 1,
        ),
      ApiFailure(:final error) => _failed(error),
    });
  }

  Future<void> retry() async {
    final photo = _lastPhoto;
    if (photo != null) await upload(photo);
  }

  void clearError() {
    if (state.status == PhotoUploadStatus.failure) {
      emit(ProfilePhotoState(photoUrl: state.photoUrl, preview: _savedPreview));
    }
  }

  /// A message if the photo can't be sent, otherwise null.
  static String? validate(PickedPhoto photo) {
    if (!allowedTypes.contains(photo.mimeType.toLowerCase())) {
      return 'Use a JPG, PNG or WebP photo.';
    }
    if (photo.sizeBytes > maxBytes) return 'This photo is too big. Choose one under 5 MB.';
    if (photo.sizeBytes == 0) return "This photo couldn't be read. Try another one.";
    return null;
  }

  /// The preview of the last photo that uploaded successfully, if any.
  Uint8List? _savedPreview;

  ProfilePhotoState _failed(ApiError error) => ProfilePhotoState(
        status: PhotoUploadStatus.failure,
        photoUrl: state.photoUrl,
        preview: _savedPreview, // back to the photo that's really saved
        error: error,
      );

  @override
  void onChange(Change<ProfilePhotoState> change) {
    super.onChange(change);
    if (change.nextState.status == PhotoUploadStatus.success) _savedPreview = change.nextState.preview;
  }
}
