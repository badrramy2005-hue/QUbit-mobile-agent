import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../features/studio/domain/studio_models.dart';

String _csvCell(String value) {
  final needsQuotes = value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  final escaped = value.replaceAll('"', '""');
  return needsQuotes ? '"$escaped"' : escaped;
}

Uint8List buildFlashcardsCsv(FlashcardDeck deck) {
  final buffer = StringBuffer()..write('\uFEFF')..writeln('front,back');
  for (final card in deck.cards) {
    buffer.writeln('${_csvCell(card.front)},${_csvCell(card.back)}');
  }
  return Uint8List.fromList(utf8.encode(buffer.toString()));
}

Uint8List buildFlashcardsJson(FlashcardDeck deck) {
  return Uint8List.fromList(
    utf8.encode(const JsonEncoder.withIndent('  ').convert(deck.toJson())),
  );
}

String _ankiField(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('\n', '<br>');

int _ankiChecksum(String text) {
  final digest = sha1.convert(utf8.encode(text)).toString();
  return int.parse(digest.substring(0, 8), radix: 16);
}

Future<Uint8List> buildFlashcardsApkg(
  FlashcardDeck deck, {
  required String tempDirPath,
  DateTime? now,
}) async {
  final timestamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
  final deckId = timestamp;
  final modelId = timestamp + 1;
  final dbPath = '$tempDirPath/collection_${timestamp}_$deckId.anki2';
  final db = sqlite3.open(dbPath);
  try {
    db.execute('''
CREATE TABLE col (id integer primary key, crt integer not null, mod integer not null, scm integer not null, ver integer not null, dty integer not null, usn integer not null, ls integer not null, conf text not null, models text not null, decks text not null, dconf text not null, tags text not null);
CREATE TABLE notes (id integer primary key, guid text not null, mid integer not null, mod integer not null, usn integer not null, tags text not null, flds text not null, sfld text not null, csum integer not null, flags integer not null, data text not null);
CREATE TABLE cards (id integer primary key, nid integer not null, did integer not null, ord integer not null, mod integer not null, usn integer not null, type integer not null, queue integer not null, due integer not null, ivl integer not null, factor integer not null, reps integer not null, lapses integer not null, left integer not null, odue integer not null, odid integer not null, flags integer not null, data text not null);
CREATE TABLE revlog (id integer primary key, cid integer not null, usn integer not null, ease integer not null, ivl integer not null, lastIvl integer not null, factor integer not null, time integer not null, type integer not null);
CREATE TABLE graves (usn integer not null, oid integer not null, type integer not null);
CREATE INDEX ix_notes_usn on notes (usn);
CREATE INDEX ix_cards_usn on cards (usn);
CREATE INDEX ix_revlog_usn on revlog (usn);
CREATE INDEX ix_cards_nid on cards (nid);
CREATE INDEX ix_cards_sched on cards (did, queue, due);
CREATE INDEX ix_revlog_cid on revlog (cid);
CREATE INDEX ix_notes_csum on notes (csum);
''');
    final models = {
      '$modelId': {
        'id': modelId,
        'name': deck.title,
        'type': 0,
        'mod': timestamp ~/ 1000,
        'usn': -1,
        'sortf': 0,
        'did': deckId,
        'tmpls': [
          {
            'name': 'Card 1',
            'ord': 0,
            'qfmt': '{{Front}}',
            'afmt': '{{FrontSide}}<hr id=answer>{{Back}}',
            'bqfmt': '',
            'bafmt': '',
            'did': null,
            'bfont': '',
            'bsize': 0,
          },
        ],
        'flds': [
          {'name': 'Front', 'ord': 0, 'sticky': false, 'rtl': false, 'font': 'Arial', 'size': 20, 'media': []},
          {'name': 'Back', 'ord': 1, 'sticky': false, 'rtl': false, 'font': 'Arial', 'size': 20, 'media': []},
        ],
        'css': '.card { font-family: arial; font-size: 20px; text-align: center; }',
        'latexPre': '',
        'latexPost': '',
        'latexsvg': false,
        'req': [
          [0, 'any', [0]],
        ],
        'tags': <String>[],
        'vers': <String>[],
      },
    };
    final decks = {
      '$deckId': {
        'id': deckId,
        'name': deck.title,
        'mod': timestamp ~/ 1000,
        'usn': -1,
        'lrnToday': [0, 0],
        'revToday': [0, 0],
        'newToday': [0, 0],
        'timeToday': [0, 0],
        'collapsed': false,
        'browserCollapsed': false,
        'desc': '',
        'dyn': 0,
        'conf': 1,
        'extendNew': 10,
        'extendRev': 50,
      },
    };
    db.execute(
      'INSERT INTO col VALUES (1, ?, ?, ?, 11, 0, 0, 0, ?, ?, ?, ?, ?)',
      [
        timestamp ~/ 1000,
        timestamp,
        timestamp,
        jsonEncode({'nextPos': 1, 'estTimes': true, 'activeDecks': [deckId], 'sortType': 'noteFld', 'timeLim': 0, 'curDeck': deckId, 'curModel': modelId, 'newSpread': 0, 'dueCounts': true, 'sortBackwards': false, 'addToCur': true}),
        jsonEncode(models),
        jsonEncode(decks),
        jsonEncode({'1': {'id': 1, 'name': 'Default', 'mod': 0, 'usn': 0, 'maxTaken': 60, 'autoplay': true, 'timer': 0, 'replayq': true, 'new': {'perDay': 20, 'order': 1}, 'rev': {'perDay': 200, 'order': 0}}}),
        '{}',
      ],
    );
    for (var i = 0; i < deck.cards.length; i++) {
      final card = deck.cards[i];
      final noteId = timestamp + i * 2 + 2;
      final cardId = timestamp + i * 2 + 3;
      final front = _ankiField(card.front);
      final back = _ankiField(card.back);
      db.execute(
        'INSERT INTO notes VALUES (?, ?, ?, ?, -1, ?, ?, ?, ?, 0, ?)',
        [
          noteId,
          'qubit$noteId$i',
          modelId,
          timestamp ~/ 1000,
          '',
          '$front\u001f$back',
          front,
          _ankiChecksum(front),
          '',
        ],
      );
      db.execute(
        'INSERT INTO cards VALUES (?, ?, ?, 0, ?, -1, 0, 0, ?, 0, 0, 0, 0, 0, 0, 0, 0, ?)',
        [
          cardId,
          noteId,
          deckId,
          timestamp ~/ 1000,
          i + 1,
          '',
        ],
      );
    }
  } finally {
    db.close();
  }

  final dbBytes = await File(dbPath).readAsBytes();
  try {
    await File(dbPath).delete();
  } catch (_) {
    // Temp file cleanup failure is not fatal for the export.
  }

  final archive = Archive()
    ..addFile(ArchiveFile('collection.anki2', dbBytes.length, dbBytes))
    ..addFile(ArchiveFile.string('media', '{}'));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

Uint8List buildQuizJson(QuizArtifact quiz) {
  return Uint8List.fromList(
    utf8.encode(const JsonEncoder.withIndent('  ').convert(quiz.toJson())),
  );
}

Uint8List buildOutlineJson(SummaryArtifact outline) {
  return Uint8List.fromList(
    utf8.encode(const JsonEncoder.withIndent('  ').convert(outline.toJson())),
  );
}

String _xmlEscape(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

Uint8List buildOutlineOpml(SummaryArtifact outline) {
  final buffer = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln('<opml version="2.0">')
    ..writeln('  <head><title>${_xmlEscape(outline.title)}</title></head>')
    ..writeln('  <body>');
  for (final section in outline.sections) {
    buffer.writeln('    <outline text="${_xmlEscape(section.heading)}">');
    for (final bullet in section.bullets) {
      buffer.writeln('      <outline text="${_xmlEscape(bullet)}"/>');
    }
    buffer.writeln('    </outline>');
  }
  buffer
    ..writeln('  </body>')
    ..writeln('</opml>');
  return Uint8List.fromList(utf8.encode(buffer.toString()));
}

Uint8List buildMermaidText(String mermaid) {
  return Uint8List.fromList(utf8.encode(mermaid));
}

String _docxEscape(String value) => _xmlEscape(value);

String _docxParagraph(String text, {String? style, bool rtl = false}) {
  final pPr = StringBuffer();
  if (style != null || rtl) {
    pPr.write('<w:pPr>');
    if (style != null) pPr.write('<w:pStyle w:val="$style"/>');
    if (rtl) pPr.write('<w:bidi/><w:jc w:val="right"/>');
    pPr.write('</w:pPr>');
  }
  return '<w:p>$pPr<w:r><w:t xml:space="preserve">${_docxEscape(text)}</w:t></w:r></w:p>';
}

Uint8List buildSummaryDocx({
  required SummaryArtifact summary,
  required bool rtl,
}) {
  final body = StringBuffer()
    ..write(_docxParagraph(summary.title, style: 'Title', rtl: rtl));
  for (final section in summary.sections) {
    body.write(_docxParagraph(section.heading, style: 'Heading1', rtl: rtl));
    for (final bullet in section.bullets) {
      body.write(_docxParagraph('• $bullet', rtl: rtl));
    }
  }

  const contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
      '</Types>';

  const rootRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
      'Target="word/document.xml"/>'
      '</Relationships>';

  const documentRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
      'Target="styles.xml"/>'
      '</Relationships>';

  final document = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:body>${body.toString()}</w:body></w:document>';

  const styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/>'
      '<w:rPr><w:b/><w:sz w:val="40"/></w:rPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/>'
      '<w:rPr><w:b/><w:sz w:val="28"/></w:rPr></w:style>'
      '</w:styles>';

  final archive = Archive()
    ..addFile(ArchiveFile.string('[Content_Types].xml', contentTypes))
    ..addFile(ArchiveFile.string('_rels/.rels', rootRels))
    ..addFile(ArchiveFile.string('word/document.xml', document))
    ..addFile(ArchiveFile.string('word/_rels/document.xml.rels', documentRels))
    ..addFile(ArchiveFile.string('word/styles.xml', styles));
  final encoded = ZipEncoder().encode(archive);
  return Uint8List.fromList(encoded);
}
