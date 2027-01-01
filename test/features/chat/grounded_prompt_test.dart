import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/features/chat/domain/grounded_prompt.dart';

const _chunks = [
  RetrievedChunk(
    chunkId: 'c1',
    sourceId: 's1',
    sourceTitle: 'Cells.pdf',
    locatorLabel: 'p. 3',
    rawContent: 'Mitochondria produce ATP.',
  ),
  RetrievedChunk(
    chunkId: 'c2',
    sourceId: 's1',
    sourceTitle: 'Cells.pdf',
    locatorLabel: 'p. 4',
    rawContent: 'Ribosomes synthesize proteins.',
  ),
];

void main() {
  test('prompt numbers sources and includes chunk ids', () {
    final prompt = buildGroundedPrompt(question: 'What makes ATP?', chunks: _chunks);

    expect(prompt.sources.map((s) => s.marker), [1, 2]);
    expect(prompt.user, contains('[1] Cells.pdf, p. 3 (id: c1)'));
    expect(prompt.user, contains('Question: What makes ATP?'));
  });

  test('parser maps markers to chunk ids and reports unknown markers', () {
    final prompt = buildGroundedPrompt(question: 'q', chunks: _chunks);
    final parsed = parseGroundedAnswer(
      response: 'Mitochondria make ATP [1]. Also see [9] and [1].',
      sources: prompt.sources,
    );

    expect(parsed.citations.map((c) => c.chunkId), ['c1']);
    expect(parsed.citations.single.quoteSnippet, 'Mitochondria produce ATP.');
    expect(parsed.unresolvedMarkers, [9]);
  });
}
