import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_result.dart';
import '../../../../core/session/app_user.dart';
import '../../../memories/domain/entities/memory.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../../domain/repositories/profile_repository.dart';

class ProfileState {
  const ProfileState({
    this.user,
    this.memoryCount,
    this.placeCount,
    this.years,
    this.memories = const [],
    this.loading = true,
  });

  final AppUser? user;

  /// Null when the count isn't available (server 501 or offline): shown as "–".
  final int? memoryCount;
  final int? placeCount;
  final int? years;
  final List<Memory> memories;
  final bool loading;
}

/// Profile: `GET /users/me` for the user, plus the totals from
/// `GET /memories` and `GET /saved-places` (`meta.total`), and the oldest
/// memory for "years".
class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit(this._profile, this._memories, this._places, AppUser? cachedUser)
      : super(ProfileState(user: cachedUser));

  final ProfileRepository _profile;
  final MemoriesRepository _memories;
  final PlacesRepository _places;

  Future<void> load() async {
    // Start all four requests at once, then read each typed result.
    final meFuture = _profile.getMe();
    final recentFuture = _memories.getPage(limit: 9);
    final placesFuture = _places.getSavedPlaces(limit: 1);
    final oldestFuture = _memories.getPage(limit: 1, sort: MemorySort.oldest);

    final me = await meFuture;
    final recent = await recentFuture;
    final places = await placesFuture;
    final oldest = await oldestFuture;
    if (isClosed) return;

    final user = switch (me) {
      ApiSuccess(:final data) => data,
      ApiFailure() => state.user,
    };

    int? memoryCount;
    var memories = const <Memory>[];
    if (recent case ApiSuccess(:final data)) {
      memoryCount = data.total;
      memories = data.items;
    }

    int? placeCount;
    if (places case ApiSuccess(:final data)) placeCount = data.total;

    int? years;
    if (oldest case ApiSuccess(:final data)) {
      // "4 years": from the year of the oldest memory to now, counting both.
      years = data.items.isEmpty ? 0 : DateTime.now().year - data.items.first.memoryDate.year + 1;
    }

    emit(ProfileState(
      user: user,
      memoryCount: memoryCount,
      placeCount: placeCount,
      years: years,
      memories: memories,
      loading: false,
    ));
  }
}
