import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/features/visuals/domain/diagram_graph.dart';
import 'package:qubit_agent/features/visuals/presentation/diagram_painter.dart';

void main() {
  final graph = parseMermaidDiagram('''flowchart TD
  A[Start] --> B{Choice}
  B -->|Yes| C[Action]
  B -->|No| D((End))
  C -.-> D
''');

  test('paints diagram primitives without errors', () {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const ui.Rect.fromLTWH(0, 0, 1000, 650));
    DiagramPainter(
      graph: graph,
      palette: DiagramPalette.light,
    ).paint(canvas, const Size(1000, 650));
    final picture = recorder.endRecording();
    expect(picture, isNotNull);
    picture.dispose();
  });

  test('shouldRepaint tracks graph and palette changes', () {
    final base = DiagramPainter(graph: graph, palette: DiagramPalette.light);
    expect(
      base.shouldRepaint(
        DiagramPainter(graph: graph, palette: DiagramPalette.light),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        DiagramPainter(
          graph: parseMermaidDiagram('flowchart TD\n X --> Y'),
          palette: DiagramPalette.light,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        DiagramPainter(
          graph: graph,
          palette: DiagramPalette.fromTheme(ThemeData.dark()),
        ),
      ),
      isTrue,
    );
  });
}
