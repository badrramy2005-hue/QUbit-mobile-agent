import 'dart:convert';

enum VisualMode { image, mermaid, svg }

class VisualPayload {
  const VisualPayload({
    required this.mode,
    required this.prompt,
    this.mermaid,
    this.svg,
    this.mimeType,
  });

  final VisualMode mode;
  final String prompt;
  final String? mermaid;
  final String? svg;
  final String? mimeType;

  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    'prompt': prompt,
    if (mermaid != null) 'mermaid': mermaid,
    if (svg != null) 'svg': svg,
    if (mimeType != null) 'mimeType': mimeType,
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
    return VisualPayload(
      mode: mode,
      prompt: prompt is String ? prompt : '',
      mermaid: mermaid is String ? mermaid : null,
      svg: svg is String ? svg : null,
      mimeType: json['mimeType'] is String
          ? json['mimeType'] as String
          : null,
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
