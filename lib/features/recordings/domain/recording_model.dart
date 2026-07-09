/// A recorded session available for playback, as returned by
/// GET /recordings and GET /recordings/:recordingId.
class RecordingModel {
  const RecordingModel({
    required this.id,
    required this.roomId,
    required this.roomName,
    required this.url,
    required this.durationSeconds,
    required this.sizeBytes,
    required this.createdAt,
    this.thumbnailUrl,
  });

  final String id;
  final String roomId;
  final String roomName;
  final String url;
  final int durationSeconds;
  final int sizeBytes;
  final DateTime createdAt;
  final String? thumbnailUrl;

  Duration get duration => Duration(seconds: durationSeconds);

  double get sizeMb => sizeBytes / (1024 * 1024);

  factory RecordingModel.fromJson(Map<String, dynamic> json) {
    return RecordingModel(
      id: (json['id'] ?? json['recordingId'] ?? json['_id']).toString(),
      roomId: (json['room_id'] ?? json['roomId'] ?? '').toString(),
      roomName: json['room_name'] as String? ?? json['roomName'] as String? ?? 'Meeting recording',
      url: json['url'] as String? ?? json['playbackUrl'] as String? ?? '',
      durationSeconds: json['duration_seconds'] as int? ?? json['durationSeconds'] as int? ?? 0,
      sizeBytes: json['size_bytes'] as int? ?? json['sizeBytes'] as int? ?? 0,
      createdAt: DateTime.tryParse((json['created_at'] ?? json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      thumbnailUrl: json['thumbnail_url'] as String? ?? json['thumbnailUrl'] as String?,
    );
  }
}
