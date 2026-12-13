import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';

/// Bottom sheet to choose a place for a memory: the user's saved places, or
/// any place found by name (`GET /places?q=`). Returns the chosen [Place].
///
/// "Add a new place" opens the Add place form in memory mode
/// (`POST /places` only) and returns the place it created.
Future<Place?> showPlacePicker(BuildContext context) async {
  // Read the router first: the caller's context may be gone after the sheet.
  final router = GoRouter.of(context);
  final result = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const FractionallySizedBox(heightFactor: 0.85, child: _PlacePicker()),
  );
  if (result is Place) return result;
  if (result == _addNewPlace) return router.push<Place>(AppRoutes.addPlace, extra: true);
  return null;
}

/// Returned by the sheet when "Add a new place" is tapped.
const Object _addNewPlace = 'add-new-place';

class _PlacePicker extends StatefulWidget {
  const _PlacePicker();

  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  final _repository = getIt<PlacesRepository>();
  final _search = TextEditingController();
  Timer? _debounce;

  bool _loading = true;
  String? _error;
  List<Place> _saved = const [];
  List<Place>? _results;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final result = await _repository.getSavedPlaces();
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (result) {
        case ApiSuccess(:final data):
          _saved = [for (final s in data.items) s.place];
        case ApiFailure(:final error):
          // Saved places answer 501 until that backend branch is merged;
          // searching all places still works.
          _error = error.isNotImplemented ? null : error.message;
      }
    });
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    if (text.trim().isEmpty) {
      setState(() => _results = null);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final result = await _repository.searchPlaces(text);
      if (!mounted) return;
      setState(() {
        _results = switch (result) {
          ApiSuccess(:final data) => data,
          ApiFailure() => const [],
        };
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final list = _results ?? _saved;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Choose a place', style: Sky.heading(size: 26, color: tokens.fg)),
          const SizedBox(height: 12),
          SkyField(
            label: 'Search',
            controller: _search,
            hint: 'Search places',
            onChanged: _onSearch,
            textInputAction: TextInputAction.search,
            autovalidate: false,
          ),
          const SizedBox(height: 12),
          SkyLabel(_results == null ? 'YOUR PLACES' : 'RESULTS'),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const SkyLoader()
                : list.isEmpty
                    ? Center(
                        child: Text(
                          _error ?? (_results == null ? 'Search for a place, or add a new one.' : 'No places found.'),
                          textAlign: TextAlign.center,
                          style: Sky.body2(size: 15, color: tokens.muted),
                        ),
                      )
                    : ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final place = list[index];
                          return GlassRow(
                            leading: '✦',
                            title: place.name,
                            subtitle: place.address,
                            onTap: () => Navigator.of(context).pop(place),
                          );
                        },
                      ),
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: '+ Add a new place',
            expand: true,
            onPressed: () => Navigator.of(context).pop(_addNewPlace),
          ),
        ],
      ),
    );
  }
}
