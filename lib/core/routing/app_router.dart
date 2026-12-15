import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/cubit/forgot_password_cubit.dart';
import '../../features/auth/presentation/cubit/login_cubit.dart';
import '../../features/auth/presentation/cubit/register_cubit.dart';
import '../../features/auth/presentation/cubit/reset_password_cubit.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/home/presentation/cubit/home_cubit.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/map/presentation/cubit/map_cubit.dart';
import '../../features/map/presentation/screens/map_screen.dart';
import '../../features/memories/presentation/screens/create_memory_screen.dart';
import '../../features/memories/presentation/screens/edit_memory_screen.dart';
import '../../features/memories/presentation/screens/memory_details_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/places/presentation/screens/place_details_screen.dart';
import '../../features/places/presentation/screens/place_form_screen.dart';
import '../../features/places/presentation/screens/places_screen.dart';
import '../../features/places/presentation/screens/then_now_screen.dart';
import '../../features/profile/presentation/screens/drafts_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/favourites_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/sessions/presentation/screens/sessions_screen.dart';
import '../../features/settings/presentation/cubit/settings_cubit.dart';
import '../../features/settings/presentation/screens/app_lock_screen.dart';
import '../../features/settings/presentation/screens/lock_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/splash/presentation/cubit/splash_cubit.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../features/timeline/presentation/screens/timeline_screen.dart';
import '../di/injection.dart';
import '../security/app_lock_service.dart';
import '../session/session_manager.dart';
import 'app_routes.dart';

/// All routes, plus the redirect that decides between logged-out and
/// logged-in screens.
///
/// The router listens to [SessionManager]. When the session changes (app
/// start check finished, logged in, logged out, refresh token rejected), the
/// redirect runs again and moves the user to the right place.
class AppRouter {
  AppRouter(this._session, this._lock) {
    router = GoRouter(
      initialLocation: AppRoutes.splash,
      // Re-check the redirect when the session or the app lock changes.
      refreshListenable: Listenable.merge([_session, _lock]),
      redirect: _redirect,
      routes: _routes,
    );
  }

  final SessionManager _session;
  final AppLockService _lock;
  late final GoRouter router;

  /// Where the user was going when the app locked, to return there after the
  /// PIN.
  String? _afterUnlock;

  /// A public route (a password reset link, with its token) the app was
  /// opened on, kept while the splash checks the saved session. In memory
  /// only.
  String? _pendingPublic;

  String? _takePendingPublic() {
    final pending = _pendingPublic;
    _pendingPublic = null;
    return pending;
  }

  String? _redirect(BuildContext context, GoRouterState state) {
    final location = state.matchedLocation;
    final loggedOutRoute = AppRoutes.loggedOutRoutes.contains(location);
    final publicRoute = AppRoutes.publicRoutes.contains(location);

    switch (_session.status) {
      case SessionStatus.unknown:
        // Still checking the saved session: stay on the splash.
        if (publicRoute) _pendingPublic = state.uri.toString();
        return location == AppRoutes.splash ? null : AppRoutes.splash;
      case SessionStatus.unauthenticated:
        _afterUnlock = null;
        if (location == AppRoutes.splash) {
          // Logged out: stay on the splash. It shows "Begin" (onboarding)
          // and "I already have a sky" (log in), like the design.
          return _takePendingPublic();
        }
        return loggedOutRoute || publicRoute ? null : AppRoutes.login;
      case SessionStatus.authenticated:
        if (_lock.isLocked) {
          if (location == AppRoutes.lock) return null;
          if (location == AppRoutes.splash) {
            final pending = _takePendingPublic();
            if (pending != null) _afterUnlock = pending;
          } else if (!loggedOutRoute) {
            _afterUnlock = state.uri.toString();
          }
          return AppRoutes.lock;
        }
        if (location == AppRoutes.lock) {
          final next = _afterUnlock ?? AppRoutes.home;
          _afterUnlock = null;
          return next;
        }
        if (location == AppRoutes.splash) return _takePendingPublic() ?? AppRoutes.home;
        if (publicRoute) return null;
        if (loggedOutRoute) return AppRoutes.home;
        return null;
    }
  }

