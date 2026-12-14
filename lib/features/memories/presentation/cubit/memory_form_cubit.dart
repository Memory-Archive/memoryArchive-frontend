import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/helpers/date_format.dart';
import '../../../../core/media/photo_metadata.dart';
import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../places/domain/entities/place.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../../data/local/memory_drafts_store.dart';
import '../../domain/entities/memory.dart';
import '../../domain/repositories/memories_repository.dart';

/// The place picked for a memory (a `places.id`, which is what
/// `memories.place_id` points to).
class ChosenPlace {
  const ChosenPlace({required this.id, required this.name, this.subtitle});

  factory ChosenPlace.fromPlace(Place place, {String? subtitle}) =>
      ChosenPlace(id: place.id, name: place.name, subtitle: subtitle ?? place.address);

  final String id;
  final String name;
  final String? subtitle;
}

/// "Date and place found in your photo": not shown, waiting for an answer,
/// filled in, or dismissed.
enum PhotoSuggestion { none, ask, used, dismissed }

enum MemoryFormStatus { loading, ready, saving, saved, loadFailed }

class MemoryFormState {
  const MemoryFormState({
    this.status = MemoryFormStatus.ready,
    this.photos = const [],
    this.existingPhotos = const [],
    this.existingPhotoIds = const [],
    this.coverIndex = 0,
    this.title = '',
    this.description = '',
    this.memoryDate,
    this.memoryTime,
    this.place,
    this.suggestion = PhotoSuggestion.none,
    this.suggestionMetadata,
    this.draftSavedAt,
    this.error,
    this.savedMemoryId,
    this.photosNotUploaded = false,
    this.photoChangesFailed = false,
    this.message,
    this.visibility = 'private',
  });

  final MemoryFormStatus status;

  /// New photos picked on this device.
  final List<PickedPhoto> photos;

  /// Photos already on the server (Edit memory).
  final List<String> existingPhotos;

  /// Server ids of [existingPhotos], same order. Empty when the server sent
  /// none (mock mode): photo changes on Edit are then not sent.
  final List<String> existingPhotoIds;

  /// Index into [allPhotoCount]: existing photos first, then new ones.
  final int coverIndex;
  final String title;
  final String description;
  final DateTime? memoryDate;

  /// "HH:MM" or null.
  final String? memoryTime;
  final ChosenPlace? place;
  final PhotoSuggestion suggestion;
  final PhotoMetadata? suggestionMetadata;
  final DateTime? draftSavedAt;
  final ApiError? error;
  final String? savedMemoryId;

  /// True when the memory was saved but its photos couldn't be uploaded
  /// (the server has no photo upload yet).
  final bool photosNotUploaded;

  /// True when the memory was saved but removing a photo or changing the
  /// cover on Edit failed.
  final bool photoChangesFailed;

  /// One-off message for a snack bar.
  final String? message;

  /// `private` or `friends`. New memory starts with the default from
  /// Settings → Privacy and sends it on `POST /memories`.
  final String visibility;

  static const int maxPhotos = 10;

  int get allPhotoCount => existingPhotos.length + photos.length;
  bool get canAddPhotos => allPhotoCount < maxPhotos;
  bool get canSave => title.trim().isNotEmpty && memoryDate != null && status != MemoryFormStatus.saving;
  bool get isSaving => status == MemoryFormStatus.saving;

  MemoryFormState copyWith({
    MemoryFormStatus? status,
    List<PickedPhoto>? photos,
    List<String>? existingPhotos,
    List<String>? existingPhotoIds,
    int? coverIndex,
    String? title,
    String? description,
    DateTime? memoryDate,
    String? memoryTime,
    bool clearTime = false,
    ChosenPlace? place,
    bool clearPlace = false,
    PhotoSuggestion? suggestion,
    PhotoMetadata? suggestionMetadata,
    DateTime? draftSavedAt,
    ApiError? error,
    String? savedMemoryId,
    bool? photosNotUploaded,
    bool? photoChangesFailed,
    String? message,
    String? visibility,
  }) =>
      MemoryFormState(
        status: status ?? this.status,
        photos: photos ?? this.photos,
        existingPhotos: existingPhotos ?? this.existingPhotos,
        existingPhotoIds: existingPhotoIds ?? this.existingPhotoIds,
        coverIndex: coverIndex ?? this.coverIndex,
        title: title ?? this.title,
        description: description ?? this.description,
        memoryDate: memoryDate ?? this.memoryDate,
        memoryTime: clearTime ? null : (memoryTime ?? this.memoryTime),
        place: clearPlace ? null : (place ?? this.place),
        suggestion: suggestion ?? this.suggestion,
        suggestionMetadata: suggestionMetadata ?? this.suggestionMetadata,
        draftSavedAt: draftSavedAt ?? this.draftSavedAt,
        error: error,
        savedMemoryId: savedMemoryId ?? this.savedMemoryId,
        photosNotUploaded: photosNotUploaded ?? this.photosNotUploaded,
        photoChangesFailed: photoChangesFailed ?? this.photoChangesFailed,
        message: message,
        visibility: visibility ?? this.visibility,
      );
}

