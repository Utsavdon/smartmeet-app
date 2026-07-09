import '../../../../config/constants.dart';
import '../../../../services/api_service.dart';
import '../../domain/room_model.dart';

/// Translates raw /rooms API responses into [RoomModel]/[RoomParticipantModel]
/// domain objects for the home + video_call features.
class RoomRepository {
  RoomRepository({required this.apiService});

  final ApiService apiService;

  Future<List<RoomModel>> getRooms({int page = 1, int pageSize = AppConstants.roomsPageSize}) async {
    final json = await apiService.getRooms(page: page, pageSize: pageSize);
    final list = (json['rooms'] ?? json['data'] ?? []) as List<dynamic>;
    return list.map((e) => RoomModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<RoomModel> getRoom(String roomId) async {
    final json = await apiService.getRoom(roomId);
    final data = (json['room'] ?? json) as Map<String, dynamic>;
    return RoomModel.fromJson(data);
  }

  Future<RoomModel> createRoom({
    required String name,
    required RoomAccessType accessType,
    String? password,
    int? maxParticipants,
  }) async {
    final json = await apiService.createRoom(
      name: name,
      accessType: accessType.apiValue,
      password: password,
      maxParticipants: maxParticipants,
    );
    final data = (json['room'] ?? json) as Map<String, dynamic>;
    return RoomModel.fromJson(data);
  }

  Future<void> joinRoom(String roomId, {String? password}) async {
    await apiService.joinRoom(roomId, password: password);
  }

  Future<void> leaveRoom(String roomId) async {
    await apiService.leaveRoom(roomId);
  }

  Future<List<RoomParticipantModel>> getParticipants(String roomId) async {
    final json = await apiService.getRoomParticipants(roomId);
    final list = (json['participants'] ?? json['data'] ?? []) as List<dynamic>;
    return list.map((e) => RoomParticipantModel.fromJson(e as Map<String, dynamic>)).toList();
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR ROOM_REPOSITORY:
// 1. Add local caching (e.g. a simple in-memory TTL cache) for getRooms() so
//    HomeScreen renders instantly from cache on repeat visits while a background
//    refresh silently updates the list.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Medium
