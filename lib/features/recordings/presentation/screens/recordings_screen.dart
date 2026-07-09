import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import '../providers/recordings_provider.dart';
import '../widgets/recording_list_tile.dart';
import '../../domain/recording_model.dart';

/// Runs once when RecordingsScreen first mounts, matching the previous
/// `initState` timing.
final _recordingsBootstrapProvider = FutureProvider.autoDispose<void>((ref) {
  return ref.read(recordingsProvider.notifier).loadRecordings();
});

class RecordingsScreen extends ConsumerWidget {
  const RecordingsScreen({super.key});

  void _openPlayer(BuildContext context, RecordingModel recording) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _RecordingPlayerScreen(recording: recording)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(_recordingsBootstrapProvider);
    final state = ref.watch(recordingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Recordings')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(recordingsProvider.notifier).loadRecordings(),
        child: Builder(builder: (context) {
          if (state.isLoading && state.recordings.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.errorMessage != null && state.recordings.isEmpty) {
            return ListView(
              children: [
                const SizedBox(height: 120),
                Icon(Icons.error_outline_rounded, size: 48, color: Theme.of(context).colorScheme.error),
                const SizedBox(height: 12),
                Center(child: Text(state.errorMessage!)),
              ],
            );
          }
          if (state.recordings.isEmpty) {
            return ListView(
              children: [
                const SizedBox(height: 120),
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)),
                    ),
                    child: Icon(Icons.movie_creation_outlined, size: 28, color: Theme.of(context).colorScheme.primary),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text('No recordings yet', style: Theme.of(context).textTheme.titleLarge),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Text(
                      'Your past meeting recordings will appear here once recording upload is enabled.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.outline),
                    ),
                  ),
                ),
              ],
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: state.recordings.length,
            itemBuilder: (context, index) {
              final recording = state.recordings[index];
              return RecordingListTile(recording: recording, onTap: () => _openPlayer(context, recording));
            },
          );
        }),
      ),
    );
  }
}

/// Creates and initializes a [VideoPlayerController] for a recording URL,
/// disposing it via `ref.onDispose` when the player screen is popped and
/// this `.autoDispose.family` provider loses its last watcher — the
/// Riverpod-managed equivalent of `State.dispose()`.
final _recordingPlayerControllerProvider =
    FutureProvider.autoDispose.family<VideoPlayerController, String>((ref, url) async {
  final controller = VideoPlayerController.networkUrl(Uri.parse(url));
  ref.onDispose(controller.dispose);
  await controller.initialize();
  await controller.play();
  return controller;
});

class _RecordingPlayerScreen extends ConsumerWidget {
  const _RecordingPlayerScreen({required this.recording});

  final RecordingModel recording;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controllerAsync = ref.watch(_recordingPlayerControllerProvider(recording.url));

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(recording.roomName),
      ),
      body: Center(
        child: controllerAsync.when(
          data: (controller) => AspectRatio(
            aspectRatio: controller.value.aspectRatio == 0 ? 16 / 9 : controller.value.aspectRatio,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                VideoPlayer(controller),
                VideoProgressIndicator(controller, allowScrubbing: true),
              ],
            ),
          ),
          loading: () => const CircularProgressIndicator(color: Colors.white),
          error: (error, _) => Text('Failed to load recording: $error', style: const TextStyle(color: Colors.white)),
        ),
      ),
      floatingActionButton: controllerAsync.maybeWhen(
        data: (controller) => _PlayPauseButton(controller: controller),
        orElse: () => null,
      ),
    );
  }
}

/// Reflects and toggles [controller]'s own play/pause state. Uses
/// `ValueListenableBuilder` (VideoPlayerController is itself a
/// `ValueListenable<VideoPlayerValue>`) rather than `setState`, since the
/// controller already broadcasts its own state changes — no separate state
/// container needed for a value that already IS observable.
class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({required this.controller});

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return FloatingActionButton(
          onPressed: () => value.isPlaying ? controller.pause() : controller.play(),
          child: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
        );
      },
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR RECORDINGS_SCREEN:
// 1. Add resumable/chunked download-and-cache-to-disk playback (e.g. via
//    `just_audio`/`better_player`-style caching) so re-watching a recording on a
//    poor connection doesn't re-stream the whole file every time.
// 2. Add pagination (infinite scroll) using AppConstants.recordingsPageSize instead
//    of loading a single page of recordings.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Medium