/// New memory and Edit memory.
///
/// * New memory auto-saves a draft on this phone as the user types.
/// * Photos are read for EXIF date and GPS; the place is looked up with
///   `GET /places?lat&lng` (nearest place within 1 km).
/// * Save: `POST /memories` or `PATCH /memories/:id`, then new photos go to
///   `POST /memories/:id/media`. On Edit, photos removed in the form are
///   deleted (`DELETE /media/:id`) and a changed cover is sent
///   (`PUT /media/:id/cover`).
class MemoryFormCubit extends Cubit<MemoryFormState> {
  MemoryFormCubit({
    required MemoriesRepository memories,
    required PlacesRepository places,
    required MemoryDraftsStore drafts,
    PhotoPicker? picker,
    this.memoryId,
    String? draftId,
    ChosenPlace? initialPlace,
    String defaultVisibility = 'private',
  })  : _memories = memories,
        _places = places,
        _drafts = drafts,
        _picker = picker ?? PhotoPicker(),
        _draftId = draftId ?? MemoryDraftsStore.newId(),
        super(MemoryFormState(
          status: memoryId == null ? MemoryFormStatus.ready : MemoryFormStatus.loading,
          place: initialPlace,
          visibility: defaultVisibility,
        ));

  final MemoriesRepository _memories;
  final PlacesRepository _places;
  final MemoryDraftsStore _drafts;
  final PhotoPicker _picker;

  /// Set when editing a saved memory.
  final String? memoryId;
  final String _draftId;
  Timer? _autosave;

  /// Edit memory: the photo ids as loaded, cover first. Compared on save to
  /// find removed photos and a changed cover.
  List<String> _loadedPhotoIds = const [];

  bool get isEditing => memoryId != null;
  String get draftId => _draftId;

