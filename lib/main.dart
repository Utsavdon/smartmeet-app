import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'config/app_config.dart';
import 'core/network/connection_manager.dart';
import 'core/providers/service_providers.dart';
import 'core/utils/logger.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  // Keep the native splash/launch screen visible until our own bootstrap
  // (dotenv + storage + connectivity) has finished, avoiding a flash of an
  // unstyled frame before SplashScreen takes over.
  widgetsBinding.deferFirstFrame();

  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    // Falls back to EnvModel's hard-coded defaults (see core/models/env_model.dart)
    // when no .env is bundled, e.g. a CI build that forgot to copy .env.example.
    AppLogger.warning(
        'No .env file found, falling back to default configuration: $e');
  }

  AppConfig.load();

  final storageService = await StorageService.create();
  final connectionManager = ConnectionManager();
  await connectionManager.initialize();

  widgetsBinding.allowFirstFrame();

  runApp(
    ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storageService),
        connectionManagerProvider.overrideWithValue(connectionManager),
      ],
      child: const SmartMeetApp(),
    ),
  );
}
