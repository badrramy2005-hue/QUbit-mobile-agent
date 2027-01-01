import '../../chat/domain/grounded_prompt.dart';

const String visualImageSystemPrompt =
    'You are a study assistant creating a clear educational diagram from the '
    'provided notebook sources. Never invent facts that are not supported by '
    'the sources.';

const String visualDiagramSystemPrompt =
    'You are a study assistant creating a grounded diagram from the provided '
    'notebook sources. Never invent facts that are not supported by the '
    'sources. Respond with a Mermaid flowchart when possible, or a clean '
    'standalone SVG diagram as a fallback.';

String _context(List<RetrievedChunk> chunks, {int maxCharsPerChunk = 1200}) {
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

String buildVisualImagePrompt({
  required List<RetrievedChunk> chunks,
  String? focus,
}) {
  final focusLine = focus == null || focus.trim().isEmpty
      ? ''
      : '\nFocus topic: ${focus.trim()}\n';
  return '''
Create a clean, labeled educational diagram that summarizes the key ideas
from the sources. Prefer a white or light background, clear shapes, arrows
and concise labels in the same language as the sources. Do not include text
that is not grounded in the sources.
$focusLine
Sources:
${_context(chunks)}
''';
}

String buildVisualDiagramPrompt({
  required List<RetrievedChunk> chunks,
  String? focus,
}) {
  final focusLine = focus == null || focus.trim().isEmpty
      ? ''
      : '\nFocus topic: ${focus.trim()}\n';
  return '''
Create a grounded concept diagram for a student from the sources.
Return ONLY one of the following, with no extra commentary:
1. A Mermaid flowchart code block, for example:
```mermaid
flowchart TD
  A[Main idea] --> B[Detail]
```
Keep it between 4 and 12 nodes, with concise labels in the same language as
the sources. Maximum $maxVisualNodes nodes.
2. Or, if Mermaid is impossible, a standalone SVG with viewBox, shapes and
text only (no scripts, no external links, no animations).
$focusLine
Sources:
${_context(chunks)}
''';
}

const int maxVisualNodes = 40;
