import 'dart:convert';

/// A single tool call emitted by a model as JSON, either as a standalone
/// object or inside an OpenAI-style `tool_calls` array.
class ParsedToolCall {
  const ParsedToolCall({
    required this.name,
    required this.arguments,
    required this.spanStart,
    required this.spanEnd,
    required this.raw,
  });

  final String name;
  final Map<String, dynamic> arguments;
  final int spanStart;
  final int spanEnd;
  final String raw;
}

/// Looks for balanced `{...}` candidates in [text] and parses any that look
/// like tool calls. This intentionally ignores ordinary JSON unless it has a
/// tool/function shape, so normal prose answers are untouched.
List<ParsedToolCall> extractToolCalls(String text) {
  final calls = <ParsedToolCall>[];
  var i = 0;
  while (i < text.length) {
    if (text.codeUnitAt(i) != 0x7B /* { */) {
      i++;
      continue;
    }
    final end = _findBalancedEnd(text, i);
    if (end < 0) {
      i++;
      continue;
    }
    final raw = text.substring(i, end + 1);
    final parsed = _parseCandidate(raw, i, end + 1);
    if (parsed != null) {
      calls.addAll(parsed);
      i = end + 1;
    } else {
      i++;
    }
  }
  return calls;
}

/// Removes all recognized tool-call JSON from model prose. Also cleans up
/// code fences that only contained a tool call.
String stripToolCalls(String text) {
  final calls = extractToolCalls(text);
  if (calls.isEmpty) return _cleanupFences(text);
  final spans = <(int, int)>[];
  for (final call in calls) {
    final span = (call.spanStart, call.spanEnd);
    if (!spans.contains(span)) spans.add(span);
  }
  spans.sort((a, b) => b.$1.compareTo(a.$1));
  var result = text;
  for (final span in spans) {
    result = result.substring(0, span.$1) + result.substring(span.$2);
  }
  return _cleanupFences(result).trim();
}

/// Text safe to show while tokens stream. Complete tool calls are stripped and
/// an unfinished trailing tool-call JSON object is hidden until complete.
String displayTextForStreaming(String text) {
  final stripped = stripToolCalls(text);
  final openFence = '```'.allMatches(stripped).length.isOdd;
  final searchFrom = openFence
      ? stripped.lastIndexOf('```')
      : 0;
  final tail = searchFrom < 0 ? '' : stripped.substring(searchFrom);
  final suspected = RegExp(
    r'''\{\s*"(?:tool|tool_name|tool_calls|function|name)"\s*:''',
    caseSensitive: false,
  ).firstMatch(tail);
  if (suspected != null) {
    final cut = (searchFrom < 0 ? 0 : searchFrom) + suspected.start;
    return stripped.substring(0, cut).trimRight();
  }
  if (openFence && searchFrom >= 0) {
    final afterFence = stripped.substring(searchFrom + 3).trimLeft();
    // Hide a dangling fence only when it begins with a tool-call-looking key.
    if (afterFence.startsWith('{') &&
        RegExp(r'''"(?:tool|tool_name|tool_calls|function|name)"''')
            .hasMatch(afterFence)) {
      return stripped.substring(0, searchFrom).trimRight();
    }
  }
  return stripped;
}

String _cleanupFences(String input) {
  var out = input.replaceAll(
    RegExp(r'```[a-zA-Z0-9_-]*\s*\n?\s*```'),
    '',
  );
  out = out.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return out.trim();
}

int _findBalancedEnd(String text, int start) {
  var depth = 0;
  var inString = false;
  var escaped = false;
  for (var i = start; i < text.length; i++) {
    final ch = text[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (ch == r'\') {
        escaped = true;
      } else if (ch == '"') {
        inString = false;
      }
      continue;
    }
    if (ch == '"') {
      inString = true;
    } else if (ch == '{') {
      depth++;
    } else if (ch == '}') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

List<ParsedToolCall>? _parseCandidate(String raw, int start, int end) {
  dynamic decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return null;
  }
  if (decoded is! Map) return null;
  final map = Map<String, dynamic>.from(decoded);

  if (map['tool_calls'] is List) {
    final results = <ParsedToolCall>[];
    for (final item in map['tool_calls'] as List) {
      if (item is! Map) continue;
      final call = _fromMap(Map<String, dynamic>.from(item), raw, start, end);
      if (call != null) results.add(call);
    }
    return results.isEmpty ? null : results;
  }

  final call = _fromMap(map, raw, start, end);
  return call == null ? null : [call];
}

ParsedToolCall? _fromMap(
  Map<String, dynamic> map,
  String raw,
  int start,
  int end,
) {
  String? name;
  Map<String, dynamic>? args;

  if (map['function'] is Map) {
    final fn = Map<String, dynamic>.from(map['function'] as Map);
    name = _stringOrNull(fn['name']);
    args = _argumentsFrom(fn);
  }
  name ??= _stringOrNull(map['tool']) ??
      _stringOrNull(map['tool_name']) ??
      _stringOrNull(map['name']);
  if (name == null || name.trim().isEmpty) return null;

  // Avoid treating ordinary structured snippets like {"name":"x"} as tools
  // unless there is a tool/arguments hint.
  final hasToolHint = map.containsKey('tool') ||
      map.containsKey('tool_name') ||
      map.containsKey('tool_calls') ||
      map.containsKey('function') ||
      map.containsKey('arguments') ||
      map.containsKey('parameters') ||
      map.containsKey('input');
  if (!hasToolHint) return null;

  args ??= _argumentsFrom(map);
  return ParsedToolCall(
    name: name.trim(),
    arguments: args ?? const <String, dynamic>{},
    spanStart: start,
    spanEnd: end,
    raw: raw,
  );
}

Map<String, dynamic>? _argumentsFrom(Map<String, dynamic> map) {
  dynamic rawArgs = map['arguments'] ??
      map['parameters'] ??
      map['input'] ??
      map['args'];
  if (rawArgs is String) {
    try {
      rawArgs = jsonDecode(rawArgs);
    } on FormatException {
      return <String, dynamic>{'value': rawArgs};
    }
  }
  if (rawArgs is Map) return Map<String, dynamic>.from(rawArgs);
  // Some simple tool calls put the query at the top level.
  final fallback = <String, dynamic>{};
  for (final entry in map.entries) {
    if (const {
      'tool',
      'tool_name',
      'name',
      'type',
      'function',
      'tool_calls',
      'id',
      'arguments',
      'parameters',
      'input',
      'args',
    }.contains(entry.key)) {
      continue;
    }
    fallback[entry.key] = entry.value;
  }
  return fallback.isEmpty ? null : fallback;
}

String? _stringOrNull(dynamic value) =>
    value is String ? value : (value == null ? null : null);
