import '../../../../services/api_service.dart';
import '../../../home/domain/room_model.dart';
import '../../domain/chat_message_model.dart';

/// Thin data-layer wrapper for call-adjacent REST calls (joining/leaving a
/// room and fetching the current roster before socket presence events take
/// over). Kept separate from `home`'s `RoomRepository` so `video_call`
/// doesn't need to depend on the home feature's presentation layer.
class CallRepository {
  CallRepository({required this.apiService});

  final ApiService apiService;

  Future<void> joinRoom(String roomId, {String? password}) async {
    await apiService.joinRoom(roomId, password: password);
  }

  Future<void> leaveRoom(String roomId) async {
    await apiService.leaveRoom(roomId);
  }

  Future<RoomModel> getRoom(String roomId) async {
    final json = await apiService.getRoom(roomId);
    final data = (json['room'] ?? json) as Map<String, dynamic>;
    return RoomModel.fromJson(data);
  }

  Future<List<RoomParticipantModel>> getParticipants(String roomId) async {
    final json = await apiService.getRoomParticipants(roomId);
    final list = (json['participants'] ?? json['data'] ?? []) as List<dynamic>;
    return list.map((e) => RoomParticipantModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<ChatMessageModel>> getMessages(String roomId) async {
    final json = await apiService.getRoomMessages(roomId);
    final list = (json['messages'] ?? []) as List<dynamic>;
    return list.map((e) => ChatMessageModel.fromHistoryJson(e as Map<String, dynamic>)).toList();
  }
}
