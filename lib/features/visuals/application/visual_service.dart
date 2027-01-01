import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../../core/capabilities/capability_gate.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/ids.dart';
import '../../byok/application/model_router.dart';
import '../../byok/data/byok_repository.dart';
import '../../chat/domain/grounded_prompt.dart';
import '../../studio/application/studio_service.dart';
import '../../studio/data/studio_repository.dart';
import '../../studio/domain/studio_models.dart';
import '../domain/diagram_graph.dart';
import '../domain/svg_sanitizer.dart';
import '../domain/visual_payload.dart';
import '../domain/visual_prompts.dart';

class VisualFileStore {
  Future<String> savePng(String artifactId, Uint8List bytes) async {
    final baseDir = await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${baseDir.path}${Platform.pathSeparator}qubit_visuals',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final safeId = artifactId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final file = File(
      '${dir.path}${Platform.pathSeparator}$safeId.png',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}

class VisualService {
  VisualService({
    required this.repository,
    required this.studio,
    required this.byok,
    required this.router,
    required this.api,
    VisualFileStore? fileStore,
  }) : fileStore = fileStore ?? VisualFileStore();

  final StudioRepository repository;
  final StudioService studio;
  final ByokRepository byok;
  final ModelRouter router;
  final ByokApiClient api;
  final VisualFileStore fileStore;

  Future<StudioArtifact> generate({
    required String notebookId,
    String? focus,
  }) async {
    final chunks = await repository.loadContextChunks(notebookId, limit: 8);
    if (chunks.isEmpty) throw const SourceFailure('no_sources');
    final cleanFocus = focus?.trim();
    final title = _artifactTitle(chunks, cleanFocus);
    final citations = _sourceCitations(chunks);

    final allowFallback = await byok.getFallbackRoutingEnabled();
    final candidates = await router.routeCandidates(
      allowFallback: allowFallback,
    );
    final imageCandidates = candidates.where(
      (p) =>
          p.capabilities.contains(Capability.imageGen) &&
          (p.defaultImageModel ?? '').trim().isNotEmpty,
    );

    if (imageCandidates.isNotEmpty) {
      final prompt = buildVisualImagePrompt(chunks: chunks, focus: cleanFocus);
      for (final profile in imageCandidates) {
        try {
          final key = await byok.readApiKey(profile.id);
          final bytes = await api.generateImage(
            profile: profile,
            apiKey: key,
            prompt: prompt,
          );
          if (bytes.isEmpty) throw const EmptyResponseFailure();
          final id = newId();
          final path = await fileStore.savePng(id, bytes);
          return await repository.insertArtifact(
            id: id,
            notebookId: notebookId,
            type: 'image',
            title: title,
            mediaPath: path,
            payloadJson: VisualPayload.encode(
              VisualPayload(
                mode: VisualMode.image,
                prompt: prompt,
                mimeType: 'image/png',
                citations: citations,
              ),
            ),
          );
        } catch (_) {
          // Try the next image-capable profile, then fall back to diagrams.
        }
      }
    }

    return _generateDiagram(
      notebookId: notebookId,
      chunks: chunks,
      focus: cleanFocus,
      title: title,
      citations: citations,
    );
  }

  Future<StudioArtifact> _generateDiagram({
    required String notebookId,
    required List<RetrievedChunk> chunks,
    required String? focus,
    required String title,
    required List<String> citations,
  }) async {
    final prompt = buildVisualDiagramPrompt(chunks: chunks, focus: focus);
    final response = await studio.completeText(
      prompt,
      system: visualDiagramSystemPrompt,
      structuredJson: false,
    );

    final plan = _parseDiagramPlan(response);
    final mermaidSource = plan?.mermaid ?? extractMermaidCode(response);
    if (mermaidSource != null) {
      try {
        final graph = parseMermaidDiagram(
          mermaidSource,
          fallbackTitle: title,
        );
        // Validate the SVG builder can serialize the parsed graph.
        buildDiagramSvg(graph);
        final graphTitle = graph.title == 'Diagram' || graph.title.isEmpty
            ? title
            : graph.title;
        return await repository.insertArtifact(
          notebookId: notebookId,
          type: 'image',
          title: graphTitle,
          payloadJson: VisualPayload.encode(
            VisualPayload(
              mode: VisualMode.mermaid,
              prompt: prompt,
              mermaid: mermaidSource,
              nodeDetails: plan?.details ?? const {},
              citations: citations,
            ),
          ),
        );
      } on FormatException {
        // Fall through to raw SVG extraction.
      }
    }

    final rawSvg = extractSvgMarkup(response);
    if (rawSvg != null) {
      try {
        final safeSvg = sanitizeSvg(rawSvg);
        return await repository.insertArtifact(
          notebookId: notebookId,
          type: 'image',
          title: title,
          payloadJson: VisualPayload.encode(
            VisualPayload(
              mode: VisualMode.svg,
              prompt: prompt,
              svg: safeSvg,
              mimeType: 'image/svg+xml',
              citations: citations,
            ),
          ),
        );
      } on FormatException {
        // Fall through to error below.
      }
    }
    throw const EmptyResponseFailure();
  }

  List<String> _sourceCitations(List<RetrievedChunk> chunks) {
    final seen = <String>{};
    final result = <String>[];
    for (final chunk in chunks) {
      final title = chunk.sourceTitle.trim();
      final locator = chunk.locatorLabel.trim();
      final label = title.isEmpty
          ? locator
          : locator.isEmpty
          ? title
          : '$title ($locator)';
      if (label.isNotEmpty && seen.add(label)) result.add(label);
    }
    return result;
  }

  _DiagramPlan? _parseDiagramPlan(String response) {
    var text = response.trim();
    if (text.isEmpty) return null;
    final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(text);
    if (fence != null && fence.group(1) != null) {
      text = fence.group(1)!.trim();
    } else if (!text.startsWith('{')) {
      final start = text.indexOf('{');
      final end = text.lastIndexOf('}');
      if (start < 0 || end <= start) return null;
      text = text.substring(start, end + 1);
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      final mermaid = map['mermaid'];
      if (mermaid is! String || mermaid.trim().isEmpty) return null;
      final details = <String, VisualNodeDetail>{};
      final rawNodes = map['nodes'];
      if (rawNodes is Map) {
        for (final entry in rawNodes.entries) {
          if (entry.key is! String || entry.value is! Map) continue;
          final detail = VisualNodeDetail.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          if (!detail.isEmpty) details[entry.key as String] = detail;
        }
      }
      return _DiagramPlan(mermaid: mermaid.trim(), details: details);
    } on FormatException {
      return null;
    }
  }

  String _artifactTitle(List<RetrievedChunk> chunks, String? focus) {
    if (focus != null && focus.isNotEmpty) {
      return focus.length > 60 ? '${focus.substring(0, 59)}…' : focus;
    }
    final sourceTitle = chunks.isEmpty ? '' : chunks.first.sourceTitle;
    final base = sourceTitle.trim().isEmpty ? 'Visual overview' : sourceTitle;
    final title = 'Visual · ${base.trim()}';
    return title.length > 60 ? '${title.substring(0, 59)}…' : title;
  }
}

class _DiagramPlan {
  const _DiagramPlan({required this.mermaid, required this.details});

  final String mermaid;
  final Map<String, VisualNodeDetail> details;
}
