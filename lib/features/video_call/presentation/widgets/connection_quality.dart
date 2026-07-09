import 'package:flutter/material.dart';
import '../../../../core/theme/colors.dart';
import '../../../../core/utils/connection_quality.dart';

/// Signal-bar style connection-quality indicator rendered on each
/// participant tile. Distinct from `core/utils/connection_quality.dart`
/// (which holds the pure enum + stats-to-tier mapping logic this widget
/// merely visualizes).
class ConnectionQualityIndicator extends StatelessWidget {
  const ConnectionQualityIndicator({super.key, required this.quality, this.compact = false});

  final ConnectionQuality quality;
  final bool compact;

  Color get _color => switch (quality) {
        ConnectionQuality.excellent => AppColors.qualityExcellent,
        ConnectionQuality.good => AppColors.qualityGood,
        ConnectionQuality.fair => AppColors.qualityFair,
        ConnectionQuality.poor => AppColors.qualityPoor,
      };

  int get _activeBars => switch (quality) {
        ConnectionQuality.excellent => 4,
        ConnectionQuality.good => 3,
        ConnectionQuality.fair => 2,
        ConnectionQuality.poor => 1,
      };

  @override
  Widget build(BuildContext context) {
    final barWidth = compact ? 2.5 : 3.5;
    final maxHeight = compact ? 11.0 : 16.0;

    return Tooltip(
      message: '${quality.label} connection',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(4, (index) {
            final barHeight = maxHeight * ((index + 1) / 4);
            final isActive = index < _activeBars;
            return Container(
              width: barWidth,
              height: barHeight,
              margin: EdgeInsets.only(left: index == 0 ? 0 : 1.5),
              decoration: BoxDecoration(
                color: isActive ? _color : Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(1),
              ),
            );
          }),
        ),
      ),
    );
  }
}
