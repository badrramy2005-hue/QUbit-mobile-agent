import '../../chat/domain/grounded_prompt.dart';
import 'whiteboard_timeline.dart';

const String whiteboardSystemPrompt =
    'You are a study assistant creating a grounded step-by-step whiteboard '
    'explanation from notebook sources. Never invent facts that are not '
    'supported by the sources. Respond only with valid JSON matching the '
    'requested timeline schema.';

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

String buildWhiteboardPrompt({required List<RetrievedChunk> chunks}) {
  return '''
Create a bounded whiteboard timeline that explains the sources visually in
small steps. Use a ${whiteboardWidth.toInt()}x${whiteboardHeight.toInt()} canvas
with x in [0, ${whiteboardWidth.toInt()}] and y in [0, ${whiteboardHeight.toInt()}].
Use between 3 and 8 steps (maximum $maxWhiteboardSteps). Each step has at most
$maxWhiteboardPrimitivesPerStep primitives. Keep labels short and place shapes
so they do not overlap.

Allowed primitive types:
- frame: {"type":"frame","x":0,"y":0,"w":200,"h":120}
- node: {"type":"node","x":0,"y":0,"w":220,"h":70,"label":"text"}
- arrow: {"type":"arrow","fromX":0,"fromY":0,"toX":100,"toY":100,"label":"optional"}
- label: {"type":"label","x":0,"y":0,"text":"text","fontSize":20}
- equation: {"type":"equation","x":0,"y":0,"text":"E = mc^2","fontSize":20}
- highlight: {"type":"highlight","x":0,"y":0,"w":200,"h":100}

Return JSON with this exact schema:
{
  "title": "string",
  "steps": [
    {
      "title": "string",
      "narration": "one sentence to speak for this step",
      "primitives": [ ... ]
    }
  ]
}

Sources:
${_context(chunks)}
''';
}
