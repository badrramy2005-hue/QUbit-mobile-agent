import 'dart:isolate';
import 'dart:typed_data';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import 'chunker.dart';

export 'chunker.dart' show SourceTooLargeException;

const int maxPdfBytes = 50 * 1024 * 1024;

class PdfEncryptedException implements Exception {
  const PdfEncryptedException();
}

Future<List<ChunkDraft>> ingestPdfBytes(
  Uint8List bytes, {
  int limitBytes = maxPdfBytes,
}) {
  if (bytes.length > limitBytes) {
    throw SourceTooLargeException(bytes.length, limitBytes);
  }
  return Isolate.run(() => _extractAndChunk(bytes));
}

List<ChunkDraft> _extractAndChunk(Uint8List bytes) {
  final PdfDocument document;
  try {
    document = PdfDocument(inputBytes: bytes);
  } catch (_) {
    throw const PdfEncryptedException();
  }
  try {
    final extractor = PdfTextExtractor(document);
    final pages = <PageText>[];
    for (var i = 0; i < document.pages.count; i++) {
      pages.add(
        PageText(
          pageNumber: i + 1,
          text: extractor.extractText(startPageIndex: i, endPageIndex: i),
        ),
      );
    }
    return chunkPages(pages);
  } finally {
    document.dispose();
  }
}
