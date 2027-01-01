import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../domain/diagram_graph.dart';

class DiagramPalette {
  const DiagramPalette({
    required this.background,
    required this.nodeFill,
    required this.nodeBorder,
    required this.text,
    required this.edge,
  });

  final Color background;
  final Color nodeFill;
  final Color nodeBorder;
  final Color text;
  final Color edge;

  factory DiagramPalette.fromTheme(ThemeData theme) {
    return DiagramPalette(
      background: theme.colorScheme.surface,
      nodeFill: theme.colorScheme.primaryContainer,
      nodeBorder: theme.colorScheme.primary,
      text: theme.colorScheme.onPrimaryContainer,
      edge: theme.colorScheme.secondary,
    );
  }

  static const light = DiagramPalette(
    background: Color(0xFFFFFFFF),
    nodeFill: Color(0xFFE8F0FE),
    nodeBorder: Color(0xFF2563EB),
    text: Color(0xFF1A1C1E),
    edge: Color(0xFF0F766E),
  );

  @override
  bool operator ==(Object other) {
    return other is DiagramPalette &&
        other.background == background &&
        other.nodeFill == nodeFill &&
        other.nodeBorder == nodeBorder &&
        other.text == text &&
        other.edge == edge;
  }

  @override
  int get hashCode =>
      Object.hash(background, nodeFill, nodeBorder, text, edge);
}

final RegExp _arabicRegex = RegExp(r'[\u0600-\u06FF]');

class DiagramPainter extends CustomPainter {
  DiagramPainter({required this.graph, required this.palette});

  final DiagramGraph graph;
  final DiagramPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = computeDiagramLayout(graph);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = palette.background,
    );
    final scale = math.min(
      size.width / layout.width,
      size.height / layout.height,
    );
    final dx = (size.width - layout.width * scale) / 2;
    final dy = (size.height - layout.height * scale) / 2;
    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);
    for (final le in layout.edges) {
      _paintEdge(canvas, le);
    }
    for (final ln in layout.nodes) {
      _paintNode(canvas, ln);
    }
    canvas.restore();
  }

  void _paintEdge(Canvas canvas, DiagramLayoutEdge le) {
    final paint = Paint()
      ..color = palette.edge
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (le.edge.dashed) {
      _drawDashedLine(canvas, le.from, le.to, paint);
    } else {
      canvas.drawLine(le.from, le.to, paint);
    }
    final angle = math.atan2(
      le.to.dy - le.from.dy,
      le.to.dx - le.from.dx,
    );
    const headLength = 16.0;
    const headAngle = 0.45;
    final p1 = Offset(
      le.to.dx - headLength * math.cos(angle - headAngle),
      le.to.dy - headLength * math.sin(angle - headAngle),
    );
    final p2 = Offset(
      le.to.dx - headLength * math.cos(angle + headAngle),
      le.to.dy - headLength * math.sin(angle + headAngle),
    );
    final head = Path()
      ..moveTo(le.to.dx, le.to.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();
    canvas.drawPath(head, Paint()..color = palette.edge);
    final label = le.edge.label;
    if (label != null && label.isNotEmpty) {
      _paintText(
        canvas,
        [label],
        Rect.fromCenter(
          center: Offset(le.labelPosition.dx, le.labelPosition.dy - 8),
          width: 200,
          height: 28,
        ),
        fontSize: 14,
        color: palette.edge,
        background: palette.background.withValues(alpha: 0.85),
      );
    }
  }

  void _drawDashedLine(Canvas canvas, Offset from, Offset to, Paint paint) {
    final total = (to - from).distance;
    if (total <= 0) return;
    const dash = 9.0;
    const gap = 6.0;
    final direction = (to - from) / total;
    var distance = 0.0;
    while (distance < total) {
      final end = math.min(distance + dash, total);
      canvas.drawLine(
        from + direction * distance,
        from + direction * end,
        paint,
      );
      distance = end + gap;
    }
  }

  void _paintNode(Canvas canvas, DiagramLayoutNode ln) {
    final rect = ln.rect;
    final fill = Paint()
      ..color = palette.nodeFill
      ..style = PaintingStyle.fill;
    final border = Paint()
      ..color = palette.nodeBorder
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    switch (ln.node.shape) {
      case DiagramShape.diamond:
        final path = Path()
          ..moveTo(rect.center.dx, rect.top)
          ..lineTo(rect.right, rect.center.dy)
          ..lineTo(rect.center.dx, rect.bottom)
          ..lineTo(rect.left, rect.center.dy)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, border);
      case DiagramShape.stadium:
        final rrect = RRect.fromRectAndRadius(
          rect,
          Radius.circular(rect.height / 2),
        );
        canvas.drawRRect(rrect, fill);
        canvas.drawRRect(rrect, border);
      case DiagramShape.box:
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(4));
        canvas.drawRRect(rrect, fill);
        canvas.drawRRect(rrect, border);
      case DiagramShape.rounded:
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(14));
        canvas.drawRRect(rrect, fill);
        canvas.drawRRect(rrect, border);
    }
    _paintText(
      canvas,
      ln.lines,
      rect,
      fontSize: 18,
      color: palette.text,
      centered: true,
    );
  }

  void _paintText(
    Canvas canvas,
    List<String> lines,
    Rect bounds, {
    required double fontSize,
    required Color color,
    bool centered = false,
    Color? background,
  }) {
    final text = lines.join('\n');
    final isRtl = _arabicRegex.hasMatch(text);
    final lineHeight = fontSize + 4;
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w500,
          height: (lineHeight / fontSize),
        ),
      ),
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: bounds.width - 16);
    final dx = bounds.left + (bounds.width - painter.width) / 2;
    final dy = bounds.top + (bounds.height - painter.height) / 2;
    if (background != null) {
      final padding = painter.width + 12;
      final bgRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(bounds.center.dx, bounds.center.dy),
          width: padding,
          height: painter.height + 4,
        ),
        const Radius.circular(6),
      );
      canvas.drawRRect(bgRect, Paint()..color = background);
    }
    painter.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(covariant DiagramPainter oldDelegate) {
    return oldDelegate.graph != graph || oldDelegate.palette != palette;
  }
}

Future<ui.Image> captureDiagramImage(
  DiagramGraph graph, {
  required DiagramPalette palette,
  Size size = const Size(diagramCanvasWidth, diagramCanvasHeight),
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Offset.zero & size);
  DiagramPainter(graph: graph, palette: palette).paint(canvas, size);
  final picture = recorder.endRecording();
  return picture.toImage(size.width.round(), size.height.round());
}
