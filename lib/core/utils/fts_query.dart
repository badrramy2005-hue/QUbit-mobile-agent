import 'arabic_normalizer.dart';

final RegExp _separator = RegExp(r'[^\w\u0600-\u06FF]+');

/// Builds a safe FTS5 OR-query from the same normalization used at index time.
String buildFtsQuery(String question, {int maxTerms = 12}) {
  final normalized = normalizeForSearch(question);
  final terms = <String>[];
  for (final raw in normalized.split(_separator)) {
    if (raw.length < 2) continue;
    if (!terms.contains(raw)) terms.add(raw);
    if (terms.length >= maxTerms) break;
  }
  if (terms.isEmpty) return '';
  return terms.map((t) => '"$t"').join(' OR ');
}
