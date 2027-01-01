import '../../../core/database/app_database.dart';
import '../../../core/utils/fts_query.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../domain/grounded_prompt.dart';

class ChatService {
  ChatService(this._db);

  final AppDatabase _db;

  /// Notebook-isolated FTS5 BM25 retrieval with lightweight metadata weighting
  /// (earlier chunks in a source get a tiny tie-break bonus).
  Future<List<RetrievedChunk>> retrieve({
    required String notebookId,
    required String question,
    int candidateLimit = 20,
    int topK = defaultTopK,
  }) async {
    final ftsQuery = buildFtsQuery(question);
    if (ftsQuery.isEmpty) return const [];
    final rows = await _db.searchChunks(
      notebookId: notebookId,
      ftsQuery: ftsQuery,
      limit: candidateLimit,
    );
    final questionTerms = normalizeForSearch(question)
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 2)
        .toSet();
    final scored = rows.map((r) {
      final score = r.read<double>('score');
      final chunkIndex = r.read<int>('chunk_index');
      final title = normalizeForSearch(r.read<String>('source_title'));
      final titleMatches = questionTerms
          .where((term) => title.contains(term))
          .length;
      return (
        weighted: score - titleMatches * 0.25 + chunkIndex * 0.001,
        chunk: RetrievedChunk(
          chunkId: r.read<String>('id'),
          sourceId: r.read<String>('source_id'),
          sourceTitle: r.read<String>('source_title'),
          locatorLabel: r.readNullable<String>('locator_label') ?? '',
          rawContent: r.read<String>('raw_content'),
        ),
      );
    }).toList();
    scored.sort((a, b) => a.weighted.compareTo(b.weighted));
    return scored.take(topK).map((e) => e.chunk).toList();
  }
}
