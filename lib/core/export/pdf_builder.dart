import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../features/studio/domain/studio_models.dart';
import '../../features/whiteboard/domain/whiteboard_timeline.dart';

final RegExp _arabicPattern = RegExp(r'[\u0600-\u06FF]');

bool containsArabic(String text) => _arabicPattern.hasMatch(text);

class PdfFonts {
  const PdfFonts({this.regular, this.bold});

  final pw.Font? regular;
  final pw.Font? bold;
}

PdfFonts? _cachedFonts;

/// Loads the bundled offline font so PDF exports render Arabic and Latin
/// without any network request.
Future<PdfFonts> loadPdfFonts() async {
  if (_cachedFonts != null) return _cachedFonts!;
  try {
    final regularData = await rootBundle.load('assets/fonts/tahoma.ttf');
    final boldData = await rootBundle.load('assets/fonts/tahoma_bold.ttf');
    _cachedFonts = PdfFonts(
      regular: pw.Font.ttf(regularData),
      bold: pw.Font.ttf(boldData),
    );
  } catch (_) {
    _cachedFonts = const PdfFonts();
  }
  return _cachedFonts!;
}

pw.ThemeData? pdfThemeFor(PdfFonts fonts) {
  if (fonts.regular == null) return null;
  return pw.ThemeData.withFont(
    base: fonts.regular!,
    bold: fonts.bold ?? fonts.regular!,
  );
}

pw.Widget _paragraph(
  String text, {
  double fontSize = 11,
  pw.FontWeight fontWeight = pw.FontWeight.normal,
  pw.TextAlign? align,
}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 3),
    child: pw.Text(
      text,
      textAlign: align,
      style: pw.TextStyle(fontSize: fontSize, fontWeight: fontWeight),
    ),
  );
}

pw.TextDirection _direction(bool rtl) =>
    rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;

/// Renders each whiteboard step on its own page, with the step title and
/// the page number, as required for the whiteboard PDF export.
Future<Uint8List> buildWhiteboardPdf({
  required WhiteboardTimeline timeline,
  required List<Uint8List> stepPngs,
  required bool rtl,
  PdfFonts? fonts,
}) async {
  final loadedFonts = fonts ?? await loadPdfFonts();
  final document = pw.Document();
  final align = rtl ? pw.TextAlign.right : pw.TextAlign.left;
  for (var i = 0; i < timeline.steps.length; i++) {
    final step = timeline.steps[i];
    final image = pw.MemoryImage(stepPngs[i]);
    final heading = step.title?.trim().isNotEmpty == true
        ? step.title!.trim()
        : timeline.title;
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        theme: pdfThemeFor(loadedFonts),
        build: (_) => pw.Directionality(
          textDirection: _direction(rtl),
          child: pw.Column(
            crossAxisAlignment: rtl
                ? pw.CrossAxisAlignment.end
                : pw.CrossAxisAlignment.start,
            children: [
              _paragraph(
                heading,
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                align: align,
              ),
              pw.SizedBox(height: 8),
              pw.Expanded(
                child: pw.Center(
                  child: pw.Image(image, fit: pw.BoxFit.contain),
                ),
              ),
              pw.SizedBox(height: 6),
              _paragraph(
                '${i + 1} / ${timeline.steps.length}',
                fontSize: 9,
                align: align,
              ),
            ],
          ),
        ),
      ),
    );
  }
  return document.save();
}