  static final List<RouteBase> _routes = [
    // Logged out.
    GoRoute(
      path: AppRoutes.splash,
      builder: (context, state) => BlocProvider(
        // lazy: false creates the cubit (and starts the session check) right
        // away. The splash screen never reads the cubit, so a lazy provider
        // would never create it and the app would stay on the splash forever.
        lazy: false,
        create: (_) => getIt<SplashCubit>()..start(),
        child: const SplashScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.onboarding,
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(
      path: AppRoutes.login,
      builder: (context, state) => BlocProvider(
        create: (_) => getIt<LoginCubit>(),
        child: const LoginScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.register,
      builder: (context, state) => BlocProvider(
        create: (_) => getIt<RegisterCubit>(),
        child: const RegisterScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.forgotPassword,
      builder: (context, state) => BlocProvider(
        create: (_) => getIt<ForgotPasswordCubit>(),
        child: const ForgotPasswordScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.resetPassword,
      builder: (context, state) => BlocProvider(
        create: (_) => getIt<ResetPasswordCubit>(),
        child: ResetPasswordScreen(token: state.uri.queryParameters['token']),
      ),
    ),

    GoRoute(
      path: AppRoutes.lock,
      builder: (context, state) => const LockScreen(),
    ),

    // Main tabs.
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => BlocProvider(
        create: (_) => getIt<HomeCubit>()..load(),
        child: const HomeScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.timeline,
      // `?search=1` opens it with the search box focused.
      builder: (context, state) => TimelineScreen(
        key: ValueKey(state.uri.toString()),
        startSearch: state.uri.queryParameters['search'] == '1',
      ),
    ),
    GoRoute(
      path: AppRoutes.places,
      builder: (context, state) => const PlacesScreen(),
    ),
    GoRoute(
      path: AppRoutes.profile,
      builder: (context, state) => const ProfileScreen(),
    ),

    // Memories. `/memories/new` must come before `/memories/:memoryId`.
    GoRoute(
      path: AppRoutes.createMemory,
      builder: (context, state) {
        final query = state.uri.queryParameters;
        return CreateMemoryScreen(
          draftId: query['draft'],
          placeId: query['placeId'],
          placeName: query['placeName'],
        );
      },
    ),
    GoRoute(
      path: AppRoutes.editMemory,
      builder: (context, state) =>
          EditMemoryScreen(memoryId: state.pathParameters['memoryId'] ?? ''),
    ),
    GoRoute(
      path: AppRoutes.memoryDetails,
      builder: (context, state) =>
          MemoryDetailsScreen(memoryId: state.pathParameters['memoryId'] ?? ''),
    ),

    // Places. `/places/new` and `/places/map` must come before
    // `/places/:placeId`.
    GoRoute(
      path: AppRoutes.addPlace,
      // `extra: true` = opened from New memory: create the place and return it.
      builder: (context, state) => PlaceFormScreen(forMemory: state.extra == true),
    ),
    GoRoute(
      path: AppRoutes.placesMap,
      builder: (context, state) => BlocProvider(
        create: (_) => getIt<MapCubit>()..load(),
        child: const MapScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.editPlace,
      builder: (context, state) => PlaceFormScreen(placeId: state.pathParameters['placeId']),
    ),
    GoRoute(
      path: AppRoutes.thenNow,
      builder: (context, state) =>
          ThenNowScreen(placeId: state.pathParameters['placeId'] ?? ''),
    ),
    GoRoute(
      path: AppRoutes.placeDetails,
      builder: (context, state) =>
          PlaceDetailsScreen(placeId: state.pathParameters['placeId'] ?? ''),
    ),

    // Profile and settings.
    GoRoute(
      path: AppRoutes.editProfile,
      builder: (context, state) => const EditProfileScreen(),
    ),
    GoRoute(
      path: AppRoutes.favourites,
      builder: (context, state) => const FavouritesScreen(),
    ),
    GoRoute(
      path: AppRoutes.drafts,
      builder: (context, state) => const DraftsScreen(),
    ),
    GoRoute(
      path: AppRoutes.settings,
      builder: (context, state) => BlocProvider(
        create: (_) => getIt<SettingsCubit>(),
        child: const SettingsScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.appLock,
      builder: (context, state) => const AppLockScreen(),
    ),
    GoRoute(
      path: AppRoutes.devices,
      builder: (context, state) => const SessionsScreen(),
    ),
  ];
}
