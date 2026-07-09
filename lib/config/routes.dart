import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/signup_screen.dart';
import '../features/connection/presentation/screens/connection_status_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/recordings/presentation/screens/recordings_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/splash/presentation/screens/splash_screen.dart';
import '../features/video_call/presentation/screens/call_screen.dart';
import '../features/video_call/presentation/screens/call_setup_screen.dart';
import '../services/deep_link_service.dart';

/// Bridges Riverpod's [authProvider] to go_router's `refreshListenable`, so
/// the router's `redirect` callback re-runs the instant auth state changes
/// (login/logout) rather than only on the next explicit navigation.
class _GoRouterRefreshNotifier extends ChangeNotifier {
  _GoRouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (previous?.isAuthenticated != next.isAuthenticated) {
        notifyListeners();
      }
    });
  }
}

/// Central go_router configuration. Route paths are also the shape that a
/// room-invitation deep link should resolve to: a link opened as
/// `smartmeet://room/<roomId>` is expected to be normalized by the platform
/// layer into the `/room/:roomId` path below, which immediately redirects
/// into the call-setup flow for that room.
final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _GoRouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/splash',
    debugLogDiagnostics: kDebugMode,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final location = state.matchedLocation;

      final isSplash = location == '/splash';
      final isAuthRoute = location == '/login' || location == '/signup';

      if (isSplash) {
        // SplashScreen owns its own one-time redirect once storage has been
        // checked, so don't race it here.
        return null;
      }
      if (!authState.isAuthenticated && !isAuthRoute) {
        return '/login';
      }
      if (authState.isAuthenticated && isAuthRoute) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (context, state) => const SignupScreen()),
      GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
      GoRoute(
        path: '/call-setup/:roomId',
        builder: (context, state) => CallSetupScreen(roomId: state.pathParameters['roomId']!),
      ),
      GoRoute(
        path: '/call/:roomId',
        builder: (context, state) => CallScreen(roomId: state.pathParameters['roomId']!),
      ),
      GoRoute(path: '/recordings', builder: (context, state) => const RecordingsScreen()),
      GoRoute(path: '/settings', builder: (context, state) => const SettingsScreen()),
      GoRoute(path: '/connection-status', builder: (context, state) => const ConnectionStatusScreen()),

      // Room invitation deep link: smartmeet://room/<roomId>
      GoRoute(
        path: '/room/:roomId',
        redirect: (context, state) => '/call-setup/${state.pathParameters['roomId']}',
      ),
    ],
    errorBuilder: (context, state) => _NotFoundScreen(location: state.matchedLocation),
  );
});

/// Starts capturing `smartmeet://room/<roomId>` deep links as soon as
/// something reads this provider (see app.dart, which watches it once at
/// startup so it's always active for the app's lifetime).
final deepLinkServiceProvider = Provider<DeepLinkService>((ref) {
  final router = ref.watch(routerProvider);
  final service = DeepLinkService(router: router);
  unawaited(service.initialize());
  ref.onDispose(service.dispose);
  return service;
});

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(child: Text('No route found for "$location"')),
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR ROUTES:
// 1. Add the `app_links` (or `uni_links`) package plus native AndroidManifest
//    intent-filter / iOS Associated Domains configuration to actually capture
//    `smartmeet://room/<roomId>` links from the OS and feed them into
//    `routerProvider`'s router via `GoRouter.go` — this file assumes that wiring
//    exists upstream, which still needs to be added once native platform folders
//    are scaffolded (`flutter create`).
// 2. Add a ShellRoute wrapping /home, /recordings, /settings with a persistent
//    bottom navigation bar once the app grows past a drawer-based nav pattern.
// PRIORITY: High
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: High
