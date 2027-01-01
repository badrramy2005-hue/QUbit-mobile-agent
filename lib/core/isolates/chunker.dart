import '../utils/arabic_normalizer.dart';

class SourceTooLargeException implements Exception {
  const SourceTooLargeException(this.sizeBytes, this.limitBytes);

  final int sizeBytes;
  final int limitBytes;
}

class PageText {
  const PageText({required this.pageNumber, required this.text});

  final int pageNumber;
  final String text;
}

class ChunkDraft {
  const ChunkDraft({
    required this.chunkIndex,
    required this.locatorLabel,
    required this.rawContent,
    required this.normalizedContent,
    required this.tokenEstimate,
  });

  final int chunkIndex;
  final String locatorLabel;
  final String rawContent;
  final String normalizedContent;
  final int tokenEstimate;
}

final RegExp _paragraphBreak = RegExp(r'\r?\n\s*\r?\n');

int estimateTokens(String text) => (text.length / 4).ceil();

List<ChunkDraft> chunkPages(List<PageText> pages, {int maxChars = 1200}) {
  final chunks = <ChunkDraft>[];

  void add(String content, int pageNumber) {
    chunks.add(
      ChunkDraft(
        chunkIndex: chunks.length,
        locatorLabel: 'p. $pageNumber',
        rawContent: content,
        normalizedContent: normalizeForSearch(content),
        tokenEstimate: estimateTokens(content),
      ),
    );
  }

  for (final page in pages) {
    final paragraphs = page.text
        .split(_paragraphBreak)
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty);

    var buffer = '';
    for (final paragraph in paragraphs) {
      for (var start = 0; start < paragraph.length; start += maxChars) {
        final end = (start + maxChars < paragraph.length)
            ? start + maxChars
            : paragraph.length;
        final piece = paragraph.substring(start, end);
        if (buffer.isNotEmpty && buffer.length + piece.length + 1 > maxChars) {
          add(buffer, page.pageNumber);
          buffer = '';
        }
        buffer = buffer.isEmpty ? piece : '$buffer\n$piece';
      }
    }
    if (buffer.isNotEmpty) {
      add(buffer, page.pageNumber);
    }
  }

  return chunks;
}
