import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/providers/service_providers.dart';
import '../../../../core/theme/colors.dart';

/// Resolves where the splash screen should route to: waits a beat for the
/// splash branding to register, then checks whether a session token is
/// already persisted in [StorageService].
final splashDestinationProvider = FutureProvider.autoDispose<String>((ref) async {
  await Future.delayed(const Duration(milliseconds: 600));
  final storage = ref.read(storageServiceProvider);
  return storage.hasSession ? '/home' : '/login';
});

/// First screen shown on cold start. Stateless — routing is driven by
/// [splashDestinationProvider] via `ref.listen`, which is the Riverpod
/// equivalent of the `initState` + `Future.delayed` + `context.go(...)`
/// pattern this screen used before, without needing local widget state.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<String>>(splashDestinationProvider, (previous, next) {
      next.whenData((destination) {
        if (context.mounted) context.go(destination);
      });
    });

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.4, -0.7),
            radius: 1.2,
            colors: [Color(0xFF1E1B4B), AppColors.backgroundDark],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  gradient: AppColors.brandGradient,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: AppColors.primary.withValues(alpha: 0.45), blurRadius: 32, spreadRadius: 2),
                  ],
                ),
                child: const Icon(Icons.videocam_rounded, size: 36, color: Colors.white),
              ),
              const SizedBox(height: 24),
              Text(
                'SmartMeet',
                style: GoogleFonts.inter(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5),
              ),
              const SizedBox(height: 40),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.primaryHover),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR SPLASH_SCREEN:
// 1. Validate the persisted access token against GET /health (or a lightweight
//    /auth/me) before routing to HomeScreen, since a stale/revoked token would
//    otherwise bounce the user to LoginScreen only after their first API call fails.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Medium
