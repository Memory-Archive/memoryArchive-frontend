import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/entities/place.dart';
import '../../domain/entities/place_cover.dart';
import '../../domain/repositories/places_repository.dart';

/// idle → preview (photo picked, waiting for "Upload") → uploading →
/// success, or failure (the old cover stays).
/// Removing: idle → removing → removed, or failure (the cover stays).
enum CoverUploadStatus { idle, preview, uploading, success, failure, removing, removed }

class PlaceCoverState {
  const PlaceCoverState({
    this.status = CoverUploadStatus.idle,
    this.photo,
    this.progress = 0,
    this.savedPlace,
    this.error,
    this.waitingToRetry = false,
  });

  final CoverUploadStatus status;

  /// The photo being previewed or uploaded. After a success it stays, so
  /// it can be shown while the new cover's URL loads.
  final PickedPhoto? photo;

  /// 0 to 1 while uploading.
  final double progress;

  /// After a success or a removal: the saved place with its new `coverUrl`
  /// (null once removed).
  final SavedPlace? savedPlace;
  final ApiError? error;

  /// After a 503 (or 429): true until the server's `Retry-After` has passed,
  /// so "Try again" doesn't hit the busy record again straight away.
  final bool waitingToRetry;

  bool get isPreview => status == CoverUploadStatus.preview;
  bool get isUploading => status == CoverUploadStatus.uploading;
  bool get isRemoving => status == CoverUploadStatus.removing;
  bool get isFailure => status == CoverUploadStatus.failure;
}

/// Saved place cover photo (DAW-144): pick from the gallery or camera,
/// check it against the backend's limits ([PlaceCover]), preview it, then
/// upload it with `PUT /saved-places/:id/cover` showing progress. Nothing is
/// sent until [confirm]. If the upload fails the old cover stays and [retry]
/// sends the same photo again.
class PlaceCoverCubit extends Cubit<PlaceCoverState> {
  PlaceCoverCubit(this._places, this.savedPlaceId, {PhotoPicker? picker})
      : _picker = picker ?? PhotoPicker(),
        super(const PlaceCoverState());

  /// The longest `Retry-After` honoured, so an odd header can't lock
  /// "Try again" for minutes. The backend sends 5 seconds.
  static const Duration maxRetryWait = Duration(seconds: 30);

  final PlacesRepository _places;
  final PhotoPicker _picker;
  final String savedPlaceId;
  PickedPhoto? _lastPhoto;
  bool _picking = false;
  Timer? _retryTimer;

  /// True while the picker is open or a photo is being previewed or
  /// uploaded: a second pick is ignored until it's done.
  bool get isBusy => _picking || state.isPreview || state.isUploading || state.isRemoving;

  /// The failure is one "Try again" can fix: a connection or server
  /// problem, not a photo the server refused or a place that's gone.
  bool get isRetryable {
    final error = state.error;
    if (!state.isFailure || error == null || _lastPhoto == null) return false;
    if (error.statusCode == 413) return false;
    return switch (error.type) {
      ApiErrorType.validation ||
      ApiErrorType.notImplemented ||
      ApiErrorType.notFound ||
      ApiErrorType.unauthorized ||
      ApiErrorType.forbidden ||
      ApiErrorType.cancelled =>
        false,
      _ => true,
    };
  }

  /// "Try again" can be pressed now (retryable, and no wait left).
  bool get canRetry => isRetryable && !state.waitingToRetry;

  /// Opens the camera or gallery. Cancelling changes nothing. A photo the
  /// backend would refuse is rejected here, before any upload.
  Future<void> pick({required bool fromCamera}) async {
    if (isBusy) return;
    _picking = true;
    final PickedPhoto? photo;
    try {
      photo = await _picker.pickCoverPhoto(fromCamera: fromCamera);
    } catch (exception) {
      // Usually a denied camera or photos permission. The exception text
      // never holds the photo itself.
      if (kDebugMode) debugPrint('Cover picker failed: ${exception.runtimeType}');
      if (isClosed) return;
      _fail(ApiError(type: ApiErrorType.unknown, message: _pickerProblem(fromCamera)), lastPhoto: null);
      return;
    } finally {
      _picking = false;
    }
    if (photo == null || isClosed) return; // Cancelled.
    choose(photo);
  }

