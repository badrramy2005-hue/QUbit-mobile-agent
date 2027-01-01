import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/ids.dart';
import '../domain/notebook_summary.dart';

class NotebookRepository {
  NotebookRepository(this._db);

  final AppDatabase _db;

  Stream<List<NotebookSummary>> watchSummaries() {
    return _db
        .customSelect(
          'SELECT n.id, n.title, n.description, n.created_at, n.updated_at, n.is_archived, '
          '(SELECT COUNT(*) FROM sources s WHERE s.notebook_id = n.id) AS source_count, '
          "(SELECT COUNT(*) FROM sources s WHERE s.notebook_id = n.id AND s.status = 'indexed') AS indexed_count, "
          '(SELECT MAX(e.created_at) FROM exported_files e WHERE e.notebook_id = n.id) AS last_export_at '
          'FROM notebooks n ORDER BY n.updated_at DESC',
          readsFrom: {_db.notebooks, _db.sources, _db.exportedFiles},
        )
        .watch()
        .map(
          (rows) => rows.map(_mapSummary).toList(),
        );
  }

  NotebookSummary _mapSummary(QueryRow r) => NotebookSummary(
    id: r.read<String>('id'),
    title: r.read<String>('title'),
    description: r.readNullable<String>('description'),
    createdAt: r.read<int>('created_at'),
    updatedAt: r.read<int>('updated_at'),
    isArchived: r.read<int>('is_archived') != 0,
    sourceCount: r.read<int>('source_count'),
    indexedSourceCount: r.read<int>('indexed_count'),
    lastExportAt: r.readNullable<int>('last_export_at'),
  );

  Future<NotebookSummary?> getSummary(String id) async {
    final rows = await _db
        .customSelect(
          'SELECT n.id, n.title, n.description, n.created_at, n.updated_at, n.is_archived, '
          '(SELECT COUNT(*) FROM sources s WHERE s.notebook_id = n.id) AS source_count, '
          "(SELECT COUNT(*) FROM sources s WHERE s.notebook_id = n.id AND s.status = 'indexed') AS indexed_count, "
          '(SELECT MAX(e.created_at) FROM exported_files e WHERE e.notebook_id = n.id) AS last_export_at '
          'FROM notebooks n WHERE n.id = ?',
          variables: [Variable.withString(id)],
        )
        .get();
    if (rows.isEmpty) return null;
    return _mapSummary(rows.first);
  }

  Future<String> create({required String title, String? description}) async {
    final id = newId();
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db
        .into(_db.notebooks)
        .insert(
          NotebooksCompanion.insert(
            id: id,
            title: title.trim(),
            description: Value(description?.trim()),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> update({
    required String id,
    required String title,
    String? description,
  }) async {
    await _db
        .update(_db.notebooks)
        .replace(
          Notebook(
            id: id,
            title: title.trim(),
            description: description?.trim(),
            createdAt: (await _db.getNotebook(id))!.createdAt,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
            isArchived: (await _db.getNotebook(id))!.isArchived,
          ),
        );
  }

  Future<void> touch(String id) async {
    await _db.customStatement(
      'UPDATE notebooks SET updated_at = ? WHERE id = ?',
      [DateTime.now().millisecondsSinceEpoch, id],
    );
  }

  Future<void> setArchived(String id, bool archived) async {
    await _db.customStatement(
      'UPDATE notebooks SET is_archived = ?, updated_at = ? WHERE id = ?',
      [archived ? 1 : 0, DateTime.now().millisecondsSinceEpoch, id],
    );
  }

  Future<void> delete(String id) async {
    await _db.transaction(() async {
      final sessionIds = await _db
          .customSelect(
            'SELECT id FROM chat_sessions WHERE notebook_id = ?',
            variables: [Variable.withString(id)],
          )
          .map((r) => r.read<String>('id'))
          .get();
      if (sessionIds.isNotEmpty) {
        final messageIds = await _db
            .customSelect(
              'SELECT id FROM chat_messages WHERE session_id IN (${List.filled(sessionIds.length, '?').join(',')})',
              variables: sessionIds.map(Variable.withString).toList(),
            )
            .map((r) => r.read<String>('id'))
            .get();
        if (messageIds.isNotEmpty) {
          await _db.customStatement(
            'DELETE FROM message_citations WHERE message_id IN (${List.filled(messageIds.length, '?').join(',')})',
            messageIds,
          );
        }
        await _db.customStatement(
          'DELETE FROM chat_messages WHERE session_id IN (${List.filled(sessionIds.length, '?').join(',')})',
          sessionIds,
        );
      }
      await _db.customStatement(
        'DELETE FROM chat_sessions WHERE notebook_id = ?',
        [id],
      );
      await _db.customStatement(
        'DELETE FROM message_citations WHERE source_id IN '
        '(SELECT id FROM sources WHERE notebook_id = ?)',
        [id],
      );
      await _db.customStatement(
        'DELETE FROM source_chunks WHERE notebook_id = ?',
        [id],
      );
      await _db.customStatement(
        'DELETE FROM sources WHERE notebook_id = ?',
        [id],
      );
      await _db.customStatement(
        'DELETE FROM studio_artifacts WHERE notebook_id = ?',
        [id],
      );
      await _db.customStatement(
        'DELETE FROM notebooks WHERE id = ?',
        [id],
      );
    });
  }
}

extension on AppDatabase {
  Future<Notebook?> getNotebook(String id) {
    return (select(notebooks)..where((t) => t.id.equals(id))).getSingleOrNull();
  }
}
