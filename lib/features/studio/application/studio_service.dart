import 'dart:convert';

import '../../../core/capabilities/capability_gate.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../byok/application/model_router.dart';
import '../../byok/data/byok_repository.dart';
import '../data/studio_repository.dart';
import '../domain/artifact_parser.dart';
import '../domain/studio_models.dart';
import '../domain/studio_prompts.dart';

class StudioService {
  StudioService({
    required this.repository,
    required this.byok,
    required this.router,
    required this.api,
  });

  final StudioRepository repository;
  final ByokRepository byok;
  final ModelRouter router;
  final ByokApiClient api;

  Future<StudioArtifact> generateSummary({
    required String notebookId,
    String kind = SummaryArtifact.kindSummary,
  }) async {
    final chunks = await repository.loadContextChunks(notebookId);
    if (chunks.isEmpty) throw const SourceFailure('no_sources');
    final response = await _complete(
      buildSummaryPrompt(kind: kind, chunks: chunks),
    );
    final SummaryArtifact parsed;
    try {
      parsed = parseSummaryResponse(response, kind: kind);
    } on FormatException {
      throw const EmptyResponseFailure();
    }
    return repository.insertArtifact(
      notebookId: notebookId,
      type: 'summary',
      title: parsed.title,
      payloadJson: jsonEncode(parsed.toJson()),
    );
  }

  Future<StudioArtifact> generateFlashcards({
    required String notebookId,
    int count = 10,
  }) async {
    final chunks = await repository.loadContextChunks(notebookId);
    if (chunks.isEmpty) throw const SourceFailure('no_sources');
    final response = await _complete(
      buildFlashcardsPrompt(chunks: chunks, count: count),
    );
    final FlashcardDeck parsed;
    try {
      parsed = parseFlashcardsResponse(response);
    } on FormatException {
      throw const EmptyResponseFailure();
    }
    return repository.insertArtifact(
      notebookId: notebookId,
      type: 'flashcards',
      title: parsed.title,
      payloadJson: jsonEncode(parsed.toJson()),
    );
  }

  Future<StudioArtifact> generateQuiz({
    required String notebookId,
    int count = 5,
    QuizQuestionType type = QuizQuestionType.mcq,
  }) async {
    final chunks = await repository.loadContextChunks(notebookId);
    if (chunks.isEmpty) throw const SourceFailure('no_sources');
    final response = await _complete(
      buildQuizPrompt(chunks: chunks, count: count, type: type),
    );
    final QuizArtifact parsed;
    try {
      parsed = parseQuizResponse(response);
    } on FormatException {
      throw const EmptyResponseFailure();
    }
    return repository.insertArtifact(
      notebookId: notebookId,
      type: 'quiz',
      title: parsed.title,
      payloadJson: jsonEncode(parsed.toJson()),
    );
  }

  Future<StudioArtifact> createNote({
    required String notebookId,
    required String title,
    required String content,
    bool pinned = true,
  }) {
    final cleanTitle = title.trim();
    final cleanContent = content.trim();
    final note = NoteArtifact(
      title: cleanTitle,
      content: cleanContent,
      pinned: pinned,
    );
    return repository.insertArtifact(
      notebookId: notebookId,
      type: 'note',
      title: cleanTitle.isEmpty ? 'Note' : cleanTitle,
      payloadJson: jsonEncode(note.toJson()),
    );
  }

  Future<String> completeText(
    String userPrompt, {
    String? system,
    bool structuredJson = true,
  }) => _complete(userPrompt, system: system, structuredJson: structuredJson);

  Future<String> _complete(
    String userPrompt, {
    String? system,
    bool structuredJson = true,
  }) async {
    final allowFallback = await byok.getFallbackRoutingEnabled();
    final candidates = await router.routeCandidates(
      allowFallback: allowFallback,
    );
    if (candidates.isEmpty) throw const NoProfileFailure();
    AppFailure? lastFailure;
    for (final profile in candidates) {
      try {
        if (!profile.capabilities.contains(Capability.text)) {
          throw const CapabilityFailure({'text'});
        }
        final key = await byok.readApiKey(profile.id);
        final content = await api.complete(
          profile: profile,
          apiKey: key,
          system: system ?? studioSystemPrompt,
          user: userPrompt,
          structuredJson:
              structuredJson &&
              profile.capabilities.contains(Capability.structuredJson),
        );
        if (content.trim().isEmpty) throw const EmptyResponseFailure();
        return content;
      } on AppFailure catch (e) {
        lastFailure = e;
        if (e is CancelledFailure) rethrow;
      }
    }
    throw lastFailure ?? const NoProfileFailure();
  }
}
