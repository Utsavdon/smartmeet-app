import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../../../core/theme/colors.dart';
import '../../../../core/utils/extensions.dart';
import '../../domain/participant_model.dart';
import '../../providers/call_provider.dart';
import 'connection_quality.dart';

/// Renders a single participant's video (or an avatar placeholder when their
/// camera is off / stream hasn't arrived yet), plus overlay chips for
/// mute state, display name, and connection quality.
///
/// The active-speaker ring is driven directly by `participant.isSpeaking`
/// (from `room:participant-presence`) rather than an externally-computed
/// "highlighted" flag — matching Discord's voice-channel pattern where
/// *every* currently-talking tile gets the ring, not just one spotlighted
/// speaker.
///
/// Deliberately still a `StatefulWidget` — the one intentional exception in
/// this app's screens/widgets. [RTCVideoRenderer] is a native platform
/// texture handle keyed to *this exact tile instance*: it must be created
/// and disposed in lockstep with the widget's own mount/unmount, and its
/// `srcObject` must be reassigned imperatively exactly when
/// `participant.stream` changes (see [didUpdateWidget]) — reassigning it
/// unconditionally on every `build()` risks visible texture flicker.
/// Modeling that correctly with a Riverpod `.family` provider is possible
/// but requires either keying the family on the stream's identity (churns
/// through provider instances) or reactively pushing stream updates via
/// `ref.listen` from a *second* provider (real complexity for zero
/// architectural benefit, since this state is 1:1 tile-scoped and never
/// read anywhere else). A plain `State` with `initState`/`didUpdateWidget`/
/// `dispose` is the correct, idiomatic tool for a native controller with
/// exactly this lifecycle shape — see e.g. Riverpod's own guidance that
/// `AnimationController`/`TextEditingController`-shaped resources are fine
/// to keep local. Every other widget in this app that held real
/// application state has been converted to `ConsumerWidget` + Riverpod.
class ParticipantTileWidget extends ConsumerStatefulWidget {
  const ParticipantTileWidget({super.key, required this.participant});

  final ParticipantModel participant;

  @override
  ConsumerState<ParticipantTileWidget> createState() => _ParticipantTileWidgetState();
}

class _ParticipantTileWidgetState extends ConsumerState<ParticipantTileWidget> {
  final RTCVideoRenderer _renderer = RTCVideoRenderer();
  bool _rendererReady = false;

  @override
  void initState() {
    super.initState();
    _initRenderer();
  }

  Future<void> _initRenderer() async {
    await _renderer.initialize();
    _renderer.srcObject = widget.participant.stream;
    // Mirroring is a property of the RTCVideoView widget (see build()
    // below), not of RTCVideoRenderer itself.
    if (mounted) setState(() => _rendererReady = true);
  }

  @override
  void didUpdateWidget(covariant ParticipantTileWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldStream = oldWidget.participant.stream;
    final newStream = widget.participant.stream;
    // A reference-equality check alone isn't enough: flutter_webrtc's
    // `onTrack` fires once per remote track (audio, then video, a moment
    // later) and may hand back the *same* MediaStream Dart object both
    // times with a track added in place, rather than a fresh instance. When
    // that happens `oldStream != newStream` is false and the renderer would
    // never re-attach to pick up the newly-added video track, leaving the
    // tile blank despite a live connection. Comparing track counts too
    // catches that case.
    final changed = oldStream != newStream || oldStream?.getTracks().length != newStream?.getTracks().length;
    if (changed) {
      _renderer.srcObject = newStream;
    }
  }

  @override
  void dispose() {
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final participant = widget.participant;
    final hasVideo = _rendererReady && participant.stream != null && participant.isCameraOn;
    final reactions = ref.watch(
      callProvider.select((s) => s.reactions.where((r) => r.userId == participant.id).toList()),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: AppColors.tileBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: participant.isSpeaking ? AppColors.activeSpeakerBorder : Colors.white.withValues(alpha: 0.06),
          width: participant.isSpeaking ? 2 : 1,
        ),
        boxShadow: participant.isSpeaking
            ? [BoxShadow(color: AppColors.activeSpeakerBorder.withValues(alpha: 0.35), blurRadius: 14, spreadRadius: 1)]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasVideo)
            RTCVideoView(
              _renderer,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              mirror: participant.isLocal,
            )
          else
            DecoratedBox(
              decoration: const BoxDecoration(color: AppColors.tileBackground),
              child: Center(
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
                  child: Center(
                    child: Text(
                      participant.displayName.initials(),
                      style: const TextStyle(fontSize: 22, color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
          // Bottom gradient scrim for name/badge legibility over any video content.
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 46,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0x8A000000), Colors.transparent],
                ),
              ),
            ),
          ),
          Positioned(
            left: 9,
            right: 9,
            bottom: 8,
            child: Row(
              children: [
                if (participant.isMuted) ...[
                  const Icon(Icons.mic_off_rounded, size: 13, color: AppColors.mutedIndicator),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    participant.isLocal ? '${participant.displayName} (You)' : participant.displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      shadows: [Shadow(color: Colors.black45, blurRadius: 3)],
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Spacer(),
                ConnectionQualityIndicator(quality: participant.connectionQuality, compact: true),
              ],
            ),
          ),
          if (participant.isHandRaised)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.65), shape: BoxShape.circle),
                alignment: Alignment.center,
                child: const Text('✋', style: TextStyle(fontSize: 15)),
              ),
            ),
          ...reactions.map(
            (r) => _FloatingReaction(key: ValueKey(r.id), emoji: r.emoji),
          ),
        ],
      ),
    );
  }
}

/// A single emoji that drifts upward and fades out over ~4s, matching the
/// lifetime call_provider keeps the corresponding [ActiveReaction] alive
/// for. Purely decorative — removed from the tree entirely once its parent
/// (`_ParticipantTileWidgetState.build`) stops including it, since the
/// reaction has already been dropped from provider state by then.
class _FloatingReaction extends StatefulWidget {
  const _FloatingReaction({super.key, required this.emoji});

  final String emoji;

  @override
  State<_FloatingReaction> createState() => _FloatingReactionState();
}

class _FloatingReactionState extends State<_FloatingReaction> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 3800))..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        final opacity = t < 0.1 ? t / 0.1 : (t > 0.75 ? (1 - t) / 0.25 : 1.0);
        return Positioned(
          bottom: 40 + (t * 90),
          left: 24,
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Text(widget.emoji, style: const TextStyle(fontSize: 24)),
          ),
        );
      },
    );
  }
}
