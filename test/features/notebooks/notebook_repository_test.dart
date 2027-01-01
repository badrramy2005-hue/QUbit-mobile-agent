import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/database/app_database.dart';
import 'package:qubit_agent/features/notebooks/data/notebook_repository.dart';

void main() {
  late AppDatabase db;
  late NotebookRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = NotebookRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('creates, updates, archives and counts sources', () async {
    final id = await repo.create(title: '  Bio  ', description: ' Cells ');
    var summary = (await repo.getSummary(id))!;
    expect(summary.title, 'Bio');
    expect(summary.description, 'Cells');
    expect(summary.sourceCount, 0);
    expect(summary.isArchived, isFalse);

    await repo.update(id: id, title: 'Biology', description: null);
    summary = (await repo.getSummary(id))!;
    expect(summary.title, 'Biology');
    expect(summary.description, isNull);

    await repo.setArchived(id, true);
    expect((await repo.getSummary(id))!.isArchived, isTrue);
    await repo.setArchived(id, false);
    expect((await repo.getSummary(id))!.isArchived, isFalse);

    await db.customStatement(
      "INSERT INTO sources (id, notebook_id, title, mime_type, origin_type, status, created_at) "
      "VALUES ('s1', ?, 'Cells.pdf', 'application/pdf', 'file', 'indexed', 0)",
      [id],
    );
    expect((await repo.getSummary(id))!.sourceCount, 1);
  });

  test('delete cascades sources, chunks, sessions, messages and citations', () async {
    final id = await repo.create(title: 'Bio');
    await db.customStatement(
      "INSERT INTO sources (id, notebook_id, title, mime_type, origin_type, status, created_at) "
      "VALUES ('s1', ?, 'Cells.pdf', 'application/pdf', 'file', 'indexed', 0)",
      [id],
    );
    await db.customStatement(
      'INSERT INTO source_chunks (id, source_id, notebook_id, chunk_index, locator_label, '
      "raw_content, normalized_content, token_estimate) VALUES ('c1', 's1', ?, 0, 'p. 1', "
      "'mitochondria', 'mitochondria', 1)",
      [id],
    );
    await db.customStatement(
      "INSERT INTO chat_sessions (id, notebook_id, title, created_at, updated_at) "
      "VALUES ('sess1', ?, 'chat', 0, 0)",
      [id],
    );
    await db.customStatement(
      "INSERT INTO chat_messages (id, session_id, role, content, status, created_at) "
      "VALUES ('m1', 'sess1', 'assistant', 'answer', 'complete', 0)",
    );
    await db.customStatement(
      "INSERT INTO message_citations (id, message_id, source_id, chunk_id, quote_snippet, order_index) "
      "VALUES ('cit1', 'm1', 's1', 'c1', 'quote', 0)",
    );
    await db.customStatement(
      "INSERT INTO studio_artifacts (id, notebook_id, type, title, created_at) "
      "VALUES ('n1', ?, 'note', 'note', 0)",
      [id],
    );

    await repo.delete(id);

    expect(await repo.getSummary(id), isNull);
    for (final table in [
      'sources',
      'source_chunks',
      'chat_sessions',
      'chat_messages',
      'message_citations',
      'studio_artifacts',
    ]) {
      final rows = await db.customSelect('SELECT COUNT(*) AS c FROM $table').get();
      expect(rows.single.read<int>('c'), 0, reason: table);
    }
    final search = await db.searchChunks(
      notebookId: id,
      ftsQuery: 'mitochondria',
    );
    expect(search, isEmpty);
  });
}
