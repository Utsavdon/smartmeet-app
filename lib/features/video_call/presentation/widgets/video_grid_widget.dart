import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/participant_model.dart';
import 'participant_tile_widget.dart';

/// Lays participant tiles out in a responsive grid: 1 participant fills the
/// screen, 2 stack side-by-side (or top/bottom on narrow screens), and 3+
/// wrap into a near-square grid sized to fit the available space.
class VideoGridWidget extends StatelessWidget {
  const VideoGridWidget({super.key, required this.participants});

  final List<ParticipantModel> participants;

  int _columnsFor(int count, double aspectRatio) {
    if (count <= 1) return 1;
    if (count == 2) return aspectRatio < 1 ? 1 : 2;
    if (count <= 4) return 2;
    if (count <= 9) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    if (participants.isEmpty) {
      return const Center(
        child: Text('Waiting for participants…', style: TextStyle(color: Colors.white70)),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final aspectRatio = constraints.maxWidth / math.max(constraints.maxHeight, 1);
        final columns = _columnsFor(participants.length, aspectRatio);
        final rows = (participants.length / columns).ceil();
        final tileWidth = constraints.maxWidth / columns;
        final tileHeight = constraints.maxHeight / rows;

        return Padding(
          padding: const EdgeInsets.all(6),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: participants.map((participant) {
              return SizedBox(
                width: tileWidth - 6,
                height: tileHeight - 6,
                child: ParticipantTileWidget(participant: participant),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR VIDEO_GRID_WIDGET:
// 1. Add a "spotlight" / pinned-speaker layout mode (one large tile + a filmstrip of
//    the rest) for rooms with many participants, since an equal-size grid degrades
//    usability past ~6 tiles on a phone screen.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Medium
