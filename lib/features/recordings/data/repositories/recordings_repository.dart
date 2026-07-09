import '../../../../config/constants.dart';
import '../../../../services/api_service.dart';
import '../../domain/recording_model.dart';

class RecordingsRepository {
  RecordingsRepository({required this.apiService});

  final ApiService apiService;

  Future<List<RecordingModel>> getRecordings({
    int page = 1,
    int pageSize = AppConstants.recordingsPageSize,
  }) async {
    final json = await apiService.getRecordings(page: page, pageSize: pageSize);
    final list = (json['recordings'] ?? json['data'] ?? []) as List<dynamic>;
    return list.map((e) => RecordingModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<RecordingModel> getRecording(String recordingId) async {
    final json = await apiService.getRecording(recordingId);
    final data = (json['recording'] ?? json) as Map<String, dynamic>;
    return RecordingModel.fromJson(data);
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR RECORDINGS_REPOSITORY:
// 1. Recompress recordings server-side into an adaptive-bitrate ladder (e.g. HLS)
//    so mobile playback on cellular doesn't have to download the same high-bitrate
//    file used for desktop playback — this is a backend concern but the client
//    should request/prefer a lower-bitrate variant via a `quality` query param.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: High
// IMPACT: Medium
