import 'dart:convert';

import '../../../core/utils/json_extract.dart';

const double whiteboardWidth = 1000;
const double whiteboardHeight = 600;
const int maxWhiteboardSteps = 20;
const int maxWhiteboardPrimitivesPerStep = 30;
const int maxWhiteboardTotalPrimitives = 200;
const int maxWhiteboardTextChars = 200;

sealed class WhiteboardPrimitive {
  const WhiteboardPrimitive();

  Map<String, dynamic> toJson();
}

class FramePrimitive extends WhiteboardPrimitive {
  const FramePrimitive({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final double x;
  final double y;
  final double width;
  final double height;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'frame',
    'x': x,
    'y': y,
    'w': width,
    'h': height,
  };
}

class NodePrimitive extends WhiteboardPrimitive {
  const NodePrimitive({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.label,
  });

  final double x;
  final double y;
  final double width;
  final double height;
  final String label;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'node',
    'x': x,
    'y': y,
    'w': width,
    'h': height,
    'label': label,
  };
}

class ArrowPrimitive extends WhiteboardPrimitive {
  const ArrowPrimitive({
    required this.fromX,
    required this.fromY,
    required this.toX,
    required this.toY,
    this.label,
  });

  final double fromX;
  final double fromY;
  final double toX;
  final double toY;
  final String? label;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'arrow',
    'fromX': fromX,
    'fromY': fromY,
    'toX': toX,
    'toY': toY,
    if (label != null) 'label': label,
  };
}

class LabelPrimitive extends WhiteboardPrimitive {
  const LabelPrimitive({
    required this.x,
    required this.y,
    required this.text,
    required this.fontSize,
  });

  final double x;
  final double y;
  final String text;
  final double fontSize;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'label',
    'x': x,
    'y': y,
    'text': text,
    'fontSize': fontSize,
  };
}

class EquationPrimitive extends WhiteboardPrimitive {
  const EquationPrimitive({
    required this.x,
    required this.y,
    required this.text,
    required this.fontSize,
  });

  final double x;
  final double y;
  final String text;
  final double fontSize;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'equation',
    'x': x,
    'y': y,
    'text': text,
    'fontSize': fontSize,
  };
}

class HighlightPrimitive extends WhiteboardPrimitive {
  const HighlightPrimitive({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final double x;
  final double y;
  final double width;
  final double height;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'highlight',
    'x': x,
    'y': y,
    'w': width,
    'h': height,
  };
}

class WhiteboardStep {
  const WhiteboardStep({
    this.title,
    this.narration,
    required this.primitives,
  });

  final String? title;
  final String? narration;
  final List<WhiteboardPrimitive> primitives;

  Map<String, dynamic> toJson() => {
    if (title != null) 'title': title,
    if (narration != null) 'narration': narration,
    'primitives': primitives.map((p) => p.toJson()).toList(),
  };
}

class WhiteboardTimeline {
  const WhiteboardTimeline({required this.title, required this.steps});

  final String title;
  final List<WhiteboardStep> steps;

  int get primitiveCount =>
      steps.fold(0, (total, step) => total + step.primitives.length);

  Map<String, dynamic> toJson() => {
    'title': title,
    'width': whiteboardWidth,
    'height': whiteboardHeight,
    'steps': steps.map((s) => s.toJson()).toList(),
  };

  static String encode(WhiteboardTimeline timeline) =>
      jsonEncode(timeline.toJson());

