import '../../chat/domain/grounded_prompt.dart';
import 'studio_models.dart';

const String studioSystemPrompt =
    'You are a study assistant grounded strictly in the provided notebook '
    'sources. Never invent facts that are not supported by the sources. '
    'Respond only with valid JSON matching the requested schema when possible. '
    'If you cannot produce JSON, use the specified deterministic markdown format.';

String _context(List<RetrievedChunk> chunks, {int maxCharsPerChunk = 1500}) {
  final buffer = StringBuffer();
  for (var i = 0; i < chunks.length; i++) {
    final chunk = chunks[i];
    final content = chunk.rawContent.length > maxCharsPerChunk
        ? chunk.rawContent.substring(0, maxCharsPerChunk)
        : chunk.rawContent;
    buffer.writeln(
      '[Source ${i + 1}] ${chunk.sourceTitle} (${chunk.locatorLabel})',
    );
    buffer.writeln(content);
    buffer.writeln();
  }
  return buffer.toString();
}

String buildSummaryPrompt({
  required String kind,
  required List<RetrievedChunk> chunks,
}) {
  final kindLabel = switch (kind) {
    SummaryArtifact.kindStudyGuide => 'study guide',
    SummaryArtifact.kindOutline => 'concept outline',
    _ => 'summary',
  };
  final glossarySchema = kind == SummaryArtifact.kindStudyGuide
      ? ',\n  "glossary": [\n    {"term": "string", "definition": "string", "examples": ["string"], "sourceRef": "string"}\n  ]'
      : '';
  return '''
Create a grounded $kindLabel from the sources below.

Return JSON with this exact schema:
{
  "title": "string",
  "sections": [
    {"heading": "string", "bullets": ["string"]}
  ]$glossarySchema
}

Fallback markdown format (only if JSON is impossible):
# Title
## Section heading
- bullet point

Sources:
${_context(chunks)}
''';
}

String buildFlashcardsPrompt({
  required List<RetrievedChunk> chunks,
  int count = 10,
}) {
  return '''
Create $count grounded flashcards from the sources below.

Return JSON with this exact schema:
{
  "title": "string",
  "cards": [{"front": "string", "back": "string"}]
}

Fallback markdown format (only if JSON is impossible):
# Title
Q: front
A: back

Sources:
${_context(chunks)}
''';
}

String buildQuizPrompt({
  required List<RetrievedChunk> chunks,
  int count = 5,
  QuizQuestionType type = QuizQuestionType.mcq,
}) {
  final typeDescription = type == QuizQuestionType.mcq
      ? 'multiple-choice questions with exactly 4 options and correctIndex (0-based)'
      : 'true/false questions with correctBool';
  final schema = type == QuizQuestionType.mcq
      ? '''
{
  "title": "string",
  "questions": [
    {
      "type": "mcq",
      "question": "string",
      "options": ["string", "string", "string", "string"],
      "correctIndex": 0,
      "rationale": "string"
    }
  ]
}
'''
      : '''
{
  "title": "string",
  "questions": [
    {
      "type": "true_false",
      "question": "string",
      "correctBool": true,
      "rationale": "string"
    }
  ]
}
''';
  final fallback = type == QuizQuestionType.mcq
      ? '''# Title
1. Question text?
A) first option
B) second option
C) third option
D) fourth option
Answer: A
Rationale: why the answer is correct'''
      : '''# Title
1. Statement to judge.
Answer: True
Rationale: why the statement is true or false''';
  return '''
Create $count grounded $typeDescription from the sources below.

Return JSON with this exact schema:
$schema
Fallback markdown format (only if JSON is impossible):
$fallback

Sources:
${_context(chunks)}
''';
}
