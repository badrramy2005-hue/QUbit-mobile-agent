import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/isolates/chunker.dart';
import '../../../core/utils/ids.dart';
import '../domain/source_entity.dart';

class SourceRepository {
  SourceRepository(this._db);

  final AppDatabase _db;

  Stream<List<SourceEntity>> watchSources(String notebookId) {
    final query = _db.select(_db.sources)
      ..where((t) => t.notebookId.equals(notebookId))
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return query.watch().map((rows) => rows.map(_map).toList());
  }

  Future<SourceEntity?> getSource(String id) async {
    final row = await (_db.select(_db.sources)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _map(row);
  }

  SourceEntity _map(Source row) => SourceEntity(
    id: row.id,
    notebookId: row.notebookId,
    title: row.title,
    mimeType: row.mimeType,
    originType: row.originType,
    localPath: row.localPath,
    remoteUrl: row.remoteUrl,
    status: SourceStatus.fromWire(row.status),
    errorCode: row.errorCode,
    pageCount: row.pageCount,
    createdAt: row.createdAt,
  );

  Future<SourceEntity> create({
    required String notebookId,
    required String title,
    required String mimeType,
    required String originType,
    String? localPath,
    String? remoteUrl,
    required SourceStatus status,
  }) async {
    final id = newId();
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db
        .into(_db.sources)
        .insert(
          SourcesCompanion.insert(
            id: id,
            notebookId: notebookId,
            title: title,
            mimeType: mimeType,
            originType: originType,
            localPath: Value(localPath),
            remoteUrl: Value(remoteUrl),
            status: status.wire,
            createdAt: now,
          ),
        );
    return SourceEntity(
      id: id,
      notebookId: notebookId,
      title: title,
      mimeType: mimeType,
      originType: originType,
      localPath: localPath,
      remoteUrl: remoteUrl,
      status: status,
      createdAt: now,
    );
  }

  Future<void> updateStatus(
    String sourceId,
    SourceStatus status, {
    String? errorCode,
    int? pageCount,
  }) async {
    await _db.customStatement(
      'UPDATE sources SET status = ?, error_code = ?, page_count = COALESCE(?, page_count) WHERE id = ?',
      [status.wire, errorCode, pageCount, sourceId],
    );
  }

  Future<void> insertChunks({
    required String sourceId,
    required String notebookId,
    required List<ChunkDraft> chunks,
  }) async {
    await _db.batch((batch) {
      batch.insertAll(
        _db.sourceChunks,
        chunks
            .map(
              (c) => SourceChunksCompanion.insert(
                id: newId(),
                sourceId: sourceId,
                notebookId: notebookId,
                chunkIndex: c.chunkIndex,
                locatorLabel: Value(c.locatorLabel),
                rawContent: c.rawContent,
                normalizedContent: c.normalizedContent,
                tokenEstimate: c.tokenEstimate,
              ),
            )
            .toList(),
      );
    });
  }

  Future<void> deleteSource(String sourceId) async {
    await _db.transaction(() async {
      await _db.customStatement(
        'DELETE FROM message_citations WHERE source_id = ?',
        [sourceId],
      );
      await _db.customStatement(
        'DELETE FROM source_chunks WHERE source_id = ?',
        [sourceId],
      );
      await _db.customStatement('DELETE FROM sources WHERE id = ?', [sourceId]);
    });
  }

  Future<int> countChunks(String sourceId) async {
    final row = await _db
        .customSelect(
          'SELECT COUNT(*) AS c FROM source_chunks WHERE source_id = ?',
          variables: [Variable.withString(sourceId)],
        )
        .getSingle();
    return row.read<int>('c');
  }

  Future<List<String>> getChunkContents(String sourceId, {int limit = 50}) async {
    final rows = await _db
        .customSelect(
          'SELECT raw_content FROM source_chunks WHERE source_id = ? '
          'ORDER BY chunk_index ASC LIMIT ?',
          variables: [Variable.withString(sourceId), Variable.withInt(limit)],
        )
        .get();
    return rows.map((r) => r.read<String>('raw_content')).toList();
  }

  Future<void> deleteChunks(String sourceId) async {
    await _db.customStatement(
      'DELETE FROM source_chunks WHERE source_id = ?',
      [sourceId],
    );
  }
}
