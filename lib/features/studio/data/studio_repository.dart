import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/ids.dart';
import '../../chat/domain/grounded_prompt.dart';
import '../domain/studio_models.dart';

class StudioRepository {
  StudioRepository(this._db);

  final AppDatabase _db;

  StudioArtifact _map(QueryRow row) {
    return StudioArtifact(
      id: row.read<String>('id'),
      notebookId: row.read<String>('notebook_id'),
      type: row.read<String>('type'),
      title: row.read<String>('title'),
      payloadJson: row.readNullable<String>('payload_json'),
      mediaPath: row.readNullable<String>('media_path'),
      exportedPath: row.readNullable<String>('exported_path'),
      createdAt: row.read<int>('created_at'),
    );
  }

  Stream<List<StudioArtifact>> watchArtifacts(String notebookId) {
    return _db
        .customSelect(
          'SELECT id, notebook_id, type, title, payload_json, media_path, '
          'exported_path, created_at '
          'FROM studio_artifacts WHERE notebook_id = ? '
          'ORDER BY created_at DESC',
          variables: [Variable.withString(notebookId)],
          readsFrom: {_db.studioArtifacts},
        )
        .watch()
        .map((rows) => rows.map(_map).toList());
  }

  Future<List<StudioArtifact>> getArtifacts(String notebookId) async {
    final rows = await _db
        .customSelect(
          'SELECT id, notebook_id, type, title, payload_json, media_path, '
          'exported_path, created_at '
          'FROM studio_artifacts WHERE notebook_id = ? '
          'ORDER BY created_at DESC',
          variables: [Variable.withString(notebookId)],
        )
        .get();
    return rows.map(_map).toList();
  }

  Future<StudioArtifact?> getArtifact(String id) async {
    final rows = await _db
        .customSelect(
          'SELECT id, notebook_id, type, title, payload_json, media_path, '
          'exported_path, created_at FROM studio_artifacts WHERE id = ?',
          variables: [Variable.withString(id)],
        )
        .get();
    return rows.isEmpty ? null : _map(rows.first);
  }

  Future<StudioArtifact> insertArtifact({
    String? id,
    required String notebookId,
    required String type,
    required String title,
    String? payloadJson,
    String? mediaPath,
  }) async {
    final artifactId = id ?? newId();
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db
        .into(_db.studioArtifacts)
        .insert(
          StudioArtifactsCompanion.insert(
            id: artifactId,
            notebookId: notebookId,
            type: type,
            title: title,
            payloadJson: Value(payloadJson),
            mediaPath: Value(mediaPath),
            createdAt: now,
          ),
        );
    return StudioArtifact(
      id: artifactId,
      notebookId: notebookId,
      type: type,
      title: title,
      payloadJson: payloadJson,
      mediaPath: mediaPath,
      createdAt: now,
    );
  }

  Future<void> setExportedPath(String artifactId, String path) async {
    await _db.customStatement(
      'UPDATE studio_artifacts SET exported_path = ? WHERE id = ?',
      [path, artifactId],
    );
  }

  Future<void> deleteArtifact(String id) async {
    await _db.customStatement('DELETE FROM studio_artifacts WHERE id = ?', [id]);
  }

  Future<void> setNotePinned(StudioArtifact artifact, bool pinned) async {
    final note = NoteArtifact.fromJson(artifact.payload ?? const {});
    final payload = NoteArtifact(
      title: note.title.isEmpty ? artifact.title : note.title,
      content: note.content,
      pinned: pinned,
    );
    await _db.customStatement(
      'UPDATE studio_artifacts SET payload_json = ? WHERE id = ?',
      [
        StudioRepository.encodeNote(payload),
        artifact.id,
      ],
    );
  }

  static String encodeNote(NoteArtifact note) => jsonEncode(note.toJson());

  Future<List<RetrievedChunk>> loadContextChunks(
    String notebookId, {
    int limit = 12,
  }) async {
    final rows = await _db
        .customSelect(
          'SELECT c.id, c.source_id, c.locator_label, c.raw_content, c.chunk_index, '
          's.title AS source_title '
          'FROM source_chunks c JOIN sources s ON s.id = c.source_id '
          'WHERE c.notebook_id = ? AND s.status = ? '
          'ORDER BY c.chunk_index ASC LIMIT ?',
          variables: [
            Variable.withString(notebookId),
            Variable.withString('indexed'),
            Variable.withInt(limit),
          ],
        )
        .get();
    return rows
        .map(
          (r) => RetrievedChunk(
            chunkId: r.read<String>('id'),
            sourceId: r.read<String>('source_id'),
            sourceTitle: r.read<String>('source_title'),
            locatorLabel: r.readNullable<String>('locator_label') ?? '',
            rawContent: r.read<String>('raw_content'),
          ),
        )
        .toList();
  }
}
