import 'dart:convert';

import 'audio_script.dart';

String? _extractJsonObject(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  var candidate = trimmed;
  final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(trimmed);
  if (fence != null && fence.group(1) != null) {
    candidate = fence.group(1)!.trim();
  } else {
    final start = candidate.indexOf('{');
    final end = candidate.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    candidate = candidate.substring(start, end + 1);
  }
  return candidate;
}

Map<String, dynamic>? _decodeObject(String raw) {
  final text = _extractJsonObject(raw);
  if (text == null) return null;
  try {
    final decoded = jsonDecode(text);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } on FormatException {
    return null;
  }
  return null;
}

/// Parses a grounded audio script response, preferring strict JSON and falling
/// back to a deterministic speaker-prefixed markdown format. Output is bounded
/// by segment count and character caps.
AudioScript parseAudioScriptResponse(
  String response, {
  required AudioOverviewMode mode,
  String fallbackTitle = 'Audio Overview',
}) {
  final map = _decodeObject(response);
  if (map != null) {
    final titleRaw = map['title'];
    final segmentsRaw = map['segments'];
    if (segmentsRaw is List && segmentsRaw.isNotEmpty) {
      final parsed = <AudioScriptSegment>[];
      var totalChars = 0;
      for (final raw in segmentsRaw) {
        if (parsed.length >= maxAudioScriptSegments) break;
        if (raw is! Map) continue;
        final rawText = raw['text'];
        if (rawText is! String || rawText.trim().isEmpty) continue;
        var text = rawText.trim();
        if (text.length > maxAudioSegmentChars) {
          text = text.substring(0, maxAudioSegmentChars).trim();
        }
        if (totalChars + text.length > maxAudioScriptChars) {
          final remaining = maxAudioScriptChars - totalChars;
          if (remaining <= 0) break;
          text = text.substring(0, remaining).trim();
        }
        if (text.isEmpty) continue;
        final rawSpeaker = raw['speaker'];
        final speaker = rawSpeaker is String && rawSpeaker.trim().isNotEmpty
            ? rawSpeaker.trim()
            : _defaultSpeaker(mode, parsed.length);
        parsed.add(AudioScriptSegment(speaker: speaker, text: text));
        totalChars += text.length;
        if (totalChars >= maxAudioScriptChars) break;
      }
      if (parsed.isNotEmpty) {
        return AudioScript(
          title: titleRaw is String && titleRaw.trim().isNotEmpty
              ? titleRaw.trim()
              : fallbackTitle,
          mode: mode,
          segments: parsed,
        );
      }
    }
  }
  return parseAudioScriptMarkdown(
    response,
    mode: mode,
    fallbackTitle: fallbackTitle,
  );
}

String _defaultSpeaker(AudioOverviewMode mode, int index) {
  if (mode == AudioOverviewMode.dialogue) {
    return index.isEven ? 'Host 1' : 'Host 2';
  }
  return 'Narrator';
}

AudioScript parseAudioScriptMarkdown(
  String text, {
  required AudioOverviewMode mode,
  String fallbackTitle = 'Audio Overview',
}) {
  var title = fallbackTitle;
  final segments = <AudioScriptSegment>[];
  var totalChars = 0;
  final prefixed = RegExp(
    r'^(?:\*\*)?([A-Za-z0-9\u0600-\u06FF][A-Za-z0-9\u0600-\u06FF ._-]{0,30}?)(?:\*\*)?\s*[:：]\s*(.+)$',
  );
  for (final rawLine in text.split(RegExp(r'\r?\n'))) {
    if (segments.length >= maxAudioScriptSegments) break;
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('# ')) {
      final value = line.substring(2).replaceAll('**', '').trim();
      if (value.isNotEmpty) title = value;
      continue;
    }
    if (line.startsWith('## ')) continue;
    String? speaker;
    String content = line;
    final match = prefixed.firstMatch(line);
    if (match != null) {
      speaker = match.group(1)!.trim();
      content = match.group(2)!.trim();
    }
    content = content.replaceAll('**', '').trim();
    if (content.isEmpty) continue;
    if (content.length > maxAudioSegmentChars) {
      content = content.substring(0, maxAudioSegmentChars).trim();
    }
    if (totalChars + content.length > maxAudioScriptChars) {
      final remaining = maxAudioScriptChars - totalChars;
      if (remaining <= 0) break;
      content = content.substring(0, remaining).trim();
    }
    if (content.isEmpty) continue;
    segments.add(
      AudioScriptSegment(
        speaker: speaker ?? _defaultSpeaker(mode, segments.length),
        text: content,
      ),
    );
    totalChars += content.length;
  }
  if (segments.isEmpty) throw const FormatException('invalid_audio_script');
  return AudioScript(title: title, mode: mode, segments: segments);
}