  static WhiteboardTimeline? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return WhiteboardTimeline.fromJson(Map<String, dynamic>.from(decoded));
    } on FormatException {
      return null;
    }
  }

  factory WhiteboardTimeline.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['steps'];
    if (rawSteps is! List || rawSteps.isEmpty) {
      throw const FormatException('invalid_timeline_steps');
    }
    final rawTitle = json['title'];
    if (rawTitle != null && rawTitle is! String) {
      throw const FormatException('invalid_timeline_title');
    }
    final title = rawTitle is String && rawTitle.trim().isNotEmpty
        ? rawTitle.trim()
        : 'Whiteboard';
    final steps = <WhiteboardStep>[];
    var totalPrimitives = 0;
    for (final rawStep in rawSteps) {
      if (steps.length >= maxWhiteboardSteps) break;
      if (totalPrimitives >= maxWhiteboardTotalPrimitives) break;
      if (rawStep is! Map) throw const FormatException('invalid_step');
      final stepMap = Map<String, dynamic>.from(rawStep);
      final stepTitle = _optionalString(stepMap, 'title');
      final narration = _optionalString(stepMap, 'narration');
      final rawPrimitives = stepMap['primitives'];
      if (rawPrimitives is! List) {
        throw const FormatException('invalid_primitives');
      }
      final primitives = <WhiteboardPrimitive>[];
      for (final raw in rawPrimitives) {
        if (primitives.length >= maxWhiteboardPrimitivesPerStep) break;
        if (totalPrimitives >= maxWhiteboardTotalPrimitives) break;
        if (raw is! Map) throw const FormatException('invalid_primitive');
        primitives.add(
          _parsePrimitive(Map<String, dynamic>.from(raw)),
        );
        totalPrimitives++;
      }
      if (primitives.isNotEmpty) {
        steps.add(
          WhiteboardStep(
            title: stepTitle,
            narration: narration,
            primitives: primitives,
          ),
        );
      }
    }
    if (steps.isEmpty) {
      throw const FormatException('invalid_timeline_empty');
    }
    return WhiteboardTimeline(title: title, steps: steps);
  }
}

String? _optionalString(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) return null;
  if (value is! String) throw const FormatException('invalid_string');
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String _requiredText(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value is! String || value.trim().isEmpty) {
    throw const FormatException('invalid_text');
  }
  var text = value.trim();
  if (text.length > maxWhiteboardTextChars) {
    text = text.substring(0, maxWhiteboardTextChars);
  }
  return text;
}

double _number(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value is! num) throw const FormatException('invalid_number');
  return value.toDouble();
}

double _coordX(Map<String, dynamic> map, [String key = 'x']) =>
    _number(map, key).clamp(0, whiteboardWidth).toDouble();

double _coordY(Map<String, dynamic> map, [String key = 'y']) =>
    _number(map, key).clamp(0, whiteboardHeight).toDouble();

double _dimW(Map<String, dynamic> map) =>
    _number(map, 'w').clamp(1, whiteboardWidth).toDouble();

double _dimH(Map<String, dynamic> map) =>
    _number(map, 'h').clamp(1, whiteboardHeight).toDouble();

WhiteboardPrimitive _parsePrimitive(Map<String, dynamic> map) {
  final type = map['type'];
  if (type is! String) throw const FormatException('invalid_primitive_type');
  switch (type) {
    case 'frame':
      return FramePrimitive(
        x: _coordX(map),
        y: _coordY(map),
        width: _dimW(map),
        height: _dimH(map),
      );
    case 'node':
      return NodePrimitive(
        x: _coordX(map),
        y: _coordY(map),
        width: _dimW(map),
        height: _dimH(map),
        label: _requiredText(map, 'label'),
      );
    case 'arrow':
      return ArrowPrimitive(
        fromX: _coordX(map, 'fromX'),
        fromY: _coordY(map, 'fromY'),
        toX: _coordX(map, 'toX'),
        toY: _coordY(map, 'toY'),
        label: _optionalString(map, 'label'),
      );
    case 'label':
      return LabelPrimitive(
        x: _coordX(map),
        y: _coordY(map),
        text: _requiredText(map, 'text'),
        fontSize: _fontSize(map),
      );
    case 'equation':
      return EquationPrimitive(
        x: _coordX(map),
        y: _coordY(map),
        text: _requiredText(map, 'text'),
        fontSize: _fontSize(map),
      );
    case 'highlight':
      return HighlightPrimitive(
        x: _coordX(map),
        y: _coordY(map),
        width: _dimW(map),
        height: _dimH(map),
      );
    default:
      throw const FormatException('invalid_primitive_type');
  }
}

double _fontSize(Map<String, dynamic> map) {
  final value = map['fontSize'];
  if (value == null) return 20;
  if (value is! num) throw const FormatException('invalid_number');
  return value.toDouble().clamp(8, 72).toDouble();
}

WhiteboardTimeline parseWhiteboardResponse(String response) {
  final text = extractJsonObjectText(response);
  if (text == null) throw const FormatException('invalid_timeline');
  final dynamic decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    throw const FormatException('invalid_timeline');
  }
  if (decoded is! Map) throw const FormatException('invalid_timeline');
  return WhiteboardTimeline.fromJson(Map<String, dynamic>.from(decoded));
}
