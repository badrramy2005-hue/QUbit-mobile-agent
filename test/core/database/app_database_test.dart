import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seed() async {
    await db.customStatement(
      "INSERT INTO notebooks (id, title, created_at, updated_at, is_archived) "
      "VALUES ('nb1', 'Bio', 0, 0, 0), ('nb2', 'History', 0, 0, 0)",
    );
    await db.customStatement(
      "INSERT INTO sources (id, notebook_id, title, mime_type, origin_type, status, created_at) "
      "VALUES ('s1', 'nb1', 'Cells.pdf', 'application/pdf', 'file', 'indexed', 0), "
      "('s2', 'nb2', 'Rome.pdf', 'application/pdf', 'file', 'indexed', 0)",
    );
  }

  Future<void> insertChunk({
    required String id,
    required String sourceId,
    required String notebookId,
    required String normalized,
    required String locator,
  }) {
    return db.customStatement(
      'INSERT INTO source_chunks (id, source_id, notebook_id, chunk_index, locator_label, '
      'raw_content, normalized_content, token_estimate) VALUES (?, ?, ?, 0, ?, ?, ?, 1)',
      [id, sourceId, notebookId, locator, normalized, normalized],
    );
  }

  test('FTS5 triggers index inserts, updates and deletes', () async {
    await seed();
    await insertChunk(
      id: 'c1',
      sourceId: 's1',
      notebookId: 'nb1',
      normalized: 'mitochondria powerhouse',
      locator: 'p. 3',
    );

    expect(
      (await db.searchChunks(notebookId: 'nb1', ftsQuery: 'mitochondria')).length,
      1,
    );

    await db.customStatement(
      "UPDATE source_chunks SET normalized_content = 'ribosome protein' WHERE id = 'c1'",
    );
    expect(
      (await db.searchChunks(notebookId: 'nb1', ftsQuery: 'mitochondria')).length,
      0,
    );
    expect(
      (await db.searchChunks(notebookId: 'nb1', ftsQuery: 'ribosome')).length,
      1,
    );

    await db.customStatement("DELETE FROM source_chunks WHERE id = 'c1'");
    expect(
      (await db.searchChunks(notebookId: 'nb1', ftsQuery: 'ribosome')).length,
      0,
    );
  });

  test('search is isolated by notebookId', () async {
    await seed();
    await insertChunk(
      id: 'c2',
      sourceId: 's2',
      notebookId: 'nb2',
      normalized: 'roman empire',
      locator: 'p. 1',
    );

    expect(
      await db.searchChunks(notebookId: 'nb1', ftsQuery: 'empire'),
      isEmpty,
    );
    expect(
      (await db.searchChunks(notebookId: 'nb2', ftsQuery: 'empire')).length,
      1,
    );
  });
}