  /// Shows [photo] for confirmation, or explains why it can't be used.
  /// Nothing is uploaded until [confirm].
  void choose(PickedPhoto photo) {
    if (isClosed || state.isPreview || state.isUploading) return;
    final problem = PlaceCover.validate(photo);
    if (problem != null) {
      _fail(ApiError(type: ApiErrorType.validation, message: problem), lastPhoto: null);
      return;
    }
    _retryTimer?.cancel();
    emit(PlaceCoverState(status: CoverUploadStatus.preview, photo: photo));
  }

  /// "Cancel" on the preview: nothing is uploaded.
  void cancelPreview() {
    if (state.isPreview) emit(const PlaceCoverState());
  }

  /// "Upload cover" on the preview.
  Future<void> confirm() async {
    final photo = state.photo;
    if (!state.isPreview || photo == null) return;
    await _upload(photo);
  }

  Future<void> retry() async {
    final photo = _lastPhoto;
    if (canRetry && photo != null) await _upload(photo);
  }

  /// "Remove cover photo": `DELETE /saved-places/:id/cover`. If it fails
  /// the cover stays.
  Future<void> remove() async {
    if (isBusy) return;
    _retryTimer?.cancel();
    _lastPhoto = null;
    emit(const PlaceCoverState(status: CoverUploadStatus.removing));
    final result = await _places.removeCover(savedPlaceId);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess(:final data):
        emit(PlaceCoverState(status: CoverUploadStatus.removed, savedPlace: data));
      case ApiFailure(:final error):
        _fail(error, lastPhoto: null);
    }
  }

  void clearError() {
    if (!state.isFailure) return;
    _retryTimer?.cancel();
    emit(const PlaceCoverState());
  }

  Future<void> _upload(PickedPhoto photo) async {
    if (state.isUploading) return;
    _retryTimer?.cancel();
    _lastPhoto = photo;
    emit(PlaceCoverState(status: CoverUploadStatus.uploading, photo: photo));

    final result = await _places.uploadCover(savedPlaceId, photo, onProgress: (progress) {
      if (isClosed || !state.isUploading || progress <= state.progress) return;
      emit(PlaceCoverState(status: CoverUploadStatus.uploading, photo: photo, progress: progress));
    });
    if (isClosed) return;

    switch (result) {
      case ApiSuccess(:final data):
        emit(PlaceCoverState(status: CoverUploadStatus.success, photo: photo, progress: 1, savedPlace: data));
      case ApiFailure(:final error):
        _fail(error, lastPhoto: photo);
    }
  }

  void _fail(ApiError error, {required PickedPhoto? lastPhoto}) {
    _retryTimer?.cancel();
    _lastPhoto = lastPhoto;
    final wait = _retryWait(error);
    emit(PlaceCoverState(status: CoverUploadStatus.failure, error: error, waitingToRetry: wait != null));
    if (wait == null) return;
    _retryTimer = Timer(wait, () {
      if (isClosed || !state.isFailure || !state.waitingToRetry) return;
      emit(PlaceCoverState(status: CoverUploadStatus.failure, error: state.error));
    });
  }

  static Duration? _retryWait(ApiError error) {
    final wait = error.retryAfter;
    if (wait == null || wait <= Duration.zero) return null;
    return wait > maxRetryWait ? maxRetryWait : wait;
  }

  static String _pickerProblem(bool fromCamera) {
    if (kIsWeb) {
      return fromCamera
          ? "Couldn't open the camera. Check that this site may use it in your browser's settings."
          : "Couldn't open your photos. Please try again.";
    }
    return fromCamera
        ? "Couldn't open the camera. Check that Layaly may use it in your phone's settings."
        : "Couldn't open your photos. Check that Layaly may use them in your phone's settings.";
  }

  @override
  Future<void> close() {
    _retryTimer?.cancel();
    return super.close();
  }
}
