import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/ai_recommendations/data/data_sources/ai_recommendations_remote_data_source.dart';
import '../../features/ai_recommendations/data/data_sources/mock_ai_recommendations_remote_data_source.dart';
import '../../features/ai_recommendations/data/repositories/ai_recommendations_repository_impl.dart';
import '../../features/ai_recommendations/domain/repositories/ai_recommendations_repository.dart';
import '../../features/auth/data/data_sources/auth_remote_data_source.dart';
import '../../features/auth/data/data_sources/mock_auth_remote_data_source.dart';
import '../../features/auth/data/models/user_dto.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/presentation/cubit/forgot_password_cubit.dart';
import '../../features/auth/presentation/cubit/login_cubit.dart';
import '../../features/auth/presentation/cubit/register_cubit.dart';
import '../../features/auth/presentation/cubit/reset_password_cubit.dart';
import '../../features/home/presentation/cubit/home_cubit.dart';
import '../../features/map/data/repositories/map_repository_impl.dart';
import '../../features/map/domain/repositories/map_repository.dart';
import '../../features/map/presentation/cubit/map_cubit.dart';
import '../../features/memories/data/data_sources/memories_remote_data_source.dart';
import '../../features/memories/data/data_sources/mock_memories_remote_data_source.dart';
import '../../features/memories/data/local/memory_drafts_store.dart';
import '../../features/memories/data/repositories/memories_repository_impl.dart';
import '../../features/memories/domain/repositories/memories_repository.dart';
import '../map/place_lookup.dart';
import '../../features/places/data/data_sources/mock_places_remote_data_source.dart';
import '../../features/places/data/data_sources/places_remote_data_source.dart';
import '../../features/places/data/repositories/places_repository_impl.dart';
import '../../features/places/domain/repositories/places_repository.dart';
import '../../features/profile/data/data_sources/profile_remote_data_source.dart';
import '../../features/profile/data/repositories/profile_repository_impl.dart';
import '../../features/profile/domain/repositories/profile_repository.dart';
import '../../features/sessions/data/data_sources/sessions_remote_data_source.dart';
import '../../features/sessions/data/repositories/sessions_repository_impl.dart';
import '../../features/sessions/domain/repositories/sessions_repository.dart';
import '../../features/settings/presentation/cubit/settings_cubit.dart';
import '../../features/splash/presentation/cubit/splash_cubit.dart';
import '../constants/env.dart';
import '../map/map_start_location.dart';
import '../networking/dio_factory.dart';
import '../preferences/privacy_preferences.dart';
import '../preferences/theme_controller.dart';
import '../routing/app_router.dart';
import '../security/app_lock_service.dart';
import '../session/session_manager.dart';
import '../storage/token_storage.dart';

/// The composition root: the only place that wires features together.
///
/// Each feature registers its data source (real API, or the in-memory mock
/// when `USE_MOCK=true`), its repository, and its screen cubits.
final GetIt getIt = GetIt.instance;

Future<void> configureDependencies() async {
  final prefs = await SharedPreferences.getInstance();
  const secureStorage = FlutterSecureStorage();

  getIt
    ..registerSingleton<SharedPreferences>(prefs)
    ..registerSingleton<TokenStorage>(TokenStorage(secureStorage))
    ..registerSingleton<SessionManager>(SessionManager(prefs))
    ..registerSingleton<ThemeController>(ThemeController(prefs))
    ..registerSingleton<AppLockService>(AppLockService(prefs, secureStorage))
    ..registerSingleton<PrivacyPreferences>(PrivacyPreferences(prefs))
    ..registerSingleton<Dio>(
      createDio(tokenStorage: getIt<TokenStorage>(), session: getIt<SessionManager>()),
    );

  _registerAuth();
  _registerMemories();
  _registerPlaces();
  _registerMap();
  _registerProfile();
  _registerSessions();
  _registerRecommendations();
  _registerScreens();

  getIt.registerSingleton<AppRouter>(AppRouter(getIt<SessionManager>(), getIt<AppLockService>()));
}

