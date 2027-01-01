import 'dart:convert';

enum AudioOverviewMode { monologue, dialogue }

const int maxAudioScriptSegments = 40;
const int maxAudioSegmentChars = 1200;
const int maxAudioScriptChars = 24000;

class AudioScriptSegment {
  const AudioScriptSegment({required this.speaker, required this.text});

  final String speaker;
  final String text;

  Map<String, dynamic> toJson() => {'speaker': speaker, 'text': text};

  factory AudioScriptSegment.fromJson(Map<String, dynamic> json) {
    final speaker = json['speaker'];
    final text = json['text'];
    if (text is! String || text.trim().isEmpty) {
      throw const FormatException('invalid_audio_segment');
    }
    return AudioScriptSegment(
      speaker: speaker is String && speaker.trim().isNotEmpty
          ? speaker.trim()
          : 'Narrator',
      text: text.trim(),
    );
  }
}

class AudioScript {
  const AudioScript({
    required this.title,
    required this.mode,
    required this.segments,
  });

  final String title;
  final AudioOverviewMode mode;
  final List<AudioScriptSegment> segments;

  String get modeLabel =>
      mode == AudioOverviewMode.dialogue ? 'dialogue' : 'monologue';

  Map<String, dynamic> toJson() => {
    'title': title,
    'mode': modeLabel,
    'segments': segments.map((s) => s.toJson()).toList(),
  };

  factory AudioScript.fromJson(Map<String, dynamic> json) {
    final title = json['title'];
    final modeRaw = json['mode'];
    final mode = modeRaw == 'dialogue'
        ? AudioOverviewMode.dialogue
        : AudioOverviewMode.monologue;
    final segments = json['segments'];
    if (segments is! List || segments.isEmpty) {
      throw const FormatException('invalid_audio_segments');
    }
    final parsed = <AudioScriptSegment>[];
    for (final raw in segments) {
      if (raw is! Map) throw const FormatException('invalid_audio_segment');
      parsed.add(
        AudioScriptSegment.fromJson(Map<String, dynamic>.from(raw)),
      );
    }
    return AudioScript(
      title: title is String && title.trim().isNotEmpty
          ? title.trim()
          : 'Audio Overview',
      mode: mode,
      segments: parsed,
    );
  }

  static String encode(AudioScript script) => jsonEncode(script.toJson());

  static AudioScript? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return AudioScript.fromJson(Map<String, dynamic>.from(decoded));
    } on FormatException {
      return null;
    }
  }
}
