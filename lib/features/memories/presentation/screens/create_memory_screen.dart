import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/preferences/privacy_preferences.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../../data/local/memory_drafts_store.dart';
import '../../domain/repositories/memories_repository.dart';
import '../cubit/memory_form_cubit.dart';
import '../widgets/memory_form_view.dart';

/// New memory. Opened by the + button (empty), from Drafts ("Continue",
/// [draftId]) or from a place ("Add a memory here", [placeId]).
class CreateMemoryScreen extends StatelessWidget {
  const CreateMemoryScreen({super.key, this.draftId, this.placeId, this.placeName});

  final String? draftId;
  final String? placeId;
  final String? placeName;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MemoryFormCubit(
        memories: getIt<MemoriesRepository>(),
        places: getIt<PlacesRepository>(),
        drafts: getIt<MemoryDraftsStore>(),
        draftId: draftId,
        initialPlace: placeId == null ? null : ChosenPlace(id: placeId!, name: placeName ?? 'Place'),
        defaultVisibility: getIt<PrivacyPreferences>().defaultVisibility.apiValue,
      )..start(),
      child: const MemoryFormView(),
    );
  }
}
