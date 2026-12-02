import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/state_views.dart';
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
    final palette = context.palette;
    final list = _results ?? _saved;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Choose a place', style: AppTextStyles.display(size: 22, color: palette.ink)),
          AppGap.h12,
          TextField(
            controller: _search,
            onChanged: _onSearch,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Search places',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          AppGap.h12,
          Text(
            _results == null ? 'YOUR PLACES' : 'RESULTS',
            style: AppTextStyles.eyebrow(color: palette.muted),
          ),
          AppGap.h8,
          Expanded(
            child: _loading
                ? const AppLoader()
                : list.isEmpty
                    ? Center(
                        child: Text(
                          _error ?? (_results == null ? 'Search for a place, or add a new one.' : 'No places found.'),
                          textAlign: TextAlign.center,
                          style: AppTextStyles.body(color: palette.muted),
                        ),
                      )
                    : ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) => Divider(color: palette.line),
                        itemBuilder: (context, index) {
                          final place = list[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.location_on_outlined, color: palette.accent),
                            title: Text(place.name, style: AppTextStyles.body(weight: FontWeight.w700, color: palette.ink)),
                            subtitle: place.address == null
                                ? null
                                : Text(place.address!, style: AppTextStyles.body(size: 13, color: palette.muted)),
                            onTap: () => Navigator.of(context).pop(place),
                          );
                        },
                      ),
          ),
          TextButton.icon(
            onPressed: () => Navigator.of(context).pop(_addNewPlace),
            icon: const Icon(Icons.add_location_alt_outlined),
            label: const Text('Add a new place'),
          ),
        ],
      ),
    );
  }
}
