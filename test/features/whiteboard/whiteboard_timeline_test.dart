import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/features/whiteboard/domain/whiteboard_timeline.dart';

void main() {
  group('parseWhiteboardResponse', () {
    test('parses all supported primitive types', () {
      const response = '''{
  "title": "Water Cycle",
  "steps": [
    {
      "title": "Evaporation",
      "narration": "Heat turns water into vapor.",
      "primitives": [
        {"type": "frame", "x": 10, "y": 20, "w": 300, "h": 200},
        {"type": "node", "x": 40, "y": 60, "w": 200, "h": 80, "label": "Ocean"},
        {"type": "arrow", "fromX": 40, "fromY": 60, "toX": 400, "toY": 120, "label": "heat"},
        {"type": "label", "x": 60, "y": 200, "text": "Water", "fontSize": 24},
        {"type": "equation", "x": 60, "y": 250, "text": "H2O", "fontSize": 28},
        {"type": "highlight", "x": 0, "y": 0, "w": 120, "h": 60}
      ]
    }
  ]
}''';
      final timeline = parseWhiteboardResponse(response);
      expect(timeline.title, 'Water Cycle');
      expect(timeline.steps, hasLength(1));
      final step = timeline.steps.single;
      expect(step.title, 'Evaporation');
      expect(step.narration, 'Heat turns water into vapor.');
      expect(
        step.primitives.map((p) => p.runtimeType),
        [
          FramePrimitive,
          NodePrimitive,
          ArrowPrimitive,
          LabelPrimitive,
          EquationPrimitive,
          HighlightPrimitive,
        ],
      );
      final label = step.primitives[3] as LabelPrimitive;
      expect(label.fontSize, 24);
    });

    test('clamps coordinates and clamps fontSize into range', () {
      const response = '''{
  "steps": [
    {
      "primitives": [
        {"type": "node", "x": -50, "y": 9999, "w": 5000, "h": 0, "label": "X"},
        {"type": "label", "x": 0, "y": 0, "text": "Y", "fontSize": 500}
      ]
    }
  ]
}''';
      final timeline = parseWhiteboardResponse(response);
      final node = timeline.steps.single.primitives.first as NodePrimitive;
      expect(node.x, 0);
      expect(node.y, whiteboardHeight);
      expect(node.width, whiteboardWidth);
      expect(node.height, 1);
      final label = timeline.steps.single.primitives.last as LabelPrimitive;
      expect(label.fontSize, 72);
    });

    test('truncates overly long text', () {
      final longText = 'ا' * 400;
      final timeline = parseWhiteboardResponse(
        '{"steps":[{"primitives":[{"type":"label","x":0,"y":0,"text":"$longText"}]}]}',
      );
      final label = timeline.steps.single.primitives.single as LabelPrimitive;
      expect(label.text.length, maxWhiteboardTextChars);
    });

    test('caps total steps and primitives per step', () {
      final primitives = List.generate(
        50,
        (i) => '{"type":"highlight","x":0,"y":0,"w":10,"h":10}',
      ).join(',');
      final steps = List.generate(
        40,
        (_) => '{"primitives":[$primitives]}',
      ).join(',');
      final timeline = parseWhiteboardResponse('{"steps":[$steps]}');
      expect(timeline.steps.length, lessThanOrEqualTo(maxWhiteboardSteps));
      final expectedSteps =
          (maxWhiteboardTotalPrimitives / maxWhiteboardPrimitivesPerStep)
              .ceil();
      expect(timeline.steps.length, expectedSteps);
      expect(
        timeline.steps.first.primitives.length,
        maxWhiteboardPrimitivesPerStep,
      );
      expect(timeline.primitiveCount, maxWhiteboardTotalPrimitives);
    });

    test('rejects unknown primitive types and missing fields', () {
      expect(
        () => parseWhiteboardResponse(
          '{"steps":[{"primitives":[{"type":"circle","x":0,"y":0}]}]}',
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => parseWhiteboardResponse(
          '{"steps":[{"primitives":[{"type":"node","x":0,"y":0}]}]}',
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => parseWhiteboardResponse(
          '{"steps":[{"primitives":[{"type":"label","x":0,"y":0,"text":" "}]}]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects responses without steps or JSON', () {
      expect(
        () => parseWhiteboardResponse('plain prose'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => parseWhiteboardResponse('{"steps":[]}'),
        throwsA(isA<FormatException>()),
      );
    });

    test('accepts a fenced JSON block', () {
      const response = '''Here is the timeline:
```json
{"title": "T", "steps": [{"primitives": [{"type": "highlight", "x": 1, "y": 2, "w": 3, "h": 4}]}]}
```''';
      final timeline = parseWhiteboardResponse(response);
      expect(timeline.title, 'T');
      expect(timeline.steps, hasLength(1));
    });
  });

  group('WhiteboardTimeline encoding', () {
    test('round-trips through encode and tryDecode', () {
      final timeline = parseWhiteboardResponse(
        '{"title":"Encoded","steps":[{"title":"S1","primitives":[{"type":"arrow","fromX":1,"fromY":2,"toX":3,"toY":4,"label":"go"}]}]}',
      );
      final decoded = WhiteboardTimeline.tryDecode(
        WhiteboardTimeline.encode(timeline),
      );
      expect(decoded, isNotNull);
      expect(decoded!.title, 'Encoded');
      expect(decoded.steps.single.title, 'S1');
      final arrow = decoded.steps.single.primitives.single as ArrowPrimitive;
      expect(arrow.label, 'go');
      expect(arrow.toX, 3);
    });

    test('rejects invalid payloads', () {
      expect(WhiteboardTimeline.tryDecode('bad'), isNull);
      expect(WhiteboardTimeline.tryDecode('{"steps":[]}'), isNull);
    });
  });
}
