import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../domain/whiteboard_timeline.dart';

class WhiteboardPalette {
  const WhiteboardPalette({
    required this.background,
    required this.surface,
    required this.onSurface,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });

  final Color background;
  final Color surface;
  final Color onSurface;
  final Color primary;
  final Color secondary;
  final Color tertiary;

  factory WhiteboardPalette.fromTheme(ThemeData theme) {
    return WhiteboardPalette(
      background: theme.colorScheme.surface,
      surface: theme.colorScheme.surfaceContainerHighest,
      onSurface: theme.colorScheme.onSurface,
      primary: theme.colorScheme.primary,
      secondary: theme.colorScheme.secondary,
      tertiary: theme.colorScheme.tertiary,
    );
  }

  static const light = WhiteboardPalette(
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFF1F4F8),
    onSurface: Color(0xFF1A1C1E),
    primary: Color(0xFF2563EB),
    secondary: Color(0xFF0F766E),
    tertiary: Color(0xFFD97706),
  );

  @override
  bool operator ==(Object other) {
    return other is WhiteboardPalette &&
        other.background == background &&
        other.surface == surface &&
        other.onSurface == onSurface &&
        other.primary == primary &&
        other.secondary == secondary &&
        other.tertiary == tertiary;
  }

  @override
  int get hashCode =>
      Object.hash(background, surface, onSurface, primary, secondary, tertiary);
}

final RegExp _arabicRegex = RegExp(r'[\u0600-\u06FF]');

class TimelinePainter extends CustomPainter {
  TimelinePainter({
    required this.timeline,
    required this.visibleStep,
    required this.palette,
  });

  final WhiteboardTimeline timeline;
  final int visibleStep;
  final WhiteboardPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / whiteboardWidth;
    final scaleY = size.height / whiteboardHeight;
    canvas.save();
    canvas.scale(scaleX, scaleY);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, whiteboardWidth, whiteboardHeight),
      Paint()..color = palette.background,
    );
    final last = visibleStep.clamp(0, timeline.steps.length - 1);
    for (var i = 0; i <= last; i++) {
      for (final primitive in timeline.steps[i].primitives) {
        _paintPrimitive(canvas, primitive);
      }
    }
    canvas.restore();
  }

  void _paintPrimitive(Canvas canvas, WhiteboardPrimitive primitive) {
    switch (primitive) {
      case FramePrimitive():
        final rect = Rect.fromLTWH(
          primitive.x,
          primitive.y,
          primitive.width,
          primitive.height,
        );
        final paint = Paint()
          ..color = palette.onSurface.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3;
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(14)),
          paint,
        );
      case NodePrimitive():
        final rect = Rect.fromLTWH(
          primitive.x,
          primitive.y,
          primitive.width,
          primitive.height,
        );
        final fill = Paint()
          ..color = palette.primary.withValues(alpha: 0.14)
          ..style = PaintingStyle.fill;
        final border = Paint()
          ..color = palette.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3;
        final rrect = RRect.fromRectAndRadius(
          rect,
          const Radius.circular(16),
        );
        canvas.drawRRect(rrect, fill);
        canvas.drawRRect(rrect, border);
        _paintText(
          canvas,
          primitive.label,
          rect,
          fontSize: 22,
          color: palette.onSurface,
          align: TextAlign.center,
          verticalCenter: true,
        );
      case ArrowPrimitive():
        final start = Offset(primitive.fromX, primitive.fromY);
        final end = Offset(primitive.toX, primitive.toY);
        final paint = Paint()
          ..color = palette.secondary
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(start, end, paint);
        final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
        const headLength = 18.0;
        const headAngle = 0.45;
        final p1 = Offset(
          end.dx - headLength * math.cos(angle - headAngle),
          end.dy - headLength * math.sin(angle - headAngle),
        );
        final p2 = Offset(
          end.dx - headLength * math.cos(angle + headAngle),
          end.dy - headLength * math.sin(angle + headAngle),
        );
        final head = Path()
          ..moveTo(end.dx, end.dy)
          ..lineTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..close();
        canvas.drawPath(head, Paint()..color = palette.secondary);
        final label = primitive.label;
        if (label != null && label.isNotEmpty) {
          final mid = Offset(
            (start.dx + end.dx) / 2,
            (start.dy + end.dy) / 2 - 26,
          );
          _paintText(
            canvas,
            label,
            Rect.fromLTWH(mid.dx - 120, mid.dy - 16, 240, 32),
            fontSize: 16,
            color: palette.secondary,
            align: TextAlign.center,
            verticalCenter: true,
          );
        }
      case LabelPrimitive():
        _paintText(
          canvas,
          primitive.text,
          Rect.fromLTWH(
            primitive.x,
            primitive.y,
            whiteboardWidth - primitive.x,
            primitive.fontSize * 2.2,
          ),
          fontSize: primitive.fontSize,
          color: palette.onSurface,
        );
      case EquationPrimitive():
        _paintText(
          canvas,
          primitive.text,
          Rect.fromLTWH(
            primitive.x,
            primitive.y,
            whiteboardWidth - primitive.x,
            primitive.fontSize * 2.2,
          ),
          fontSize: primitive.fontSize,
          color: palette.primary,
          fontStyle: FontStyle.italic,
        );
      case HighlightPrimitive():
        final rect = Rect.fromLTWH(
          primitive.x,
          primitive.y,
          primitive.width,
          primitive.height,
        );
        final paint = Paint()
          ..color = palette.tertiary.withValues(alpha: 0.22)
          ..style = PaintingStyle.fill;
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(18)),
          paint,
        );
    }
  }

  void _paintText(
    Canvas canvas,
    String text,
    Rect bounds, {
    required double fontSize,
    required Color color,
    TextAlign align = TextAlign.start,
    bool verticalCenter = false,
    FontStyle fontStyle = FontStyle.normal,
  }) {
    final isRtl = _arabicRegex.hasMatch(text);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w500,
          fontStyle: fontStyle,
        ),
      ),
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      textAlign: align,
      maxLines: 4,
      ellipsis: '…',
    )..layout(maxWidth: bounds.width < 40 ? 40 : bounds.width - 16);
    var dx = bounds.left + 8;
    if (align == TextAlign.center) {
      dx = bounds.left + (bounds.width - painter.width) / 2;
    }
    var dy = bounds.top + 6;
    if (verticalCenter) {
      dy = bounds.top + (bounds.height - painter.height) / 2;
    }
    painter.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(covariant TimelinePainter oldDelegate) {
    return oldDelegate.timeline != timeline ||
        oldDelegate.visibleStep != visibleStep ||
        oldDelegate.palette != palette;
  }
}

Future<ui.Image> captureWhiteboardImage(
  WhiteboardTimeline timeline, {
  required WhiteboardPalette palette,
  int? step,
  Size size = const Size(1000, 600),
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Offset.zero & size);
  TimelinePainter(
    timeline: timeline,
    visibleStep: step ?? timeline.steps.length - 1,
    palette: palette,
  ).paint(canvas, size);
  final picture = recorder.endRecording();
  return picture.toImage(size.width.round(), size.height.round());
}