void _registerAuth() {
  getIt
    ..registerLazySingleton<AuthRemoteDataSource>(
      () => Env.useMock ? MockAuthRemoteDataSource() : AuthRemoteDataSourceImpl(getIt<Dio>()),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        remote: getIt<AuthRemoteDataSource>(),
        tokenStorage: getIt<TokenStorage>(),
        session: getIt<SessionManager>(),
      ),
    )
    ..registerFactory<LoginCubit>(() => LoginCubit(getIt<AuthRepository>()))
    ..registerFactory<RegisterCubit>(() => RegisterCubit(getIt<AuthRepository>()))
    ..registerFactory<ForgotPasswordCubit>(() => ForgotPasswordCubit(getIt<AuthRepository>()))
    ..registerFactory<ResetPasswordCubit>(() => ResetPasswordCubit(getIt<AuthRepository>()));
}

void _registerMemories() {
  getIt
    ..registerLazySingleton<MemoriesRemoteDataSource>(
      () => Env.useMock ? MockMemoriesRemoteDataSource() : MemoriesRemoteDataSourceImpl(getIt<Dio>()),
    )
    ..registerLazySingleton<MemoriesRepository>(
      () => MemoriesRepositoryImpl(getIt<MemoriesRemoteDataSource>()),
    )
    ..registerLazySingleton<MemoryDraftsStore>(() => MemoryDraftsStore(getIt<SharedPreferences>()));
}

void _registerPlaces() {
  getIt
    ..registerLazySingleton<PlacesRemoteDataSource>(
      () => Env.useMock ? MockPlacesRemoteDataSource() : PlacesRemoteDataSourceImpl(getIt<Dio>()),
    )
    ..registerLazySingleton<PlacesRepository>(() => PlacesRepositoryImpl(getIt<PlacesRemoteDataSource>()))
    // Finds places by name and names the spot under the Add place pin.
    ..registerLazySingleton<PlaceLookup>(
      () => Env.useMock ? MockPlaceLookup() : BackendPlaceLookup(getIt<Dio>(), fallback: PhotonPlaceLookup()),
    );
}

void _registerMap() {
  getIt
    // Shared with the location picker (DAW-50): where a map opens.
    ..registerLazySingleton<MapStartLocation>(() => MapStartLocation())
    ..registerLazySingleton<MapRepository>(
      () => MapRepositoryImpl(getIt<PlacesRepository>(), getIt<MemoriesRepository>()),
    )
    ..registerFactory<MapCubit>(() => MapCubit(getIt<MapRepository>(), getIt<MapStartLocation>()));
}

void _registerProfile() {
  getIt
    ..registerLazySingleton<ProfileRemoteDataSource>(
      () => Env.useMock
          ? MockProfileRemoteDataSource(() => UserDto.fromEntity(getIt<SessionManager>().user!))
          : ProfileRemoteDataSourceImpl(getIt<Dio>()),
    )
    ..registerLazySingleton<ProfileRepository>(
      () => ProfileRepositoryImpl(getIt<ProfileRemoteDataSource>(), getIt<AuthRepository>()),
    );
}

void _registerSessions() {
  getIt
    ..registerLazySingleton<SessionsRemoteDataSource>(
      () => Env.useMock ? MockSessionsRemoteDataSource() : SessionsRemoteDataSourceImpl(getIt<Dio>()),
    )
    ..registerLazySingleton<SessionsRepository>(
      () => SessionsRepositoryImpl(getIt<SessionsRemoteDataSource>(), getIt<TokenStorage>()),
    );
}

/// Place picks from the AI service (DAW-88), shown on Places under "For you".
void _registerRecommendations() {
  getIt
    ..registerLazySingleton<AiRecommendationsRemoteDataSource>(
      () => Env.useMock
          ? MockAiRecommendationsRemoteDataSource(getIt<PlacesRemoteDataSource>())
          : AiRecommendationsRemoteDataSourceImpl(getIt<Dio>()),
    )
    ..registerLazySingleton<AiRecommendationsRepository>(
      () => AiRecommendationsRepositoryImpl(getIt<AiRecommendationsRemoteDataSource>(), getIt<PlacesRepository>()),
    );
}

void _registerScreens() {
  getIt
    ..registerFactory<SplashCubit>(() => SplashCubit(getIt<AuthRepository>()))
    ..registerFactory<HomeCubit>(() => HomeCubit(getIt<MemoriesRepository>(), getIt<PlacesRepository>()))
    ..registerFactory<SettingsCubit>(() => SettingsCubit(getIt<AuthRepository>(), getIt<AppLockService>()));
}
