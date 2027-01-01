import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../studio/domain/studio_models.dart';
import '../../studio/presentation/artifact_export_sheet.dart';
import '../domain/diagram_graph.dart';
import '../domain/visual_payload.dart';
import 'diagram_painter.dart';

class VisualViewer extends ConsumerStatefulWidget {
  const VisualViewer({super.key, required this.artifact});

  final StudioArtifact artifact;

  @override
  ConsumerState<VisualViewer> createState() => _VisualViewerState();
}

class _VisualViewerState extends ConsumerState<VisualViewer> {
  VisualPayload? _payload;
  DiagramGraph? _graph;

  @override
  void initState() {
    super.initState();
    final payload = VisualPayload.tryDecode(widget.artifact.payloadJson);
    _payload = payload;
    if (payload?.mode == VisualMode.mermaid) {
      try {
        _graph = parseMermaidDiagram(
          payload?.mermaid ?? '',
          fallbackTitle: widget.artifact.title,
        );
      } on FormatException {
        _graph = null;
      }
    }
  }

  Future<void> _export() {
    return showArtifactExportSheet(context, ref, artifact: widget.artifact);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final payload = _payload;
    if (payload == null) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SelectableText(widget.artifact.payloadJson ?? ''),
        ),
      );
    }
    final palette = DiagramPalette.fromTheme(theme);
    final Widget preview;
    switch (payload.mode) {
      case VisualMode.image:
        final path = widget.artifact.mediaPath;
        preview = path == null || path.isEmpty
            ? _MissingVisual(message: l10n.visualLoadFailed)
            : Image.file(
                File(path),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    _MissingVisual(message: l10n.visualLoadFailed),
              );
      case VisualMode.mermaid:
        final graph = _graph;
        preview = graph == null
            ? SelectableText(payload.mermaid ?? '')
            : AspectRatio(
                aspectRatio: diagramCanvasWidth / diagramCanvasHeight,
                child: CustomPaint(
                  painter: DiagramPainter(graph: graph, palette: palette),
                ),
              );
      case VisualMode.svg:
        preview = AspectRatio(
          aspectRatio: 16 / 10,
          child: SvgPicture.string(
            payload.svg ?? '',
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) =>
                _MissingVisual(message: l10n.visualLoadFailed),
          ),
        );
    }

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.artifact.title,
                      style: theme.textTheme.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Chip(
                    label: Text(
                      switch (payload.mode) {
                        VisualMode.image => l10n.visualModeImage,
                        VisualMode.mermaid => l10n.visualModeMermaid,
                        VisualMode.svg => l10n.visualModeSvg,
                      },
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4,
                    child: Center(child: preview),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(Icons.ios_share),
                    tooltip: l10n.visualExport,
                    onPressed: _export,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MissingVisual extends StatelessWidget {
  const _MissingVisual({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: 48,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
