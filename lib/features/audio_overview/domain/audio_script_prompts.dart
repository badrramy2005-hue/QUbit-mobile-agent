import '../../chat/domain/grounded_prompt.dart';
import 'audio_script.dart';

const String audioOverviewSystemPrompt =
    'You are a study assistant creating a grounded audio overview from the '
    'provided notebook sources. Never invent facts that are not supported by '
    'the sources. Respond only with valid JSON matching the requested schema '
    'when possible.';

String _context(List<RetrievedChunk> chunks, {int maxCharsPerChunk = 1400}) {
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

String buildAudioScriptPrompt({
  required List<RetrievedChunk> chunks,
  required AudioOverviewMode mode,
}) {
  final isDialogue = mode == AudioOverviewMode.dialogue;
  final formatLine = isDialogue
      ? 'a two-host dialogue alternating between "Host 1" and "Host 2"'
      : 'a single-narrator monologue with speaker "Narrator"';
  return '''
Create a grounded audio overview script in $formatLine.
Keep it between 6 and 12 segments, each under $maxAudioSegmentChars characters.
Explain the notebook sources clearly for a student, in the same language as the sources.

Return JSON with this exact schema:
{
  "title": "string",
  "segments": [
    {"speaker": "${isDialogue ? 'Host 1' : 'Narrator'}", "text": "string"}
  ]
}

Fallback markdown format (only if JSON is impossible):
# Title
${isDialogue ? 'Host 1: line' : 'Narrator: line'}
${isDialogue ? 'Host 2: reply' : 'Narrator: line'}

Sources:
${_context(chunks)}
''';
}
