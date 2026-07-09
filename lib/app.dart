import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'config/constants.dart';
import 'config/routes.dart';
import 'core/theme/app_theme.dart';
import 'features/settings/domain/settings_model.dart';
import 'features/settings/presentation/providers/settings_provider.dart';

/// Root widget: wires go_router (via [routerProvider]) into a
/// `MaterialApp.router`, and derives the active [ThemeMode] from the user's
/// persisted preference in `settingsProvider`.
class SmartMeetApp extends ConsumerWidget {
  const SmartMeetApp({super.key});

  ThemeMode _themeMode(AppThemeMode mode) {
    return switch (mode) {
      AppThemeMode.system => ThemeMode.system,
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.dark => ThemeMode.dark,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(settingsProvider);
    // Watched purely for its side effect: starts listening for
    // smartmeet://room/<roomId> deep links for the lifetime of the app.
    ref.watch(deepLinkServiceProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode(settings.themeMode),
      routerConfig: router,
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR APP:
// 1. Wrap MaterialApp.router's `builder` with a global error boundary
//    (e.g. catching Flutter framework errors via ErrorWidget.builder) that shows
//    a friendly "something went wrong" screen instead of a red error box in release.
// 2. Migrate providers off `StateNotifierProvider` (pinned to Riverpod 2.x in
//    pubspec.yaml) onto Riverpod 3.x's `Notifier`/`AsyncNotifier` + code generation,
//    which changes provider-rebuild and equality semantics app-wide and is worth
//    doing deliberately rather than as a drive-by version bump.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Medium
