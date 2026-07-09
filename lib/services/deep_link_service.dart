import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:go_router/go_router.dart';
import '../core/utils/logger.dart';

/// Captures `smartmeet://room/<roomId>` invite links — both a cold-start
/// launch link and links opened while the app is already running — via the
/// `app_links` package, and navigates go_router to the matching internal
/// `/room/<roomId>` route (which itself redirects into `/call-setup/<roomId>`).
///
/// The native Android intent-filter (AndroidManifest.xml) and iOS
/// URL-scheme entry only get the OS to launch/resume the app with the
/// link — until this class existed, nothing on the Dart side ever read the
/// incoming URI, so tapping an invite link opened the app but did nothing.
class DeepLinkService {
  DeepLinkService({required this.router});

  final GoRouter router;
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;

  Future<void> initialize() async {
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) _handleUri(initialUri);
    } catch (e) {
      AppLogger.warning('Failed to read initial deep link: $e');
    }

    _linkSub = _appLinks.uriLinkStream.listen(
      _handleUri,
      onError: (Object e) => AppLogger.warning('Deep link stream error: $e'),
    );
  }

  void _handleUri(Uri uri) {
    AppLogger.info('Received deep link: $uri');
    // smartmeet://room/<roomId> — see AndroidManifest.xml's intent-filter
    // (android:scheme="smartmeet" android:host="room") and
    // AppConstants.deepLinkScheme/deepLinkHost.
    if (uri.host == 'room' && uri.pathSegments.isNotEmpty) {
      router.go('/room/${uri.pathSegments.first}');
    } else {
      AppLogger.warning('Unrecognized deep link shape, ignoring: $uri');
    }
  }

  void dispose() {
    _linkSub?.cancel();
  }
}
