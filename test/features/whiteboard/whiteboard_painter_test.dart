import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/features/whiteboard/domain/whiteboard_timeline.dart';
import 'package:qubit_agent/features/whiteboard/presentation/whiteboard_painter.dart';

void main() {
  final timeline = parseWhiteboardResponse('''{
  "title": "Demo",
  "steps": [
    {
      "primitives": [
        {"type": "frame", "x": 10, "y": 10, "w": 200, "h": 120},
        {"type": "node", "x": 30, "y": 40, "w": 160, "h": 60, "label": "Root"},
        {"type": "arrow", "fromX": 190, "fromY": 70, "toX": 400, "toY": 70, "label": "leads to"},
        {"type": "label", "x": 420, "y": 60, "text": "Result", "fontSize": 20},
        {"type": "equation", "x": 420, "y": 120, "text": "a^2 + b^2 = c^2", "fontSize": 22},
        {"type": "highlight", "x": 400, "y": 110, "w": 300, "h": 50}
      ]
    },
    {
      "primitives": [
        {"type": "node", "x": 600, "y": 300, "w": 200, "h": 80, "label": "الخطوة"}
      ]
    }
  ]
}''');

  test('paints timeline primitives into a canvas without errors', () {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const ui.Rect.fromLTWH(0, 0, 1000, 600));
    final painter = TimelinePainter(
      timeline: timeline,
      visibleStep: 1,
      palette: WhiteboardPalette.light,
    );
    painter.paint(canvas, const Size(1000, 600));
    final picture = recorder.endRecording();
    expect(picture, isNotNull);
    picture.dispose();
  });

  test('shouldRepaint tracks timeline, step and palette changes', () {
    final base = TimelinePainter(
      timeline: timeline,
      visibleStep: 0,
      palette: WhiteboardPalette.light,
    );
    expect(
      base.shouldRepaint(
        TimelinePainter(
          timeline: timeline,
          visibleStep: 0,
          palette: WhiteboardPalette.light,
        ),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        TimelinePainter(
          timeline: timeline,
          visibleStep: 1,
          palette: WhiteboardPalette.light,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        TimelinePainter(
          timeline: timeline,
          visibleStep: 0,
          palette: WhiteboardPalette.fromTheme(ThemeData.dark()),
        ),
      ),
      isTrue,
    );
  });

  test('palette from theme matches explicit construction', () {
    final theme = ThemeData.dark();
    final palette = WhiteboardPalette.fromTheme(theme);
    expect(palette.background, theme.colorScheme.surface);
    expect(palette.primary, theme.colorScheme.primary);
    expect(WhiteboardPalette.light == WhiteboardPalette.light, isTrue);
    expect(WhiteboardPalette.light == WhiteboardPalette.fromTheme(theme), isFalse);
  });
}
