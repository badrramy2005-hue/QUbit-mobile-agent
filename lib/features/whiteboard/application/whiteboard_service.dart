import 'dart:convert';

import '../../../core/error/app_failure.dart';
import '../../studio/application/studio_service.dart';
import '../../studio/data/studio_repository.dart';
import '../../studio/domain/studio_models.dart';
import '../domain/whiteboard_prompt.dart';
import '../domain/whiteboard_timeline.dart';

class WhiteboardService {
  WhiteboardService({required this.repository, required this.studio});

  final StudioRepository repository;
  final StudioService studio;

  Future<StudioArtifact> generateTimeline({
    required String notebookId,
  }) async {
    final chunks = await repository.loadContextChunks(notebookId);
    if (chunks.isEmpty) throw const SourceFailure('no_sources');
    final response = await studio.completeText(
      buildWhiteboardPrompt(chunks: chunks),
    );
    final WhiteboardTimeline timeline;
    try {
      timeline = parseWhiteboardResponse(response);
    } on FormatException {
      throw const EmptyResponseFailure();
    }
    return repository.insertArtifact(
      notebookId: notebookId,
      type: 'whiteboard',
      title: timeline.title,
      payloadJson: jsonEncode(timeline.toJson()),
    );
  }
}
