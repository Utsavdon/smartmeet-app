import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/providers/service_providers.dart';
import '../../../../core/theme/colors.dart';
import '../../../../core/utils/extensions.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/room_provider.dart';
import '../widgets/create_room_dialog.dart';
import '../widgets/room_list_tile.dart';

/// Runs once when HomeScreen first mounts (i.e. once per `.autoDispose`
/// watch lifetime, matching the timing of the `initState` +
/// `addPostFrameCallback` this screen used before): loads the room list and
/// opens the signaling socket. The socket is established here rather than
/// at app startup — only needed once the user is authenticated and past
/// onboarding, so a logged-out user never holds one open.
final _homeScreenBootstrapProvider = FutureProvider.autoDispose<void>((ref) async {
  await ref.read(roomListProvider.notifier).loadRooms();
  final connectionService = ref.read(connectionServiceProvider);
  if (!connectionService.socketService.isConnected) {
    connectionService.connect();
  }
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _createRoom(BuildContext context, WidgetRef ref) async {
    final request = await CreateRoomDialog.show(context);
    if (request == null || !context.mounted) return;

    final room = await ref.read(roomListProvider.notifier).createRoom(
          name: request.name,
          accessType: request.accessType,
          password: request.password,
          maxParticipants: request.maxParticipants,
        );

    if (!context.mounted) return;
    if (room != null) {
      context.push('/call-setup/${room.id}');
    } else {
      final error = ref.read(roomListProvider).errorMessage;
      context.showSnackBar(error ?? 'Failed to create room', isError: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(_homeScreenBootstrapProvider);
    final roomState = ref.watch(roomListProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SmartMeet'),
        actions: [
          IconButton(
            tooltip: 'Connection status',
            icon: const Icon(Icons.network_check_outlined),
            onPressed: () => context.push('/connection-status'),
          ),
          IconButton(
            tooltip: 'Recordings',
            icon: const Icon(Icons.video_library_outlined),
            onPressed: () => context.push('/recordings'),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Text(
                        user?.displayName.initials() ?? '?',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user?.displayName ?? 'Guest', style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(user?.email ?? '', style: context.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Log out'),
                onTap: () async {
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) context.go('/login');
                },
              ),
            ],
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(roomListProvider.notifier).loadRooms(),
        child: Builder(builder: (context) {
          if (roomState.isLoading && roomState.rooms.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (roomState.rooms.isEmpty) {
            return ListView(
              children: [
                SizedBox(height: context.screenSize.height * 0.2),
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: context.colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: context.colors.primary.withValues(alpha: 0.3)),
                    ),
                    child: Icon(Icons.videocam_rounded, size: 28, color: context.colors.primary),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'No active rooms yet',
                  textAlign: TextAlign.center,
                  style: context.textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'Create your first room to start\nmeeting with your team.',
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodyMedium?.copyWith(color: context.colors.outline),
                ),
              ],
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: roomState.rooms.length,
            itemBuilder: (context, index) {
              final room = roomState.rooms[index];
              return RoomListTile(
                room: room,
                onTap: () => context.push('/call-setup/${room.id}'),
              );
            },
          );
        }),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createRoom(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New room'),
      ),
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR HOME_SCREEN:
// 1. Add a "Join by code" text entry alongside the room list for participants who
//    received a room id/invite link outside of the deep-link flow (e.g. via SMS).
// 2. Cache the room list with a stale-while-revalidate pattern so the screen isn't
//    a blank spinner on flaky connections — show last-known rooms immediately.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Medium
