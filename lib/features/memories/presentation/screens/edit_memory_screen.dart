import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../../data/local/memory_drafts_store.dart';
import '../../domain/repositories/memories_repository.dart';
import '../cubit/memory_form_cubit.dart';
import '../widgets/memory_form_view.dart';

/// Edit memory: the same form as New memory, filled in, plus Delete.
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
    final confirmed = await confirmAction(
      context,
      title: 'Delete this memory?',
      message: "It will be removed from your timeline. This can't be undone.",
      confirmLabel: 'Delete',
    );
    if (!confirmed || !context.mounted) return;
    final result = await getIt<MemoriesRepository>().delete(memoryId);
    if (!context.mounted) return;
    switch (result) {
      case ApiSuccess():
        showAppSnackBar(context, 'Memory deleted.');
        context.go(AppRoutes.timeline);
      case ApiFailure(:final error):
        showAppSnackBar(context, error.message);
    }
  }
}
