import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/features/visuals/domain/diagram_graph.dart';

void main() {
  group('parseMermaidDiagram', () {
    test('parses header, chained edges, labels and shapes', () {
      const source = '''flowchart TD
  A[Start] --> B{Decision}
  B -->|Yes| C(Do it)
  B -- No --> D((End))
  C -.-> D
  A ==> E([Done])
  E --- B
''';
      final graph = parseMermaidDiagram(source, fallbackTitle: 'Flow');
      expect(graph.title, 'Flow');
      expect(graph.direction, DiagramDirection.topDown);
      expect(graph.nodes.map((n) => n.id), ['A', 'B', 'C', 'D', 'E']);
      final shapes = {
        for (final node in graph.nodes) node.id: node.shape,
      };
      expect(shapes['A'], DiagramShape.box);
      expect(shapes['B'], DiagramShape.diamond);
      expect(shapes['C'], DiagramShape.rounded);
      expect(shapes['D'], DiagramShape.stadium);
      expect(shapes['E'], DiagramShape.stadium);
      expect(graph.edges, hasLength(6));
      expect(graph.edges[1].label, 'Yes');
      expect(graph.edges[2].label, 'No');
      expect(graph.edges[3].dashed, isTrue);
    });

    test('parses left-to-right direction and Arabic labels', () {
      const source = '''
```mermaid
flowchart LR
  الخلية --> النواة
```
''';
      final graph = parseMermaidDiagram(source);
      expect(graph.direction, DiagramDirection.leftRight);
      expect(graph.nodes.map((n) => n.label), contains('الخلية'));
      expect(graph.edges.single.from, graph.nodes.first.id);
    });

    test('extracts mermaid from fenced code and ignores prose and directives', () {
      const response = '''Here is the diagram you asked for:
```mermaid
flowchart TD
  %% comment
  classDef important fill:#f00
  subgraph Group
    X[One] --> Y["Two (item)"]
  end
  style X stroke:#000
```
Hope this helps!''';
      final graph = parseMermaidDiagram(response);
      expect(graph.nodes, hasLength(2));
      expect(
        graph.nodes.firstWhere((n) => n.id == 'Y').label,
        'Two (item)',
      );
      expect(graph.edges.single.label, isNull);
    });

    test('caps node and edge counts without fabricating edges', () {
      final lines = <String>['flowchart TD'];
      for (var i = 0; i < 60; i++) {
        lines.add('N$i[Label $i] --> N${i + 1}[Label ${i + 1}]');
      }
      final graph = parseMermaidDiagram(lines.join('\n'));
      expect(graph.nodes.length, lessThanOrEqualTo(maxDiagramNodes));
      expect(graph.edges.length, lessThanOrEqualTo(maxDiagramEdges));
      final ids = graph.nodes.map((n) => n.id).toSet();
      for (final edge in graph.edges) {
        expect(ids, contains(edge.from));
        expect(ids, contains(edge.to));
        expect(edge.from, isNot(edge.to));
      }
    });

    test('rejects responses without mermaid content', () {
      expect(
        () => parseMermaidDiagram('Just some plain prose without a diagram.'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => parseMermaidDiagram('flowchart TD\n'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('layout and SVG', () {
    test('computes layout within the canvas bounds', () {
      final graph = parseMermaidDiagram(
        'flowchart TD\n A[One] --> B[Two] --> C[Three]',
      );
      final layout = computeDiagramLayout(graph);
      expect(layout.nodes, hasLength(3));
      for (final node in layout.nodes) {
        expect(node.rect.left, greaterThanOrEqualTo(0));
        expect(node.rect.top, greaterThanOrEqualTo(0));
        expect(node.rect.right, lessThanOrEqualTo(diagramCanvasWidth));
        expect(node.rect.bottom, lessThanOrEqualTo(diagramCanvasHeight));
      }
      expect(layout.edges, hasLength(2));
    });

    test('handles cycles without infinite recursion', () {
      final graph = parseMermaidDiagram(
        'flowchart TD\n A --> B\n B --> C\n C --> A\n C --> D',
      );
      final layout = computeDiagramLayout(graph);
      expect(layout.nodes, hasLength(4));
      expect(layout.edges, hasLength(4));
    });

    test('lays out many sibling nodes without overlap', () {
      final lines = <String>['flowchart TD', 'Root[Root]'];
      for (var i = 0; i < 14; i++) {
        lines.add('Root --> N$i[Node $i]');
      }
      final graph = parseMermaidDiagram(lines.join('\n'));
      final layout = computeDiagramLayout(graph);
      expect(layout.nodes, hasLength(15));
      for (final node in layout.nodes) {
        expect(node.rect.left, greaterThanOrEqualTo(0));
        expect(node.rect.top, greaterThanOrEqualTo(0));
        expect(node.rect.right, lessThanOrEqualTo(layout.width + 0.01));
        expect(node.rect.bottom, lessThanOrEqualTo(layout.height + 0.01));
      }
      for (var i = 0; i < layout.nodes.length; i++) {
        for (var j = i + 1; j < layout.nodes.length; j++) {
          final a = layout.nodes[i].rect;
          final b = layout.nodes[j].rect;
          final overlap =
              a.left < b.right - 0.01 &&
              b.left < a.right - 0.01 &&
              a.top < b.bottom - 0.01 &&
              b.top < a.bottom - 0.01;
          expect(
            overlap,
            isFalse,
            reason:
                'Nodes ${layout.nodes[i].node.id} and ${layout.nodes[j].node.id} overlap',
          );
        }
      }
    });

    test('builds SVG with escaped labels and RTL direction', () {
      final graph = parseMermaidDiagram('''flowchart LR
  A["A & B < C"] --> B["الخطوة"]
''');
      final svg = buildDiagramSvg(graph);
      expect(svg, startsWith('<svg'));
      expect(svg, contains('</svg>'));
      expect(svg, contains('A &amp; B &lt; C'));
      expect(svg, contains('direction="rtl"'));
      expect(svg, isNot(contains('<script')));
    });
  });
}
