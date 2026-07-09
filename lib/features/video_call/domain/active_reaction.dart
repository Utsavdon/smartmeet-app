/// A single floating emoji reaction, auto-removed a few seconds after
/// arriving (see call_provider's REACTION_LIFETIME). Not persisted —
/// purely a live UI effect, mirroring the web client's ActiveReaction.
class ActiveReaction {
  const ActiveReaction({
    required this.id,
    required this.userId,
    required this.username,
    required this.emoji,
  });

  final String id;
  final String userId;
  final String username;
  final String emoji;
}
