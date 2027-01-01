import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/isolates/pdf_ingestion.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

Uint8List _buildPdf(List<String> pageTexts) {
  final document = PdfDocument();
  for (final text in pageTexts) {
    document.pages.add().graphics.drawString(
      text,
      PdfStandardFont(PdfFontFamily.helvetica, 14),
      bounds: const Rect.fromLTWH(0, 0, 500, 100),
    );
  }
  final bytes = Uint8List.fromList(document.saveSync());
  document.dispose();
  return bytes;
}

void main() {
  test('extracts text per page with page locators', () async {
    final bytes = _buildPdf(['Mitochondria produce ATP.', 'Ribosomes make proteins.']);

    final chunks = await ingestPdfBytes(bytes);

    expect(chunks.map((c) => c.locatorLabel), ['p. 1', 'p. 2']);
    expect(chunks[0].rawContent, contains('Mitochondria'));
    expect(chunks[1].rawContent, contains('Ribosomes'));
  });

  test('rejects sources above the size limit before parsing', () {
    expect(
      () => ingestPdfBytes(Uint8List(10), limitBytes: 5),
      throwsA(isA<SourceTooLargeException>()),
    );
  });

  test('reports invalid PDF bytes as a typed failure', () async {
    await expectLater(
      ingestPdfBytes(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<PdfEncryptedException>()),
    );
  });
}
