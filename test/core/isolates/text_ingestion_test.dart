import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/isolates/chunker.dart';
import 'package:qubit_agent/core/isolates/text_ingestion.dart';

Uint8List makeDocx(String documentXml) {
  final xmlBytes = utf8.encode(documentXml);
  final archive = Archive()
    ..addFile(
      ArchiveFile('word/document.xml', xmlBytes.length, xmlBytes),
    );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  test('extracts DOCX paragraphs and joins with blank lines', () async {
    final docx = makeDocx(
      '<?xml version="1.0" encoding="UTF-8"?>'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:body>'
      '<w:p><w:r><w:t>First paragraph</w:t></w:r></w:p>'
      '<w:p><w:r><w:t>Second </w:t></w:r><w:r><w:t>paragraph</w:t></w:r></w:p>'
      '</w:body></w:document>',
    );

    final chunks = await ingestDocumentBytes(docx, 'docx');

    expect(chunks, hasLength(1));
    expect(chunks.first.rawContent, 'First paragraph\nSecond paragraph');
    expect(chunks.first.locatorLabel, 'p. 1');
  });

  test('invalid DOCX is reported as docx_invalid FormatException', () async {
    await expectLater(
      ingestDocumentBytes(Uint8List.fromList([1, 2, 3]), 'docx'),
      throwsA(
        isA<FormatException>().having((e) => e.message, 'message', 'docx_invalid'),
      ),
    );
  });

  test('plain text chunks carry normalized Arabic content', () async {
    final chunks = await ingestPlainText(
      'القُرْآنُ الكَرِيمُ\n\nAnother paragraph about Mitochondria.',
    );
    expect(chunks, isNotEmpty);
    expect(chunks.first.rawContent, contains('القُرْآنُ'));
    expect(chunks.first.normalizedContent, contains('القران الكريم'));
    expect(chunks.first.normalizedContent, contains('mitochondria'));
  });

  test('html is stripped to text', () async {
    final chunks = await ingestHtml(
      '<html><head><style>p{color:red}</style></head>'
      '<body><h1>Title</h1><p>Hello &amp; welcome</p></body></html>',
    );
    expect(chunks.first.rawContent, contains('Title'));
    expect(chunks.first.rawContent, contains('Hello & welcome'));
    expect(chunks.first.rawContent, isNot(contains('color:red')));
  });

  test('rejects documents above the configured size limit', () async {
    await expectLater(
      ingestDocumentBytes(
        Uint8List.fromList(List.filled(10, 1)),
        'txt',
        limitBytes: 5,
      ),
      throwsA(isA<SourceTooLargeException>()),
    );
  });
}
