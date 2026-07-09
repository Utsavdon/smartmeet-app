import '../../../config/constants.dart';

/// Mirrors the backend's Room entity: id, name, host_id, is_active,
/// access_type (public/private/password), max_participants, created_at.
class RoomModel {
  const RoomModel({
    required this.id,
    required this.name,
    required this.hostId,
    required this.isActive,
    required this.accessType,
    required this.maxParticipants,
    required this.createdAt,
    this.participantCount = 0,
  });

  final String id;
  final String name;
  final String hostId;
  final bool isActive;
  final RoomAccessType accessType;
  final int maxParticipants;
  final DateTime createdAt;
  final int participantCount;

  factory RoomModel.fromJson(Map<String, dynamic> json) {
    return RoomModel(
      id: (json['id'] ?? json['roomId'] ?? json['_id']).toString(),
      name: json['name'] as String? ?? 'Untitled room',
      hostId: (json['host_id'] ?? json['hostId'] ?? '').toString(),
      isActive: json['is_active'] as bool? ?? json['isActive'] as bool? ?? true,
      accessType: RoomAccessTypeX.fromApiValue(
        json['access_type'] as String? ?? json['accessType'] as String?,
      ),
      maxParticipants:
          json['max_participants'] as int? ?? json['maxParticipants'] as int? ?? AppConstants.defaultMaxParticipants,
      createdAt: DateTime.tryParse(
            (json['created_at'] ?? json['createdAt'] ?? '').toString(),
          ) ??
          DateTime.now(),
      participantCount:
          json['participant_count'] as int? ?? json['participantCount'] as int? ?? 0,
    );
  }
}

/// Mirrors the backend's RoomParticipant entity: role, is_muted,
/// is_camera_on, connection_quality.
class RoomParticipantModel {
  const RoomParticipantModel({
    required this.userId,
    required this.displayName,
    required this.role,
    required this.isMuted,
    required this.isCameraOn,
    required this.connectionQuality,
  });

  final String userId;
  final String displayName;
  final ParticipantRole role;
  final bool isMuted;
  final bool isCameraOn;
  final String connectionQuality;

  factory RoomParticipantModel.fromJson(Map<String, dynamic> json) {
    // Backend's GET /rooms/:roomId/participants (roomController.js) nests the
    // username under a `user` object rather than a top-level display_name.
    final user = json['user'] as Map?;
    return RoomParticipantModel(
      userId: (json['user_id'] ?? json['userId'] ?? json['id']).toString(),
      displayName: (user?['username'] as String?) ??
          json['display_name'] as String? ??
          json['displayName'] as String? ??
          'Guest',
      role: ParticipantRoleX.fromApiValue(json['role'] as String?),
      isMuted: json['is_muted'] as bool? ?? json['isMuted'] as bool? ?? false,
      isCameraOn: json['is_camera_on'] as bool? ?? json['isCameraOn'] as bool? ?? true,
      connectionQuality:
          json['connection_quality'] as String? ?? json['connectionQuality'] as String? ?? 'good',
    );
  }
}
