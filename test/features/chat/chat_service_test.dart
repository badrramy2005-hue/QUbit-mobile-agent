import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/database/app_database.dart';
import 'package:qubit_agent/features/chat/application/chat_service.dart';

void main() {
  late AppDatabase db;
  late ChatService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    service = ChatService(db);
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
    required int index,
    required String normalized,
    required String raw,
  }) {
    return db.customStatement(
      'INSERT INTO source_chunks (id, source_id, notebook_id, chunk_index, locator_label, '
      'raw_content, normalized_content, token_estimate) VALUES (?, ?, ?, ?, ?, ?, ?, 1)',
      [id, sourceId, notebookId, index, 'p. ${index + 1}', raw, normalized],
    );
  }

  test('retrieves chunks from the requested notebook only', () async {
    await seed();
    await insertChunk(
      id: 'c1',
      sourceId: 's1',
      notebookId: 'nb1',
      index: 0,
      normalized: 'the mitochondria is the powerhouse of the cell',
      raw: 'The mitochondria is the powerhouse of the cell',
    );
    await insertChunk(
      id: 'c2',
      sourceId: 's2',
      notebookId: 'nb2',
      index: 0,
      normalized: 'the mitochondria of ancient rome',
      raw: 'The mitochondria of ancient Rome',
    );

    final results = await service.retrieve(
      notebookId: 'nb1',
      question: 'What does the mitochondria do?',
    );

    expect(results.map((c) => c.chunkId), ['c1']);
    expect(results.first.sourceTitle, 'Cells.pdf');
    expect(results.first.locatorLabel, 'p. 1');
  });

  test('retrieves Arabic content from diacritic-heavy queries', () async {
    await seed();
    await insertChunk(
      id: 'c1',
      sourceId: 's1',
      notebookId: 'nb1',
      index: 0,
      normalized: 'الخلية هي الوحدة الاساسية للحياة',
      raw: 'الخليّة هي الوحدة الأساسية للحياة',
    );

    final results = await service.retrieve(
      notebookId: 'nb1',
      question: 'ما هي الخليّة؟',
    );

    expect(results.map((c) => c.chunkId), contains('c1'));
  });

  test('returns empty for queries without searchable terms', () async {
    await seed();
    final results = await service.retrieve(notebookId: 'nb1', question: '؟ !');
    expect(results, isEmpty);
  });

  test('ranks earlier chunks ahead of later chunks on equal scores', () async {
    await seed();
    await insertChunk(
      id: 'late',
      sourceId: 's1',
      notebookId: 'nb1',
      index: 2,
      normalized: 'photosynthesis overview',
      raw: 'photosynthesis overview',
    );
    await insertChunk(
      id: 'early',
      sourceId: 's1',
      notebookId: 'nb1',
      index: 0,
      normalized: 'photosynthesis overview',
      raw: 'photosynthesis overview',
    );

    final results = await service.retrieve(
      notebookId: 'nb1',
      question: 'photosynthesis',
    );

    expect(results.first.chunkId, 'early');
  });

  test('boosts chunks whose source title matches the question', () async {
    await seed();
    await db.customStatement(
      "INSERT INTO sources (id, notebook_id, title, mime_type, origin_type, status, created_at) "
      "VALUES ('s3', 'nb1', 'Biology Notes.pdf', 'application/pdf', 'file', 'indexed', 0)",
    );
    await insertChunk(
      id: 'plain',
      sourceId: 's1',
      notebookId: 'nb1',
      index: 0,
      normalized: 'biology cells',
      raw: 'biology cells',
    );
    await insertChunk(
      id: 'titled',
      sourceId: 's3',
      notebookId: 'nb1',
      index: 1,
      normalized: 'biology cells',
      raw: 'biology cells',
    );

    final results = await service.retrieve(
      notebookId: 'nb1',
      question: 'biology',
    );

    expect(results.first.chunkId, 'titled');
  });

  test('searchChunks reads the source title join', () async {
    await seed();
    await insertChunk(
      id: 'c1',
      sourceId: 's1',
      notebookId: 'nb1',
      index: 0,
      normalized: 'enzymes speed up reactions',
      raw: 'Enzymes speed up reactions',
    );
    final rows = await db.searchChunks(
      notebookId: 'nb1',
      ftsQuery: 'enzymes',
    );
    expect(rows.single.read<String>('source_title'), 'Cells.pdf');
    expect(rows.single.read<int>('chunk_index'), 0);
    expect(rows.single.read<String>('id'), 'c1');
  });
}
