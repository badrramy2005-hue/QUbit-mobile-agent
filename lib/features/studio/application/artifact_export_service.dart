import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

import '../../../core/export/export_exceptions.dart';
import '../../../core/export/export_paths.dart';
import '../../../core/export/external_export_manager.dart';
import '../../../core/export/html_audio.dart';
import '../../../core/export/html_practice.dart';
import '../../../core/export/html_text_artifacts.dart';
import '../../../core/export/html_visual.dart';
import '../../../core/export/html_whiteboard.dart';
import '../../../core/export/pdf_builder.dart';
import '../../../core/export/text_generators.dart';
import '../../audio_overview/domain/audio_script.dart';
import '../../visuals/domain/diagram_graph.dart';
import '../../visuals/domain/visual_payload.dart';
import '../../visuals/presentation/diagram_painter.dart';
import '../../whiteboard/domain/whiteboard_timeline.dart';
import '../../whiteboard/presentation/whiteboard_painter.dart';
import '../data/studio_repository.dart';
import '../domain/artifact_markdown.dart';
import '../domain/studio_models.dart';

class ArtifactExportService {
  ArtifactExportService({
    required this.manager,
    required this.studio,
  });

  final ExternalExportManager manager;
  final StudioRepository studio;

  List<String> formatsFor(StudioArtifact artifact) {
    return supportedFormatsFor(artifact.type, artifact.payload);
  }

  Future<ExportedFileResult> export({
    required StudioArtifact artifact,
    required String notebookTitle,
    required String format,
    required String languageCode,
  }) async {
    final payload = artifact.payload;
    final bytes = await _buildBytes(
      artifact: artifact,
      format: format,
      languageCode: languageCode,
    );
    final folder = buildArtifactExportFolder(
      notebookTitle: notebookTitle,
      artifactType: artifact.type,
      payload: payload,
    );
    final fileName = buildArtifactFileName(
      title: artifact.title,
      extension: format,
    );
    final result = await manager.writeFile(
      relativeFolder: folder,
      fileName: fileName,
      bytes: bytes,
      format: format,
      notebookId: artifact.notebookId,
      artifactId: artifact.id,
    );
    if (artifact.type == 'quiz' && format == 'pdf') {
      final answerBytes = await buildQuizPdf(
        quiz: QuizArtifact.fromJson(payload ?? const {}),
        answerKey: true,
        rtl: languageCode == 'ar',
      );
      await manager.writeFile(
        relativeFolder: folder,
        fileName: buildArtifactFileName(
          title: artifact.title,
          extension: 'pdf',
          suffix: '_answer_key',
        ),
        bytes: answerBytes,
        format: format,
        notebookId: artifact.notebookId,
        artifactId: artifact.id,
      );
    }
    await studio.setExportedPath(artifact.id, result.relativePath);
    return result;
  }

