import 'dart:convert';

enum VisualMode { image, mermaid, svg }

class VisualNodeDetail {
  const VisualNodeDetail({
    this.definition,
    this.examples = const [],
    this.citation,
  });

  final String? definition;
  final List<String> examples;
  final String? citation;

  bool get isEmpty =>
      (definition == null || definition!.trim().isEmpty) &&
      examples.isEmpty &&
      (citation == null || citation!.trim().isEmpty);

  Map<String, dynamic> toJson() => {
    if (definition != null && definition!.trim().isNotEmpty)
      'definition': definition!.trim(),
    if (examples.isNotEmpty) 'examples': examples,
    if (citation != null && citation!.trim().isNotEmpty)
      'citation': citation!.trim(),
  };

  factory VisualNodeDetail.fromJson(Map<String, dynamic> json) {
    final rawDefinition = json['definition'];
    final rawCitation = json['citation'];
    final rawExamples = json['examples'];
    final examples = <String>[];
    if (rawExamples is List) {
      for (final item in rawExamples) {
        if (item is String && item.trim().isNotEmpty) {
          examples.add(item.trim());
        }
      }
    }
    return VisualNodeDetail(
      definition: rawDefinition is String && rawDefinition.trim().isNotEmpty
          ? rawDefinition.trim()
          : null,
      examples: examples,
      citation: rawCitation is String && rawCitation.trim().isNotEmpty
          ? rawCitation.trim()
          : null,
    );
  }
}

class VisualPayload {
  const VisualPayload({
    required this.mode,
    required this.prompt,
    this.mermaid,
    this.svg,
    this.mimeType,
    this.nodeDetails = const {},
    this.citations = const [],
  });

  final VisualMode mode;
  final String prompt;
  final String? mermaid;
  final String? svg;
  final String? mimeType;

  /// Model-provided grounded details keyed by Mermaid node id.
  final Map<String, VisualNodeDetail> nodeDetails;

  /// Source references the diagram was grounded in, formatted for display.
  final List<String> citations;

  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    'prompt': prompt,
    if (mermaid != null) 'mermaid': mermaid,
    if (svg != null) 'svg': svg,
    if (mimeType != null) 'mimeType': mimeType,
    if (nodeDetails.isNotEmpty)
      'nodeDetails': {
        for (final entry in nodeDetails.entries)
          if (!entry.value.isEmpty) entry.key: entry.value.toJson(),
      },
    if (citations.isNotEmpty) 'citations': citations,
  };

  factory VisualPayload.fromJson(Map<String, dynamic> json) {
    final modeRaw = json['mode'];
    final mode = switch (modeRaw) {
      'image' => VisualMode.image,
      'mermaid' => VisualMode.mermaid,
      'svg' => VisualMode.svg,
      _ => throw const FormatException('invalid_visual_mode'),
    };
    final prompt = json['prompt'];
    final mermaid = json['mermaid'];
    final svg = json['svg'];
    if (mode == VisualMode.mermaid &&
        (mermaid is! String || mermaid.trim().isEmpty)) {
      throw const FormatException('invalid_visual_payload');
    }
    if (mode == VisualMode.svg &&
        (svg is! String || svg.trim().isEmpty)) {
      throw const FormatException('invalid_visual_payload');
    }
    final details = <String, VisualNodeDetail>{};
    final rawDetails = json['nodeDetails'];
    if (rawDetails is Map) {
      for (final entry in rawDetails.entries) {
        if (entry.key is! String || entry.value is! Map) continue;
        final detail = VisualNodeDetail.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
        );
        if (!detail.isEmpty) details[entry.key as String] = detail;
      }
    }
    final citations = <String>[];
    final rawCitations = json['citations'];
    if (rawCitations is List) {
      for (final item in rawCitations) {
        if (item is String && item.trim().isNotEmpty) {
          citations.add(item.trim());
        }
      }
    }
    return VisualPayload(
      mode: mode,
      prompt: prompt is String ? prompt : '',
      mermaid: mermaid is String ? mermaid : null,
      svg: svg is String ? svg : null,
      mimeType: json['mimeType'] is String
          ? json['mimeType'] as String
          : null,
      nodeDetails: details,
      citations: citations,
    );
  }

  static String encode(VisualPayload payload) => jsonEncode(payload.toJson());

  static VisualPayload? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return VisualPayload.fromJson(Map<String, dynamic>.from(decoded));
    } on FormatException {
      return null;
    }
  }
}
