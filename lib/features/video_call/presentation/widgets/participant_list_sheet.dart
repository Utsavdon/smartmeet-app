import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../config/constants.dart';
import '../../domain/participant_model.dart';
import '../../providers/call_provider.dart';

/// Modal bottom sheet listing every participant, with host/moderator-only
/// mute/kick actions. Watches `call_provider` directly (like
/// [ChatPanelSheet]) so the roster stays live while the sheet is open.
class ParticipantListSheet extends ConsumerWidget {
  const ParticipantListSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ParticipantListSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final participants = ref.watch(callProvider.select((s) => s.participants.values.toList()));
    final canModerate = ref.watch(callProvider.select((s) => s.isLocalHostOrModerator));

    final ordered = [...participants]..sort((a, b) {
        if (a.isLocal) return -1;
        if (b.isLocal) return 1;
        return a.displayName.compareTo(b.displayName);
      });

    return FractionallySizedBox(
      heightFactor: 0.7,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0xFF15171F),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(999)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Text(
                    'Participants — ${participants.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: ordered.length,
                itemBuilder: (context, index) {
                  final p = ordered[index];
                  return _ParticipantRow(
                    participant: p,
                    canModerate: canModerate && !p.isLocal && p.role != ParticipantRole.host,
                    onMute: () => ref.read(callProvider.notifier).muteParticipant(p.id),
                    onKick: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('Remove ${p.displayName}?'),
                          content: const Text('They will be disconnected from the call immediately.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Remove', style: TextStyle(color: Colors.redAccent)),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) ref.read(callProvider.notifier).kickParticipant(p.id);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParticipantRow extends StatelessWidget {
  const _ParticipantRow({
    required this.participant,
    required this.canModerate,
    required this.onMute,
    required this.onKick,
  });

  final ParticipantModel participant;
  final bool canModerate;
  final VoidCallback onMute;
  final VoidCallback onKick;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: const Color(0xFF5865F2),
            child: Text(
              participant.displayName.isNotEmpty ? participant.displayName[0].toUpperCase() : '?',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  participant.isLocal ? '${participant.displayName} (you)' : participant.displayName,
                  style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
                if (participant.role != ParticipantRole.participant)
                  Text(
                    participant.role == ParticipantRole.host ? 'Host' : 'Moderator',
                    style: const TextStyle(color: Color(0xFFF0B232), fontSize: 11, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
          if (participant.isMuted) const Icon(Icons.mic_off_rounded, color: Colors.white38, size: 16),
          if (canModerate) ...[
            const SizedBox(width: 8),
            if (!participant.isMuted)
              IconButton(
                onPressed: onMute,
                icon: const Icon(Icons.mic_off_rounded, size: 18, color: Colors.white70),
                tooltip: 'Mute ${participant.displayName}',
              ),
            IconButton(
              onPressed: onKick,
              icon: const Icon(Icons.person_remove_rounded, size: 18, color: Colors.redAccent),
              tooltip: 'Remove ${participant.displayName}',
            ),
          ],
        ],
      ),
    );
  }
}