/// Builds the quiz PDF: the questions first, then a separate answer key.
Future<Uint8List> buildQuizPdf({
  required QuizArtifact quiz,
  required bool answerKey,
  required bool rtl,
  PdfFonts? fonts,
}) async {
  final loadedFonts = fonts ?? await loadPdfFonts();
  final align = rtl ? pw.TextAlign.right : pw.TextAlign.left;
  final body = <pw.Widget>[
    _paragraph(
      answerKey ? '${quiz.title} - Answer key' : quiz.title,
      fontSize: 20,
      fontWeight: pw.FontWeight.bold,
      align: align,
    ),
    pw.SizedBox(height: 8),
  ];
  const letters = 'ABCDEFGHIJ';
  for (var i = 0; i < quiz.questions.length; i++) {
    final q = quiz.questions[i];
    body.add(
      _paragraph(
        '${i + 1}. ${q.question}',
        fontSize: 12,
        fontWeight: pw.FontWeight.bold,
        align: align,
      ),
    );
    if (q.type == QuizQuestionType.mcq) {
      for (var o = 0; o < q.options.length; o++) {
        final marked = answerKey && o == q.correctIndex ? ' ✔' : '';
        body.add(
          pw.Padding(
            padding: const pw.EdgeInsetsDirectional.only(start: 12, bottom: 2),
            child: pw.Text(
              '${letters[o]}) ${q.options[o]}$marked',
              textAlign: align,
              style: const pw.TextStyle(fontSize: 11),
            ),
          ),
        );
      }
    } else {
      final answer = q.correctBool == true ? 'True' : 'False';
      body.add(
        pw.Padding(
          padding: const pw.EdgeInsetsDirectional.only(start: 12, bottom: 2),
          child: pw.Text(
            answerKey ? 'Answer: $answer' : 'True / False',
            textAlign: align,
            style: const pw.TextStyle(fontSize: 11),
          ),
        ),
      );
    }
    if (answerKey) {
      body.add(
        pw.Padding(
          padding: const pw.EdgeInsetsDirectional.only(start: 12, bottom: 8),
          child: pw.Text(
            q.rationale,
            textAlign: align,
            style: const pw.TextStyle(fontSize: 10),
          ),
        ),
      );
    } else {
      body.add(pw.SizedBox(height: 6));
    }
  }

  final document = pw.Document();
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      theme: pdfThemeFor(loadedFonts),
      build: (_) => [
        pw.Directionality(
          textDirection: _direction(rtl),
          child: pw.Column(
            crossAxisAlignment: rtl
                ? pw.CrossAxisAlignment.end
                : pw.CrossAxisAlignment.start,
            children: body,
          ),
        ),
      ],
    ),
  );
  return document.save();
}

/// Converts lightweight markdown (headings, bullets, paragraphs) into a PDF.
Future<Uint8List> buildMarkdownPdf({
  required String title,
  required String markdown,
  bool? rtl,
  PdfFonts? fonts,
}) async {
  final loadedFonts = fonts ?? await loadPdfFonts();
  final isRtl = rtl ?? containsArabic('$title\n$markdown');
  final align = isRtl ? pw.TextAlign.right : pw.TextAlign.left;
  final body = <pw.Widget>[
    _paragraph(
      title,
      fontSize: 20,
      fontWeight: pw.FontWeight.bold,
      align: align,
    ),
    pw.SizedBox(height: 6),
  ];
  for (final line in markdown.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      body.add(pw.SizedBox(height: 6));
    } else if (trimmed.startsWith('### ')) {
      body.add(
        _paragraph(
          trimmed.substring(4),
          fontSize: 12,
          fontWeight: pw.FontWeight.bold,
          align: align,
        ),
      );
    } else if (trimmed.startsWith('## ')) {
      body.add(
        _paragraph(
          trimmed.substring(3),
          fontSize: 14,
          fontWeight: pw.FontWeight.bold,
          align: align,
        ),
      );
    } else if (trimmed.startsWith('# ')) {
      body.add(
        _paragraph(
          trimmed.substring(2),
          fontSize: 16,
          fontWeight: pw.FontWeight.bold,
          align: align,
        ),
      );
    } else if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
      body.add(
        pw.Padding(
          padding: const pw.EdgeInsetsDirectional.only(start: 12, bottom: 2),
          child: pw.Text(
            '• ${trimmed.substring(2)}',
            textAlign: align,
            style: const pw.TextStyle(fontSize: 11),
          ),
        ),
      );
    } else if (RegExp(r'^\d+\.\s').hasMatch(trimmed)) {
      body.add(
        pw.Padding(
          padding: const pw.EdgeInsetsDirectional.only(start: 8, bottom: 2),
          child: pw.Text(
            trimmed,
            textAlign: align,
            style: const pw.TextStyle(fontSize: 11),
          ),
        ),
      );
    } else {
      body.add(_paragraph(trimmed, align: align));
    }
  }

  final document = pw.Document();
  final content = pw.Column(
    crossAxisAlignment: isRtl
        ? pw.CrossAxisAlignment.end
        : pw.CrossAxisAlignment.start,
    children: body,
  );
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      theme: pdfThemeFor(loadedFonts),
      build: (_) => [
        if (isRtl)
          pw.Directionality(textDirection: pw.TextDirection.rtl, child: content)
        else
          content,
      ],
    ),
  );
  return document.save();
}
