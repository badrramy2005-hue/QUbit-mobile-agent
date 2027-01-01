import '../../chat/domain/grounded_prompt.dart';

const String visualImageSystemPrompt =
    'You are a study assistant creating a clear educational diagram from the '
    'provided notebook sources. Never invent facts that are not supported by '
    'the sources.';

const String visualDiagramSystemPrompt =
    'You are a study assistant creating a grounded diagram from the provided '
    'notebook sources. Never invent facts that are not supported by the '
    'sources. Respond with a JSON plan containing a Mermaid flowchart and '
    'per-node details, or a standalone SVG diagram as a fallback.';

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
1. A JSON object with this exact schema:
{
  "mermaid": "flowchart TD\\n  A[Main idea] --> B[Detail]",
  "nodes": {
    "A": {
      "definition": "concise grounded explanation",
      "examples": ["grounded example from the sources"],
      "citation": "[Source 1]"
    }
  }
}
Keep the Mermaid flowchart between 4 and 12 nodes, with concise labels in the
same language as the sources. Maximum $maxVisualNodes nodes. Every node id in
the Mermaid source should have an entry in "nodes" with a definition, at least
one example when the sources provide one, and the matching source citation.
2. Or, if JSON and Mermaid are impossible, a standalone SVG with viewBox,
shapes and text only (no scripts, no external links, no animations).
$focusLine
Sources:
${_context(chunks)}
''';
}

const int maxVisualNodes = 40;
