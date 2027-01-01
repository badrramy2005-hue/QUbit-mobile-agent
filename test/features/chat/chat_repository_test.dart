import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/database/app_database.dart';
import 'package:qubit_agent/features/chat/data/chat_repository.dart';
import 'package:qubit_agent/features/chat/domain/grounded_prompt.dart';

void main() {
  late AppDatabase db;
  late ChatRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = ChatRepository(db);
    await db.customStatement(
      "INSERT INTO notebooks (id, title, created_at, updated_at, is_archived) "
      "VALUES ('nb1', 'Bio', 0, 0, 0)",
    );
    await db.customStatement(
      "INSERT INTO sources (id, notebook_id, title, mime_type, origin_type, status, created_at) "
      "VALUES ('s1', 'nb1', 'Cells.pdf', 'application/pdf', 'file', 'indexed', 0)",
    );
    await db.customStatement(
      'INSERT INTO source_chunks (id, source_id, notebook_id, chunk_index, locator_label, '
      "raw_content, normalized_content, token_estimate) VALUES ('c1', 's1', 'nb1', 0, 'p. 3', "
      "'Mitochondria text', 'mitochondria text', 2)",
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('creates a single session per notebook', () async {
    final first = await repo.getOrCreateSession('nb1');
    final second = await repo.getOrCreateSession('nb1');
    expect(first, second);
  });

  test('persists messages with citations and citation details', () async {
    final session = await repo.getOrCreateSession('nb1');
    await repo.insertMessage(
      id: 'm1',
      sessionId: session,
      turnId: 't1',
      role: 'assistant',
      content: 'Answer [1]',
      status: 'complete',
      createdAt: 10,
    );
    await repo.insertCitations('m1', const [
      GroundedCitation(
        marker: 1,
        chunkId: 'c1',
        sourceId: 's1',
        quoteSnippet: 'Mitochondria text',
      ),
    ]);

    final messages = await repo.loadMessages(session);
    expect(messages, hasLength(1));
    expect(messages.single.citations, hasLength(1));
    expect(messages.single.citations.single.chunkId, 'c1');

    final details = await repo.getCitationDetails('s1', 'c1');
    expect(details, isNotNull);
    expect(details!.sourceTitle, 'Cells.pdf');
    expect(details.locatorLabel, 'p. 3');
    expect(details.quoteSnippet, 'Mitochondria text');

    expect(await repo.getCitationDetails('s1', 'missing'), isNull);
  });

  test('failed turn keeps partial content and error code', () async {
    final session = await repo.getOrCreateSession('nb1');
    await repo.insertMessage(
      id: 'm1',
      sessionId: session,
      turnId: 't1',
      role: 'assistant',
      content: 'partial',
      status: 'streaming',
      createdAt: 10,
    );
    await repo.updateMessage(
      'm1',
      content: 'partial answer',
      status: 'failed',
      errorCode: 'network',
    );
    final messages = await repo.loadMessages(session);
    expect(messages.single.status, 'failed');
    expect(messages.single.errorCode, 'network');
    expect(messages.single.content, 'partial answer');

    await repo.clearError('m1');
    expect((await repo.loadMessages(session)).single.errorCode, isNull);
  });

  test('deleting citations removes them from loaded messages', () async {
    final session = await repo.getOrCreateSession('nb1');
    await repo.insertMessage(
      id: 'm1',
      sessionId: session,
      role: 'assistant',
      content: 'Answer [1]',
      status: 'complete',
      createdAt: 10,
    );
    await repo.insertCitations('m1', const [
      GroundedCitation(
        marker: 1,
        chunkId: 'c1',
        sourceId: 's1',
        quoteSnippet: 'Mitochondria text',
      ),
    ]);
    await repo.deleteCitations('m1');
    expect((await repo.loadMessages(session)).single.citations, isEmpty);
  });
}
