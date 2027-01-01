String? extractJsonObjectText(String raw) {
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
