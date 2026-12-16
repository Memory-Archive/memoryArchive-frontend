import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';

enum PlaceFormStatus { loading, ready, saving, saved, loadFailed }

class PlaceFormState {
  const PlaceFormState({
    this.status = PlaceFormStatus.ready,
    this.existing,
    this.latitude,
    this.longitude,
    this.placeStatus = PlaceStatus.visited,
    this.error,
    this.message,
    this.savedId,
    this.createdPlace,
  });

  final PlaceFormStatus status;

  /// The place created in memory mode, handed back to New memory.
  final Place? createdPlace;

  /// Set on Edit place.
  final SavedPlace? existing;
  final double? latitude;
  final double? longitude;
  final PlaceStatus placeStatus;
  final ApiError? error;
  final String? message;
  final String? savedId;

  bool get hasLocation => latitude != null && longitude != null;

  PlaceFormState copyWith({
    PlaceFormStatus? status,
    SavedPlace? existing,
    double? latitude,
    double? longitude,
    PlaceStatus? placeStatus,
    ApiError? error,
    String? message,
    String? savedId,
    Place? createdPlace,
  }) =>
      PlaceFormState(
        createdPlace: createdPlace ?? this.createdPlace,
        status: status ?? this.status,
        existing: existing ?? this.existing,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        placeStatus: placeStatus ?? this.placeStatus,
        error: error,
        message: message,
        savedId: savedId ?? this.savedId,
      );
}

/// Add place: `POST /places` + `POST /saved-places`.
/// Edit place: `PATCH /saved-places/:id` (status and note only; a place's
/// name and position are shared with everyone, so they can't be changed).
///
/// Memory mode ([forMemory]): `POST /places` only, so a new memory can point
/// at the place even while `/saved-places` isn't on the server.
class PlaceFormCubit extends Cubit<PlaceFormState> {
  PlaceFormCubit(this._places, {this.savedPlaceId, this.forMemory = false})
      : super(PlaceFormState(status: savedPlaceId == null ? PlaceFormStatus.ready : PlaceFormStatus.loading));

  final PlacesRepository _places;
  final String? savedPlaceId;
  final bool forMemory;

  bool get isEditing => savedPlaceId != null;

  Future<void> start() async {
    if (!isEditing) return;
    final result = await _places.getSavedPlace(savedPlaceId!);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess(:final data):
        emit(PlaceFormState(
          existing: data,
          latitude: data.place.latitude,
          longitude: data.place.longitude,
          placeStatus: data.status,
        ));
      case ApiFailure(:final error):
        emit(state.copyWith(status: PlaceFormStatus.loadFailed, error: error));
    }
  }

  void setStatus(PlaceStatus status) => emit(state.copyWith(placeStatus: status));

  void setLocation(double latitude, double longitude) =>
      emit(state.copyWith(latitude: latitude, longitude: longitude));

  /// [providerPlaceId] is the OpenStreetMap id of the place under the pin,
  /// and [placeId] its id when it's already in our database; both only when
  /// it was found on the map and not renamed.
  Future<void> save({required String name, String? address, String? notes, String? providerPlaceId, String? placeId}) async {
    if (state.status == PlaceFormStatus.saving) return;
    if (!isEditing && !state.hasLocation) {
      emit(state.copyWith(message: 'Move the map to the spot first.'));
      return;
    }
    final provider = providerPlaceId == null ? null : 'osm';
    emit(state.copyWith(status: PlaceFormStatus.saving));

    if (forMemory && !isEditing && placeId != null) {
      // Already in our database: New memory just needs its id.
      final place = Place(id: placeId, name: name.trim(), address: address, latitude: state.latitude!, longitude: state.longitude!);
      emit(state.copyWith(status: PlaceFormStatus.saved, savedId: placeId, createdPlace: place));
      return;
    }

    if (forMemory && !isEditing) {
      final created = await _places.createPlace(PlaceInput(
        name: name,
        address: address,
        latitude: state.latitude!,
        longitude: state.longitude!,
        provider: provider,
        providerPlaceId: providerPlaceId,
      ));
      if (isClosed) return;
      switch (created) {
        case ApiSuccess(:final data):
          emit(state.copyWith(status: PlaceFormStatus.saved, savedId: data.id, createdPlace: data));
        case ApiFailure(:final error):
          emit(state.copyWith(status: PlaceFormStatus.ready, error: error));
      }
      return;
    }

    final result = isEditing
        ? await _places.updateSavedPlace(savedPlaceId!, status: state.placeStatus, notes: notes)
        : await _places.addPlace(NewPlaceInput(
            name: name,
            address: address,
            latitude: state.latitude!,
            longitude: state.longitude!,
            status: state.placeStatus,
            notes: notes,
            provider: provider,
            providerPlaceId: providerPlaceId,
            placeId: placeId,
          ));
    if (isClosed) return;
    switch (result) {
      case ApiSuccess(:final data):
        emit(state.copyWith(status: PlaceFormStatus.saved, savedId: data.id));
      case ApiFailure(:final error):
        emit(state.copyWith(
          status: PlaceFormStatus.ready,
          error: error,
          message: error.isNotImplemented
              ? "Saving places to your list isn't on the server yet."
              : (error.type == ApiErrorType.conflict ? 'This place is already in your list.' : null),
        ));
    }
  }

  Future<bool> remove() async {
    if (!isEditing) return false;
    final result = await _places.removeSavedPlace(savedPlaceId!);
    if (isClosed) return false;
    if (result case ApiFailure(:final error)) {
      emit(state.copyWith(message: error.message));
      return false;
    }
    return true;
  }
}
