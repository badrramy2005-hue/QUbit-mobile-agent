import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'chunker.dart';

const int maxDocumentBytes = 50 * 1024 * 1024;

Future<List<ChunkDraft>> ingestDocumentBytes(
  Uint8List bytes,
  String extension, {
  int limitBytes = maxDocumentBytes,
}) async {
  if (bytes.length > limitBytes) {
    throw SourceTooLargeException(bytes.length, limitBytes);
  }
  return Isolate.run(() => _parseAndChunk(bytes, extension.toLowerCase()));
}

Future<List<ChunkDraft>> ingestPlainText(String text) {
  return Isolate.run(() => _chunkText(text));
}

Future<List<ChunkDraft>> ingestHtml(String html) {
  return Isolate.run(() => _chunkText(stripHtml(html)));
}

List<ChunkDraft> _chunkText(String text) {
  return chunkPages([PageText(pageNumber: 1, text: text)]);
}

List<ChunkDraft> _parseAndChunk(Uint8List bytes, String extension) {
  final String text;
  switch (extension) {
    case 'docx':
      text = _extractDocx(bytes);
    case 'json':
      text = _formatJson(bytes);
    default:
      text = utf8.decode(bytes, allowMalformed: true);
  }
  return _chunkText(text);
}

String _formatJson(Uint8List bytes) {
  final raw = utf8.decode(bytes, allowMalformed: true);
  try {
    final decoded = jsonDecode(raw);
    return const JsonEncoder.withIndent('  ').convert(decoded);
  } on FormatException {
    return raw;
  }
}

String _extractDocx(Uint8List bytes) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException('docx_invalid');
  }
  ArchiveFile? documentXml;
  for (final file in archive.files) {
    if (file.name == 'word/document.xml') {
      documentXml = file;
      break;
    }
  }
  if (documentXml == null) {
    throw const FormatException('docx_invalid');
  }
  final XmlDocument xml;
  try {
    xml = XmlDocument.parse(utf8.decode(documentXml.content, allowMalformed: true));
  } on XmlException {
    throw const FormatException('docx_invalid');
  }
  final paragraphs = <String>[];
  for (final element in xml.descendants.whereType<XmlElement>()) {
    if (element.name.local != 'p') continue;
    final buffer = StringBuffer();
    for (final node in element.descendants.whereType<XmlElement>()) {
      if (node.name.local == 't') buffer.write(node.innerText);
    }
    final paragraph = buffer.toString().trim();
    if (paragraph.isNotEmpty) paragraphs.add(paragraph);
  }
  return paragraphs.join('\n\n');
}

String stripHtml(String html) {
  var text = html.replaceAll(
    RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false),
    ' ',
  );
  text = text.replaceAll(RegExp(r'<[^>]+>'), ' ');
  text = text
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}
