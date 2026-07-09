/// A single in-call chat message, whether it arrived live over
/// `chat:message` or was loaded from `GET /rooms/:roomId/messages` history.
class ChatMessageModel {
  const ChatMessageModel({
    this.id,
    required this.userId,
    required this.username,
    required this.message,
    this.createdAt,
  });

  final String? id;
  final String userId;
  final String username;
  final String message;
  final DateTime? createdAt;

  /// From a live `chat:message` socket event (already unwrapped from the
  /// {event,data,timestamp} envelope by SocketService).
  factory ChatMessageModel.fromSocketPayload(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: json['id']?.toString(),
      userId: (json['userId'] ?? '').toString(),
      username: json['username'] as String? ?? 'Participant',
      message: json['message'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }

  /// From `GET /rooms/:roomId/messages` REST history, where the field is
  /// `body` (see backend/src/models/Message.js) and the author is nested
  /// under `user`, not top-level `username`.
  factory ChatMessageModel.fromHistoryJson(Map<String, dynamic> json) {
    final user = json['user'] as Map?;
    return ChatMessageModel(
      id: json['id']?.toString(),
      userId: (json['userId'] ?? json['user_id'] ?? '').toString(),
      username: (user?['username'] as String?) ?? 'Participant',
      message: json['body'] as String? ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] ?? json['created_at'] ?? '').toString()),
    );
  }
}
