import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../../data/local/memory_drafts_store.dart';
import '../../domain/repositories/memories_repository.dart';
import '../cubit/memory_form_cubit.dart';
import '../widgets/memory_form_view.dart';

/// Edit memory: the same fields as New memory, filled in, plus
/// "Hold to delete". The hold is the confirmation; the form then gives a few
/// seconds to undo before this sends the delete.
/// `PATCH /memories/:memoryId` and `DELETE /memories/:memoryId`.
class EditMemoryScreen extends StatelessWidget {
  const EditMemoryScreen({super.key, required this.memoryId});

  final String memoryId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MemoryFormCubit(
        memories: getIt<MemoriesRepository>(),
        places: getIt<PlacesRepository>(),
        drafts: getIt<MemoryDraftsStore>(),
        memoryId: memoryId,
      )..start(),
      child: Builder(
        builder: (context) => MemoryFormView(onDelete: () => _delete(context)),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final result = await getIt<MemoriesRepository>().delete(memoryId);
    if (!context.mounted) return;
    switch (result) {
      // 404: it is already gone (deleted on another screen or device).
      case ApiSuccess():
      case ApiFailure(error: ApiError(type: ApiErrorType.notFound)):
        showSkyToast(context, 'Memory deleted.');
        context.go(AppRoutes.timeline);
      case ApiFailure(:final error):
        showSkyToast(context, error.message);
    }
  }
}
