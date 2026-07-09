import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/providers/service_providers.dart';
import '../../data/repositories/recordings_repository.dart';
import '../../domain/recording_model.dart';

final recordingsRepositoryProvider = Provider<RecordingsRepository>((ref) {
  return RecordingsRepository(apiService: ref.watch(apiServiceProvider));
});

class RecordingsState {
  const RecordingsState({this.recordings = const [], this.isLoading = false, this.errorMessage});

  final List<RecordingModel> recordings;
  final bool isLoading;
  final String? errorMessage;

  RecordingsState copyWith({
    List<RecordingModel>? recordings,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RecordingsState(
      recordings: recordings ?? this.recordings,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class RecordingsNotifier extends StateNotifier<RecordingsState> {
  RecordingsNotifier(this._repository) : super(const RecordingsState());

  final RecordingsRepository _repository;

  Future<void> loadRecordings() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final recordings = await _repository.getRecordings();
      state = state.copyWith(recordings: recordings, isLoading: false);
    } on AppException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    }
  }
}

final recordingsProvider = StateNotifierProvider<RecordingsNotifier, RecordingsState>((ref) {
  return RecordingsNotifier(ref.watch(recordingsRepositoryProvider));
});
