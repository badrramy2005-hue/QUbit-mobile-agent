import 'dart:convert';

import '../../../core/error/app_failure.dart';
import '../../studio/application/studio_service.dart';
import '../../studio/data/studio_repository.dart';
import '../../studio/domain/studio_models.dart';
import '../domain/audio_script.dart';
import '../domain/audio_script_parser.dart';
import '../domain/audio_script_prompts.dart';

class AudioOverviewService {
  AudioOverviewService({
    required this.repository,
    required this.studio,
  });

  final StudioRepository repository;
  final StudioService studio;

  Future<StudioArtifact> generateScript({
    required String notebookId,
    required AudioOverviewMode mode,
  }) async {
    final chunks = await repository.loadContextChunks(notebookId);
    if (chunks.isEmpty) throw const SourceFailure('no_sources');
    final response = await studio.completeText(
      buildAudioScriptPrompt(chunks: chunks, mode: mode),
    );
    final AudioScript script;
    try {
      script = parseAudioScriptResponse(response, mode: mode);
    } on FormatException {
      throw const EmptyResponseFailure();
    }
    return repository.insertArtifact(
      notebookId: notebookId,
      type: 'audio',
      title: script.title,
      payloadJson: jsonEncode(script.toJson()),
    );
  }
}
