import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/isolates/chunker.dart';

void main() {
  group('chunkPages', () {
    test('keeps each page locator on its chunks', () {
      final chunks = chunkPages(const [
        PageText(pageNumber: 1, text: 'Alpha paragraph.'),
        PageText(pageNumber: 2, text: 'Beta paragraph.'),
      ]);

      expect(chunks.map((c) => c.locatorLabel), ['p. 1', 'p. 2']);
      expect(chunks.map((c) => c.chunkIndex), [0, 1]);
    });

    test('never produces a chunk longer than maxChars', () {
      final longText = 'x' * 2500;
      final chunks = chunkPages(
        [PageText(pageNumber: 1, text: longText)],
        maxChars: 1000,
      );

      expect(chunks.length, 3);
      for (final chunk in chunks) {
        expect(chunk.rawContent.length, lessThanOrEqualTo(1000));
      }
    });

    test('skips empty pages', () {
      final chunks = chunkPages(const [
        PageText(pageNumber: 1, text: '   \n\n  '),
      ]);
      expect(chunks, isEmpty);
    });
  });
}
