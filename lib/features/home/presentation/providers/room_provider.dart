import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../config/constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/providers/service_providers.dart';
import '../../data/repositories/room_repository.dart';
import '../../domain/room_model.dart';

final roomRepositoryProvider = Provider<RoomRepository>((ref) {
  return RoomRepository(apiService: ref.watch(apiServiceProvider));
});

class RoomListState {
  const RoomListState({
    this.rooms = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  final List<RoomModel> rooms;
  final bool isLoading;
  final String? errorMessage;

  RoomListState copyWith({
    List<RoomModel>? rooms,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RoomListState(
      rooms: rooms ?? this.rooms,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Drives HomeScreen's room list: fetch, pull-to-refresh, and create-room.
class RoomListNotifier extends StateNotifier<RoomListState> {
  RoomListNotifier(this._repository) : super(const RoomListState());

  final RoomRepository _repository;

  Future<void> loadRooms() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final rooms = await _repository.getRooms();
      state = state.copyWith(rooms: rooms, isLoading: false);
    } on AppException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    }
  }

  Future<RoomModel?> createRoom({
    required String name,
    required RoomAccessType accessType,
    String? password,
    int? maxParticipants,
  }) async {
    try {
      final room = await _repository.createRoom(
        name: name,
        accessType: accessType,
        password: password,
        maxParticipants: maxParticipants,
      );
      state = state.copyWith(rooms: [room, ...state.rooms]);
      return room;
    } on AppException catch (e) {
      state = state.copyWith(errorMessage: e.message);
      return null;
    }
  }
}

final roomListProvider = StateNotifierProvider<RoomListNotifier, RoomListState>((ref) {
  return RoomListNotifier(ref.watch(roomRepositoryProvider));
});

// ⚡ IMPROVEMENT SUGGESTIONS FOR ROOM_PROVIDER:
// 1. Add pagination support (infinite scroll using AppConstants.roomsPageSize) instead
//    of a single unpaged fetch, since room lists will grow unbounded in production.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Medium
