import 'package:flutter/material.dart';
import '../../../../config/constants.dart';
import '../../../../core/theme/colors.dart';
import '../../../../core/utils/extensions.dart';
import '../../domain/room_model.dart';

class RoomListTile extends StatelessWidget {
  const RoomListTile({super.key, required this.room, required this.onTap});

  final RoomModel room;
  final VoidCallback onTap;

  IconData get _accessIcon => switch (room.accessType) {
        RoomAccessType.public => Icons.public_rounded,
        RoomAccessType.private => Icons.lock_outline_rounded,
        RoomAccessType.password => Icons.key_rounded,
      };

  Color get _accessColor => switch (room.accessType) {
        RoomAccessType.public => const Color(0xFF4ADE80),
        RoomAccessType.private => const Color(0xFFFBBF24),
        RoomAccessType.password => AppColors.primaryHover,
      };

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardTheme.color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.colors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: _accessColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_accessIcon, size: 12, color: _accessColor),
                        const SizedBox(width: 5),
                        Text(
                          room.accessType.label.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                            color: _accessColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.people_outline_rounded, size: 14, color: context.colors.outline),
                      const SizedBox(width: 4),
                      Text('${room.maxParticipants}', style: context.textTheme.bodySmall?.copyWith(color: context.colors.outline)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(room.name, style: context.textTheme.titleMedium),
              const SizedBox(height: 10),
              Divider(height: 1, color: context.colors.outlineVariant),
              const SizedBox(height: 10),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Join meeting',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.primaryHover),
                  ),
                  Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.primaryHover),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
