import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/map/app_map_config.dart';
import '../../../../core/map/map_start_location.dart';
import '../../../../core/map/place_lookup.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';

/// What the label over the pin says.
enum PinName {
  /// The map is still finding where to open.
  starting,

  /// The map is being dragged: "Release to place your star".
  moving,

  /// Asking for the name of the spot: "Finding name…".
  finding,

  /// [PlacePinState.spot] holds the name.
  found,

  /// Nothing named there, or the lookup failed: the user types a name.
  none,
}

class PlacePinState {
  const PlacePinState({
    this.center = AppMapConfig.fallbackCenter,
    this.name = PinName.starting,
    this.spot,
    this.flight = 0,
    this.flyZoom,
    this.locating = false,
    this.query = '',
    this.searching = false,
    this.results = const [],
    this.searchFailed = false,
    this.saved = const [],
    this.message,
  });

  /// The point under the pin.
  final LatLng center;
  final PinName name;

  /// The named place under the pin (when [name] is [PinName.found]).
  final FoundPlace? spot;

  /// Goes up by one each time the map should fly to [center].
  final int flight;

  /// The zoom to fly to, or null to keep the current one.
  final double? flyZoom;
  final bool locating;

  // Search ("Or search it").
  final String query;
  final bool searching;

  /// "On the map", nearest first.
  final List<FoundPlace> results;
  final bool searchFailed;

  /// The user's own places, for "Your places".
  final List<SavedPlace> saved;
  final String? message;

  /// "Your places" that match [query].
  List<SavedPlace> get savedMatches {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return saved.where((s) => s.place.name.toLowerCase().contains(q)).take(3).toList();
  }

  PlacePinState copyWith({
    LatLng? center,
    PinName? name,
    FoundPlace? Function()? spot,
    int? flight,
    double? Function()? flyZoom,
    bool? locating,
    String? query,
    bool? searching,
    List<FoundPlace>? results,
    bool? searchFailed,
    List<SavedPlace>? saved,
    String? message,
  }) =>
      PlacePinState(
        center: center ?? this.center,
        name: name ?? this.name,
        spot: spot != null ? spot() : this.spot,
        flight: flight ?? this.flight,
        flyZoom: flyZoom != null ? flyZoom() : this.flyZoom,
        locating: locating ?? this.locating,
        query: query ?? this.query,
        searching: searching ?? this.searching,
        results: results ?? this.results,
        searchFailed: searchFailed ?? this.searchFailed,
        saved: saved ?? this.saved,
        message: message,
      );
}

/// The pin on Add place: the map moves, the pin stays in the middle.
///
/// When the map stops, the spot under the pin is named with
/// [PlaceLookup.reverse]. Search finds places by name
/// ([PlaceLookup.search]) and the user's own places, and flies there.
class PlacePinCubit extends Cubit<PlacePinState> {
  PlacePinCubit(
    this._lookup,
    this._places, {
    MapStartLocation? startLocation,
    this.settleDelay = const Duration(milliseconds: 450),
    this.typingDelay = const Duration(milliseconds: 400),
  })  : _startLocation = startLocation ?? MapStartLocation(),
        super(const PlacePinState());

  final PlaceLookup _lookup;
  final PlacesRepository _places;
  final MapStartLocation _startLocation;

  /// How long the map must be still before the spot is named.
  final Duration settleDelay;

  /// How long typing must stop before searching.
  final Duration typingDelay;

  /// Zoom when flying to a place.
  static const double placeZoom = 14;

  Timer? _settle;
  Timer? _typing;
  int _nameRequest = 0;
  int _searchRequest = 0;
  bool _savedLoaded = false;

  /// Opens on the phone's position when location access was already given
  /// (no prompt), else Cairo.
  Future<void> start() async {
    final center = await _startLocation.resolve();
    if (isClosed || state.name != PinName.starting) return;
    emit(state.copyWith(center: center, flight: state.flight + 1, flyZoom: () => null));
    _nameSpot(center);
  }

  /// The user is dragging or zooming the map.
  void moved(LatLng center) {
    _settle?.cancel();
    _nameRequest++;
    if (state.name != PinName.moving || state.spot != null) {
      emit(state.copyWith(center: center, name: PinName.moving, spot: () => null));
    }
    _settle = Timer(settleDelay, () => _nameSpot(center));
  }

  Future<void> _nameSpot(LatLng center) async {
    final request = ++_nameRequest;
    emit(state.copyWith(center: center, name: PinName.finding, spot: () => null));
    FoundPlace? found;
    try {
      found = await _lookup.reverse(center);
    } catch (_) {
      found = null;
    }
    if (isClosed || request != _nameRequest) return;
    emit(state.copyWith(name: found == null ? PinName.none : PinName.found, spot: () => found));
  }

  /// Fly to a place picked in search; its name is already known.
  void pick(FoundPlace place) {
    _settle?.cancel();
    _nameRequest++;
    emit(state.copyWith(
      center: place.point,
      name: PinName.found,
      spot: () => place,
      flight: state.flight + 1,
      flyZoom: () => placeZoom,
    ));
  }

  /// Moves other maps showing this pin (the Add place card after
  /// fine-tuning full screen) to where the pin is now.
  void recenter() => emit(state.copyWith(flight: state.flight + 1, flyZoom: () => null));

  /// "Use my current location": may ask for location access.
  Future<void> useMyLocation() async {
    if (state.locating) return;
    emit(state.copyWith(locating: true));
    final center = await _startLocation.resolve(askPermission: true);
    if (isClosed) return;
    final failed = center == AppMapConfig.fallbackCenter;
    emit(state.copyWith(
      locating: false,
      center: center,
      flight: failed ? null : state.flight + 1,
      flyZoom: () => failed ? null : 15,
      message: failed ? "Couldn't find you. Turn on location, or move the map to the spot." : null,
    ));
    if (!failed) _nameSpot(center);
  }

  /// The search box changed. Searches once typing stops.
  void search(String text) {
    _typing?.cancel();
    final query = text.trim();
    _loadSaved();
    if (query.length < 2) {
      _searchRequest++;
      emit(state.copyWith(query: query, searching: false, results: const [], searchFailed: false));
      return;
    }
    emit(state.copyWith(query: query, searching: true, searchFailed: false));
    _typing = Timer(typingDelay, () => _search(query));
  }

  Future<void> _search(String query) async {
    final request = ++_searchRequest;
    try {
      final results = await _lookup.search(query, near: state.center);
      if (isClosed || request != _searchRequest) return;
      emit(state.copyWith(searching: false, results: results));
    } catch (_) {
      if (isClosed || request != _searchRequest) return;
      emit(state.copyWith(searching: false, results: const [], searchFailed: true));
    }
  }

  Future<void> _loadSaved() async {
    if (_savedLoaded) return;
    _savedLoaded = true;
    final result = await _places.getSavedPlaces(limit: 100);
    if (isClosed) return;
    if (result case ApiSuccess(:final data)) emit(state.copyWith(saved: data.items));
  }

  @override
  Future<void> close() {
    _settle?.cancel();
    _typing?.cancel();
    return super.close();
  }
}