  /// Edit memory: loads the saved memory. New memory: reopens a draft if
  /// one was passed in.
  Future<void> start() async {
    if (!isEditing) {
      final draft = _drafts.byId(_draftId);
      if (draft != null) {
        final photos = <PickedPhoto>[];
        for (final path in draft.photoPaths) {
          final photo = await _loadDraftPhoto(path);
          if (photo != null) photos.add(photo);
        }
        if (isClosed) return;
        emit(state.copyWith(
          title: draft.title,
          description: draft.description,
          memoryDate: draft.memoryDate,
          memoryTime: draft.memoryTime,
          place: draft.placeId == null ? null : ChosenPlace(id: draft.placeId!, name: draft.placeName ?? 'Place'),
          photos: photos,
          draftSavedAt: draft.updatedAt,
        ));
      }
      return;
    }

    emit(state.copyWith(status: MemoryFormStatus.loading));
    final result = await _memories.getById(memoryId!);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess(:final data):
        _loadedPhotoIds = data.photoIds.length == data.photos.length ? data.photoIds : const [];
        emit(MemoryFormState(
          title: data.title,
          description: data.description ?? '',
          memoryDate: data.memoryDate,
          memoryTime: data.memoryTime,
          existingPhotos: data.photos,
          existingPhotoIds: _loadedPhotoIds,
          visibility: data.visibility,
          place: data.placeId == null
              ? null
              : ChosenPlace(id: data.placeId!, name: data.placeName ?? 'Place', subtitle: data.placeAddress),
        ));
      case ApiFailure(:final error):
        emit(state.copyWith(status: MemoryFormStatus.loadFailed, error: error));
    }
  }

  // ---- Photos -------------------------------------------------------------

  Future<void> addFromGallery() async {
    if (!state.canAddPhotos) return;
    try {
      final picked = await _picker.pickFromGallery(limit: MemoryFormState.maxPhotos - state.allPhotoCount);
      if (picked.isEmpty || isClosed) return;
      _addPhotos(picked);
    } catch (_) {
      if (!isClosed) emit(state.copyWith(message: "Couldn't open your photos."));
    }
  }

  Future<void> takePhoto() async {
    if (!state.canAddPhotos) return;
    try {
      final photo = await _picker.takePhoto();
      if (photo == null || isClosed) return;
      _addPhotos([photo]);
    } catch (_) {
      if (!isClosed) emit(state.copyWith(message: "Couldn't open the camera."));
    }
  }

  void _addPhotos(List<PickedPhoto> picked) {
    final photos = [...state.photos, ...picked];
    // Offer "Fill in" once, from the first photo that has a date or place.
    var suggestion = state.suggestion;
    PhotoMetadata? metadata = state.suggestionMetadata;
    if (suggestion == PhotoSuggestion.none) {
      for (final photo in picked) {
        if (!photo.metadata.isEmpty) {
          suggestion = PhotoSuggestion.ask;
          metadata = photo.metadata;
          break;
        }
      }
    }
    emit(state.copyWith(photos: photos, suggestion: suggestion, suggestionMetadata: metadata));
    _scheduleDraft();
  }

  /// [index] counts existing photos first, then new ones.
  void removePhoto(int index) {
    final existing = List.of(state.existingPhotos);
    final existingIds = List.of(state.existingPhotoIds);
    final photos = List.of(state.photos);
    if (index < existing.length) {
      existing.removeAt(index);
      if (index < existingIds.length) existingIds.removeAt(index);
    } else {
      photos.removeAt(index - existing.length);
    }
    var cover = state.coverIndex;
    if (index == cover) {
      cover = 0;
    } else if (index < cover) {
      cover--;
    }
    emit(state.copyWith(existingPhotos: existing, existingPhotoIds: existingIds, photos: photos, coverIndex: cover));
    _scheduleDraft();
  }

  void setCover(int index) => emit(state.copyWith(coverIndex: index));

  // ---- "Found in your photo" ------------------------------------------------

  Future<void> useSuggestion() async {
    final metadata = state.suggestionMetadata;
    if (metadata == null) return;
    final taken = metadata.takenAt;
    emit(state.copyWith(
      suggestion: PhotoSuggestion.used,
      memoryDate: taken == null ? null : DateTime(taken.year, taken.month, taken.day),
      memoryTime: taken == null ? null : AppDateFormat.time(taken.hour, taken.minute),
    ));
    if (metadata.hasLocation) {
      final result = await _places.nearbyPlaces(metadata.latitude!, metadata.longitude!);
      if (isClosed) return;
      switch (result) {
        case ApiSuccess(:final data) when data.isNotEmpty:
          emit(state.copyWith(place: ChosenPlace.fromPlace(data.first, subtitle: 'From your photo')));
        case ApiSuccess():
          emit(state.copyWith(message: 'No saved place is near where this photo was taken. Choose one or add it.'));
        case ApiFailure():
          emit(state.copyWith(message: "Couldn't look up the place from your photo."));
      }
    }
    _scheduleDraft();
  }

  void dismissSuggestion() => emit(state.copyWith(suggestion: PhotoSuggestion.dismissed));

  // ---- Fields ---------------------------------------------------------------

  void titleChanged(String value) {
    emit(state.copyWith(title: value));
    _scheduleDraft();
  }

  void descriptionChanged(String value) {
    emit(state.copyWith(description: value));
    _scheduleDraft();
  }

  void dateChanged(DateTime date) {
    emit(state.copyWith(memoryDate: DateTime(date.year, date.month, date.day)));
    _scheduleDraft();
  }

  void timeChanged(int? hour, int? minute) {
    if (hour == null || minute == null) {
      emit(state.copyWith(clearTime: true));
    } else {
      emit(state.copyWith(memoryTime: AppDateFormat.time(hour, minute)));
    }
    _scheduleDraft();
  }

  void placeChanged(ChosenPlace? place) {
    emit(place == null ? state.copyWith(clearPlace: true) : state.copyWith(place: place));
    _scheduleDraft();
  }

  // ---- Drafts ---------------------------------------------------------------

  void _scheduleDraft() {
    if (isEditing) return;
    _autosave?.cancel();
    _autosave = Timer(const Duration(milliseconds: 800), saveDraft);
  }

  Future<void> saveDraft() async {
    if (isEditing || isClosed || state.status == MemoryFormStatus.saved) return;
    final now = await _writeDraft();
    if (!isClosed) emit(state.copyWith(draftSavedAt: now));
  }

  Future<DateTime> _writeDraft() async {
    final now = DateTime.now();
    await _drafts.save(MemoryDraft(
      id: _draftId,
      updatedAt: now,
      title: state.title,
      description: state.description,
      memoryDate: state.memoryDate,
      memoryTime: state.memoryTime,
      placeId: state.place?.id,
      placeName: state.place?.name,
      photoPaths: [for (final p in state.photos) if (p.path != null) p.path!],
      photoCount: state.photos.length,
    ));
    return now;
  }

  // ---- Save -----------------------------------------------------------------

  Future<void> save() async {
    if (!state.canSave) return;
    _autosave?.cancel();
    emit(state.copyWith(status: MemoryFormStatus.saving));

    final input = MemoryInput(
      title: state.title,
      memoryDate: state.memoryDate!,
      memoryTime: state.memoryTime,
      description: state.description,
      placeId: state.place?.id,
      // Editing keeps the memory's own visibility; only New memory sends it.
      visibility: isEditing ? null : state.visibility,
    );
    final result = isEditing ? await _memories.update(memoryId!, input) : await _memories.create(input);
    if (isClosed) return;

    switch (result) {
      case ApiFailure(:final error):
        // The pending auto-save was cancelled above, so write the draft now:
        // otherwise the latest edits (or the whole draft) would be lost.
        DateTime? draftSavedAt;
        if (!isEditing) draftSavedAt = await _writeDraft();
        if (isClosed) return;
        emit(state.copyWith(
          draftSavedAt: draftSavedAt,
          status: MemoryFormStatus.ready,
          error: error,
          message: isEditing
              ? null
              : error.isNotImplemented
                  ? "Saving memories isn't on the server yet. Saved to Drafts on this phone."
                  : "Couldn't save to the server. Saved to Drafts on this phone.",
        ));
      case ApiSuccess(:final data):
        final photoChangesFailed = isEditing && !await _savePhotoChanges();
        var notUploaded = false;
        if (state.photos.isNotEmpty) {
          // The cover goes first so the backend can mark it (isCover applies to the
          // first photo). When editing, the cover may be a photo already saved: then
          // the new photos are only added.
          final photos = List.of(state.photos);
          final coverInNew = state.coverIndex - state.existingPhotos.length;
          final firstIsCover = coverInNew >= 0 && coverInNew < photos.length;
          if (firstIsCover) photos.insert(0, photos.removeAt(coverInNew));
          final upload = await _memories.uploadPhotos(data.id, photos, firstIsCover: firstIsCover);
          notUploaded = upload is ApiFailure;
        }
        if (!isEditing) await _drafts.delete(_draftId);
        if (isClosed) return;
        emit(state.copyWith(
          status: MemoryFormStatus.saved,
          savedMemoryId: data.id,
          photosNotUploaded: notUploaded,
          photoChangesFailed: photoChangesFailed,
        ));
    }
  }

  /// Edit memory: deletes the saved photos removed in the form and sends the
  /// cover if it is now a different saved photo. A cover among the new photos
  /// is set by the upload instead. Returns false if any call failed.
  Future<bool> _savePhotoChanges() async {
    if (_loadedPhotoIds.isEmpty) return true;
    final kept = state.existingPhotoIds;
    var ok = true;
    for (final id in _loadedPhotoIds) {
      if (kept.contains(id)) continue;
      if (await _memories.deletePhoto(id) is ApiFailure) ok = false;
    }
    final cover = state.coverIndex;
    if (cover < kept.length && kept[cover] != _loadedPhotoIds.first) {
      if (await _memories.setCoverPhoto(kept[cover]) is ApiFailure) ok = false;
    }
    return ok;
  }

  /// Cancel on New memory: keeps the draft if anything was typed, so it shows
  /// in Drafts. Returns true when a draft was kept.
  Future<bool> keepDraftOnCancel() async {
    if (isEditing) return false;
    _autosave?.cancel();
    await saveDraft();
    return _drafts.byId(_draftId) != null;
  }

  Future<PickedPhoto?> _loadDraftPhoto(String path) async {
    try {
      return await PickedPhoto.fromXFile(XFile(path));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> close() {
    // Leaving the screen before the auto-save fired: save the draft now.
    final pending = _autosave?.isActive ?? false;
    _autosave?.cancel();
    if (pending && !isEditing && state.status != MemoryFormStatus.saved) _writeDraft();
    return super.close();
  }
}