  Future<Uint8List> _buildBytes({
    required StudioArtifact artifact,
    required String format,
    required String languageCode,
  }) async {
    final rtl = languageCode == 'ar';
    final payload = artifact.payload;
    final matrixKey = exportMatrixKey(artifact.type, payload);

    switch (matrixKey) {
      case 'summary':
      case 'study_guide':
      case 'outline':
        final summary = SummaryArtifact.fromJson(
          payload ?? const {},
          defaultKind: matrixKey == 'summary'
              ? SummaryArtifact.kindSummary
              : matrixKey == 'study_guide'
                  ? SummaryArtifact.kindStudyGuide
                  : SummaryArtifact.kindOutline,
        );
        switch (format) {
          case 'html':
            final html = switch (matrixKey) {
              'outline' => buildOutlineHtml(
                  outline: summary,
                  languageCode: languageCode,
                ),
              'study_guide' => buildSummaryHtml(
                  summary: summary,
                  languageCode: languageCode,
                  studyGuide: true,
                ),
              _ => buildSummaryHtml(
                  summary: summary,
                  languageCode: languageCode,
                  studyGuide: false,
                ),
            };
            return Uint8List.fromList(html.codeUnits);
          case 'md':
            return Uint8List.fromList(artifactToMarkdown(artifact).codeUnits);
          case 'pdf':
            return buildMarkdownPdf(
              title: artifact.title,
              markdown: artifactToMarkdown(artifact),
              rtl: rtl,
            );
          case 'docx':
            return buildSummaryDocx(summary: summary, rtl: rtl);
          case 'json':
            return buildOutlineJson(summary);
          case 'opml':
            return buildOutlineOpml(summary);
        }
      case 'flashcards':
        final deck = FlashcardDeck.fromJson(payload ?? const {});
        switch (format) {
          case 'html':
            return Uint8List.fromList(
              buildFlashcardsHtml(deck: deck, languageCode: languageCode)
                  .codeUnits,
            );
          case 'csv':
            return buildFlashcardsCsv(deck);
          case 'json':
            return buildFlashcardsJson(deck);
          case 'apkg':
            return buildFlashcardsApkg(
              deck,
              tempDirPath: (await getTemporaryDirectory()).path,
            );
        }
      case 'quiz':
        final quiz = QuizArtifact.fromJson(payload ?? const {});
        switch (format) {
          case 'html':
            return Uint8List.fromList(
              buildQuizHtml(quiz: quiz, languageCode: languageCode).codeUnits,
            );
          case 'json':
            return buildQuizJson(quiz);
          case 'pdf':
            return buildQuizPdf(
              quiz: quiz,
              answerKey: false,
              rtl: rtl,
            );
        }
      case 'audio':
        final script = AudioScript.tryDecode(artifact.payloadJson);
        if (script == null) throw const ExportDirectoryException('export_failed');
        switch (format) {
          case 'html':
            return Uint8List.fromList(
              buildAudioHtml(script: script, languageCode: languageCode)
                  .codeUnits,
            );
          case 'srt':
            return Uint8List.fromList(buildSrt(script).codeUnits);
          case 'vtt':
            return Uint8List.fromList(buildVtt(script).codeUnits);
        }
      case 'whiteboard':
        final timeline = WhiteboardTimeline.tryDecode(artifact.payloadJson);
        if (timeline == null) throw const ExportDirectoryException('export_failed');
        switch (format) {
          case 'html':
            return Uint8List.fromList(
              buildWhiteboardHtml(
                timeline: timeline,
                languageCode: languageCode,
              ).codeUnits,
            );
          case 'json':
            return Uint8List.fromList(
              WhiteboardTimeline.encode(timeline).codeUnits,
            );
          case 'png':
            return _renderWhiteboardPng(timeline, step: timeline.steps.length - 1);
          case 'pdf':
            final stepPngs = <Uint8List>[];
            for (var i = 0; i < timeline.steps.length; i++) {
              stepPngs.add(await _renderWhiteboardPng(timeline, step: i));
            }
            return buildWhiteboardPdf(
              timeline: timeline,
              stepPngs: stepPngs,
              rtl: rtl,
              fonts: await loadPdfFonts(),
            );
        }
      case 'visual':
        final payload = VisualPayload.tryDecode(artifact.payloadJson);
        if (payload == null) throw const ExportDirectoryException('export_failed');
        switch (format) {
          case 'html':
            final imageBytes = payload.mode == VisualMode.image
                ? await _readVisualImage(artifact)
                : null;
            return Uint8List.fromList(
              buildVisualHtml(
                title: artifact.title,
                payload: payload,
                languageCode: languageCode,
                imageBytes: imageBytes,
              ).codeUnits,
            );
          case 'mmd':
            return buildMermaidText(payload.mermaid ?? '');
          case 'svg':
            if (payload.mode == VisualMode.svg) {
              return Uint8List.fromList((payload.svg ?? '').codeUnits);
            }
            if (payload.mode == VisualMode.image) {
              throw const ExportDirectoryException('export_unsupported_format:svg');
            }
            final graph = parseMermaidDiagram(
              payload.mermaid ?? '',
              fallbackTitle: artifact.title,
            );
            return Uint8List.fromList(buildDiagramSvg(graph).codeUnits);
          case 'png':
            if (payload.mode == VisualMode.image) {
              return _readVisualImage(artifact);
            }
            if (payload.mode == VisualMode.svg) {
              throw const ExportDirectoryException('export_unsupported_format:png');
            }
            final graph = parseMermaidDiagram(
              payload.mermaid ?? '',
              fallbackTitle: artifact.title,
            );
            return _renderDiagramPng(graph);
        }
      case 'note':
        switch (format) {
          case 'md':
            return Uint8List.fromList(artifactToMarkdown(artifact).codeUnits);
          case 'txt':
            return Uint8List.fromList(artifactToMarkdown(artifact).codeUnits);
          case 'pdf':
            return buildMarkdownPdf(
              title: artifact.title,
              markdown: artifactToMarkdown(artifact),
              rtl: rtl,
            );
        }
    }
    throw ExportDirectoryException('export_unsupported_format:$format');
  }

  Future<Uint8List> _renderWhiteboardPng(
    WhiteboardTimeline timeline, {
    required int step,
  }) async {
    final image = await captureWhiteboardImage(
      timeline,
      palette: WhiteboardPalette.light,
      step: step,
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw const ExportDirectoryException('export_failed');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<Uint8List> _renderDiagramPng(DiagramGraph graph) async {
    final image = await captureDiagramImage(
      graph,
      palette: DiagramPalette.light,
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw const ExportDirectoryException('export_failed');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<Uint8List> _readVisualImage(StudioArtifact artifact) async {
    final path = artifact.mediaPath;
    if (path == null || path.isEmpty) {
      throw const ExportDirectoryException('export_failed');
    }
    return File(path).readAsBytes();
  }
}
