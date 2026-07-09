import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../../core/providers/service_providers.dart';
import '../../../core/utils/connection_quality.dart';
import '../../../core/utils/logger.dart';
import 'call_provider.dart';

/// Per-participant bandwidth/latency snapshot derived from
/// `RTCPeerConnection.getStats()`, used to render `connection_quality.dart`
/// widgets and to feed presence-quality updates back over the socket.
class ParticipantMetrics {
  const ParticipantMetrics({
    required this.participantId,
    required this.quality,
    required this.latencyMs,
    required this.packetLossRatio,
    required this.bitrateKbps,
  });

  final String participantId;
  final ConnectionQuality quality;
  final double latencyMs;
  final double packetLossRatio;
  final double bitrateKbps;
}

/// Polls WebRTC stats for every active peer connection on a fixed interval
/// and republishes a [ConnectionQuality] per participant, plus emits the
/// local participant's quality to the signaling server so remote peers can
/// render our tile's indicator too.
class MetricsNotifier extends StateNotifier<Map<String, ParticipantMetrics>> {
  MetricsNotifier(this._ref) : super(const {}) {
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _poll());
  }

  final Ref _ref;
  Timer? _timer;
  final Map<String, double> _lastBytesReceived = {};

  Future<void> _poll() async {
    final callState = _ref.read(callProvider);
    if (callState.phase != CallConnectionPhase.active) return;

    final webrtcService = _ref.read(webrtcServiceProvider);
    final socketService = _ref.read(socketServiceProvider);
    final updated = <String, ParticipantMetrics>{};

    for (final participant in callState.remoteParticipants) {
      try {
        final reports = await webrtcService.getStatsFor(participant.id);
        final metrics = _extractMetrics(participant.id, reports);
        updated[participant.id] = metrics;
      } catch (e) {
        AppLogger.debug('Failed to read stats for ${participant.id}: $e');
      }
    }

    if (updated.isNotEmpty) {
      state = {...state, ...updated};

      // Report our own (aggregate best-effort) quality up to the signaling
      // server so remote participants can render our connection indicator.
      final worst = updated.values.fold<ConnectionQuality>(
        ConnectionQuality.excellent,
        (acc, m) => m.quality.index > acc.index ? m.quality : acc,
      );
      if (callState.roomId != null) {
        socketService.sendConnectionQuality(
          roomId: callState.roomId!,
          latencyMs: updated.values.map((m) => m.latencyMs).fold(0.0, (a, b) => a + b) /
              updated.length,
          packetLossRatio:
              updated.values.map((m) => m.packetLossRatio).fold(0.0, (a, b) => a + b) / updated.length,
        );
        AppLogger.debug('Aggregate outgoing quality: $worst');
      }
    }
  }

  ParticipantMetrics _extractMetrics(String participantId, List<StatsReport> reports) {
    double packetsLost = 0;
    double packetsReceived = 0;
    double roundTripTimeMs = 80;
    double bytesReceived = 0;

    for (final report in reports) {
      final values = report.values;
      if (report.type == 'inbound-rtp' && values['kind'] == 'video') {
        packetsLost = (values['packetsLost'] as num?)?.toDouble() ?? packetsLost;
        packetsReceived = (values['packetsReceived'] as num?)?.toDouble() ?? packetsReceived;
        bytesReceived = (values['bytesReceived'] as num?)?.toDouble() ?? bytesReceived;
      }
      if (report.type == 'candidate-pair' && values['state'] == 'succeeded') {
        final rtt = values['currentRoundTripTime'] as num?;
        if (rtt != null) {
          roundTripTimeMs = rtt.toDouble() * 1000;
        }
      }
    }

    final totalPackets = packetsLost + packetsReceived;
    final lossRatio = totalPackets > 0 ? packetsLost / totalPackets : 0.0;

    final previousBytes = _lastBytesReceived[participantId] ?? bytesReceived;
    final deltaBytes = (bytesReceived - previousBytes).clamp(0, double.infinity);
    _lastBytesReceived[participantId] = bytesReceived;
    final bitrateKbps = (deltaBytes * 8) / 1000 / 3; // 3s poll interval

    final quality = ConnectionQualityMapper.fromStats(
      latencyMs: roundTripTimeMs,
      packetLossRatio: lossRatio,
    );

    return ParticipantMetrics(
      participantId: participantId,
      quality: quality,
      latencyMs: roundTripTimeMs,
      packetLossRatio: lossRatio,
      bitrateKbps: bitrateKbps,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final metricsProvider =
    StateNotifierProvider.autoDispose<MetricsNotifier, Map<String, ParticipantMetrics>>((ref) {
  return MetricsNotifier(ref);
});

// ⚡ IMPROVEMENT SUGGESTIONS FOR METRICS_PROVIDER:
// 1. Widen polling interval adaptively (e.g. 5-10s) when quality has been
//    "excellent" for a while, and tighten it (1-2s) when degrading, to reduce
//    battery/CPU cost of getStats() during long stable calls.
// 2. Surface bitrateKbps in the UI (not just quality tier) for power users /
//    debugging, e.g. a long-press on connection_quality.dart's indicator.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Medium
