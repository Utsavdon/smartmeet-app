import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/colors.dart';
import '../../../core/utils/extensions.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../domain/settings_model.dart';
import 'providers/settings_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (user != null)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.colors.outlineVariant),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text(
                      user.displayName.initials(),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.displayName, style: context.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(user.email, style: context.textTheme.bodySmall?.copyWith(color: context.colors.outline)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const _SectionHeader('Appearance'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<AppThemeMode>(
              segments: const [
                ButtonSegment(value: AppThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto_rounded, size: 16)),
                ButtonSegment(value: AppThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_rounded, size: 16)),
                ButtonSegment(value: AppThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_rounded, size: 16)),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (selection) => notifier.setThemeMode(selection.first),
            ),
          ),
          const Divider(height: 32),
          const _SectionHeader('Call quality'),
          SwitchListTile(
            title: const Text('Background noise suppression'),
            subtitle: const Text('Reduces ambient noise on your microphone'),
            value: settings.backgroundNoiseSuppression,
            onChanged: notifier.setNoiseSuppression,
          ),
          SwitchListTile(
            title: const Text('Automatic quality degradation'),
            subtitle: const Text('Lower video quality automatically on poor connections'),
            value: settings.autoDegradeVideoQuality,
            onChanged: notifier.setAutoDegradeQuality,
          ),
          const Divider(height: 32),
          const _SectionHeader('Privacy'),
          SwitchListTile(
            title: const Text('Anonymized usage analytics'),
            subtitle: const Text('Helps us improve call reliability'),
            value: settings.analyticsEnabled,
            onChanged: notifier.setAnalyticsEnabled,
          ),
          const Divider(height: 32),
          const _SectionHeader('About'),
          const ListTile(
            leading: Icon(Icons.info_outline_rounded),
            title: Text('SmartMeet'),
            subtitle: Text('Live video collaboration platform'),
          ),
          ListTile(
            leading: const Icon(Icons.network_check_rounded),
            title: const Text('Connection status'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/connection-status'),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
              ),
              onPressed: () async {
                await ref.read(authProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Log out'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR SETTINGS_SCREEN:
// 1. Wire "Background noise suppression" to an actual native platform channel
//    (see webrtc_service.dart's improvement notes) — today the toggle only
//    persists a preference bit with no runtime effect since flutter_webrtc doesn't
//    implement ML-based noise suppression itself.
// 2. Add a "Clear cached recordings" action once recordings_screen.dart gains
//    on-disk caching, so storage usage stays user-controllable.
// PRIORITY: High
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Medium
