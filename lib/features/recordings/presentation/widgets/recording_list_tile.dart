import 'package:flutter/material.dart';
import '../../../../core/utils/extensions.dart';
import '../../domain/recording_model.dart';

class RecordingListTile extends StatelessWidget {
  const RecordingListTile({super.key, required this.recording, required this.onTap});

  final RecordingModel recording;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: context.colors.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: context.colors.primary.withValues(alpha: 0.3)),
          ),
          child: Icon(Icons.play_arrow_rounded, color: context.colors.primary),
        ),
        title: Text(recording.roomName, style: context.textTheme.titleMedium),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            '${recording.duration.toClock()} · ${recording.sizeMb.toStringAsFixed(1)} MB · ${recording.createdAt.toRelative()}',
            style: context.textTheme.bodySmall?.copyWith(color: context.colors.outline),
          ),
        ),
        trailing: Icon(Icons.chevron_right_rounded, color: context.colors.outline),
      ),
    );
  }
}
