/// Connection quality tiers shared across the app. Mirrors the
/// `connection_quality` enum the backend attaches to `RoomParticipant`
/// (excellent/good/fair/poor) so client-computed and server-reported values
/// use the exact same vocabulary.
enum ConnectionQuality { excellent, good, fair, poor }

extension ConnectionQualityX on ConnectionQuality {
  String get label => switch (this) {
        ConnectionQuality.excellent => 'Excellent',
        ConnectionQuality.good => 'Good',
        ConnectionQuality.fair => 'Fair',
        ConnectionQuality.poor => 'Poor',
      };
}

/// Maps raw WebRTC stats (round-trip latency + fractional packet loss) to a
/// coarse [ConnectionQuality] bucket the UI can render as a colored icon.
///
/// Thresholds are intentionally conservative — packet loss dominates the
/// score because it affects perceived video quality more than latency does
/// for a 1:1 conference call (as opposed to, say, competitive gaming).
class ConnectionQualityMapper {
  ConnectionQualityMapper._();

  static ConnectionQuality fromStats({
    required double latencyMs,
    required double packetLossRatio,
  }) {
    if (packetLossRatio >= 0.10 || latencyMs >= 400) {
      return ConnectionQuality.poor;
    }
    if (packetLossRatio >= 0.05 || latencyMs >= 250) {
      return ConnectionQuality.fair;
    }
    if (packetLossRatio >= 0.01 || latencyMs >= 120) {
      return ConnectionQuality.good;
    }
    return ConnectionQuality.excellent;
  }

  static ConnectionQuality fromLabel(String? label) {
    switch (label?.toLowerCase()) {
      case 'excellent':
        return ConnectionQuality.excellent;
      case 'good':
        return ConnectionQuality.good;
      case 'fair':
        return ConnectionQuality.fair;
      case 'poor':
        return ConnectionQuality.poor;
      default:
        return ConnectionQuality.good;
    }
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR CONNECTION_QUALITY:
// 1. Feed a rolling window (last 5 samples) into the mapper instead of instantaneous
//    stats so a single transient spike doesn't flap the UI indicator between tiers.
// 2. Drive automatic video-quality degradation (lower resolution/bitrate via
//    RTCRtpSender.setParameters) directly off this mapper's output for "fair"/"poor"
//    so perceived call quality holds up even as measured quality drops.
// PRIORITY: High
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: High
