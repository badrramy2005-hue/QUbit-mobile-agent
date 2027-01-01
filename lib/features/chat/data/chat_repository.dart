import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/ids.dart';
import '../domain/chat_entities.dart';
import '../domain/grounded_prompt.dart';
import '../domain/tool_trace.dart';

class ChatRepository {
  ChatRepository(this._db);

  final AppDatabase _db;

  Future<String> getOrCreateSession(String notebookId) async {
    final existing =
        await (_db.select(_db.chatSessions)
              ..where(
                (t) =>
                    t.scope.equals('notebook') &
                    t.notebookId.equals(notebookId),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) return existing.id;
    final id = newId();
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db
        .into(_db.chatSessions)
        .insert(
          ChatSessionsCompanion.insert(
            id: id,
            scope: const Value('notebook'),
            notebookId: Value(notebookId),
            groundingMode: const Value('sources_only'),
            title: 'Grounded chat',
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<String> createGeneralSession({String? title}) async {
    final id = newId();
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db
        .into(_db.chatSessions)
        .insert(
          ChatSessionsCompanion.insert(
            id: id,
            scope: const Value('general'),
            groundingMode: const Value('free'),
            title: (title == null || title.trim().isEmpty)
                ? 'New chat'
                : title.trim(),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  /// Copies every message up to and including [upToMessageId] from [sessionId]
  /// into a new general chat session, preserving citations.
  Future<String> forkGeneralSession({
    required String sessionId,
    required String upToMessageId,
  }) async {
    final source = await getSession(sessionId);
    final branchId = await createGeneralSession(
      title: source == null ? 'Branch copy' : '${source.title} (branch)',
    );
    final rows = await _db
        .customSelect(
          'SELECT * FROM chat_messages WHERE session_id = ? '
          'ORDER BY created_at ASC, id ASC',
          variables: [Variable.withString(sessionId)],
        )
        .get();
    final now = DateTime.now().millisecondsSinceEpoch;
    var lastCreatedAt = now;
    await _db.transaction(() async {
      for (final row in rows) {
        final originalId = row.read<String>('id');
        final newMessageId = newId();
        lastCreatedAt = lastCreatedAt + 1;
        await _db.customStatement(
          'INSERT INTO chat_messages (id, session_id, turn_id, role, content, '
          'model_id, tool_trace_json, status, error_code, created_at) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            newMessageId,
            branchId,
            row.data['turn_id'],
            row.data['role'],
            row.data['content'],
            row.data['model_id'],
            row.data['tool_trace_json'],
            row.data['status'],
            row.data['error_code'],
            lastCreatedAt,
          ],
        );
        await _db.customStatement(
          'INSERT INTO message_citations (id, message_id, source_id, chunk_id, '
          'quote_snippet, order_index) '
          'SELECT ?, ?, source_id, chunk_id, quote_snippet, order_index '
          'FROM message_citations WHERE message_id = ?',
          [newId(), newMessageId, originalId],
        );
        if (originalId == upToMessageId) break;
      }
    });
    return branchId;
  }

  Future<ChatSessionEntity?> getLatestGeneralSession() async {
    final row =
        await (_db.select(_db.chatSessions)
              ..where((t) => t.scope.equals('general'))
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _mapSession(row);
  }

  Stream<List<ChatSessionEntity>> watchGeneralSessions() {
    return (_db.select(_db.chatSessions)
          ..where((t) => t.scope.equals('general'))
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch()
        .map((rows) => rows.map(_mapSession).toList());
  }

  Future<List<ChatSessionEntity>> getGeneralSessions() async {
    final rows = await (_db.select(_db.chatSessions)
          ..where((t) => t.scope.equals('general'))
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
    return rows.map(_mapSession).toList();
  }

  Future<ChatSessionEntity?> getSession(String sessionId) async {
    final row = await (_db.select(_db.chatSessions)
          ..where((t) => t.id.equals(sessionId)))
        .getSingleOrNull();
    return row == null ? null : _mapSession(row);
  }

  ChatSessionEntity _mapSession(ChatSession row) {
    return ChatSessionEntity(
      id: row.id,
      scope: row.scope,
      notebookId: row.notebookId,
      groundingMode: row.groundingMode,
      title: row.title,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  Future<void> renameSession(String sessionId, String title) async {
    await _db.customStatement(
      'UPDATE chat_sessions SET title = ?, updated_at = ? WHERE id = ?',
      [
        title.trim().isEmpty ? 'New chat' : title.trim(),
        DateTime.now().millisecondsSinceEpoch,
        sessionId,
      ],
    );
  }

  Future<void> setGroundingMode(String sessionId, String mode) async {
    await _db.customStatement(
      'UPDATE chat_sessions SET grounding_mode = ? WHERE id = ?',
      [mode, sessionId],
    );
  }

  Future<void> deleteSession(String sessionId) async {
    await _db.transaction(() async {
      await _db.customStatement(
        'DELETE FROM message_citations WHERE message_id IN '
        '(SELECT id FROM chat_messages WHERE session_id = ?)',
        [sessionId],
      );
      await _db.customStatement(
        'DELETE FROM chat_messages WHERE session_id = ?',
        [sessionId],
      );
      await _db.customStatement(
        'DELETE FROM chat_sessions WHERE id = ?',
        [sessionId],
      );
    });
  }

  /// Captures a session with its messages and citations so a swipe-delete can
  /// be undone from the snackbar.
  Future<Map<String, dynamic>?> backupSession(String sessionId) async {
    final session = await getSession(sessionId);
    if (session == null) return null;
    final messages = await _db
        .customSelect(
          'SELECT * FROM chat_messages WHERE session_id = ? '
          'ORDER BY created_at ASC, id ASC',
          variables: [Variable.withString(sessionId)],
        )
        .get();
    final citations = await _db
        .customSelect(
          'SELECT mc.* FROM message_citations mc '
          'JOIN chat_messages m ON m.id = mc.message_id '
          'WHERE m.session_id = ?',
          variables: [Variable.withString(sessionId)],
        )
        .get();
    return {
      'session': {
        'id': session.id,
        'scope': session.scope,
        'notebook_id': session.notebookId,
        'grounding_mode': session.groundingMode,
        'title': session.title,
        'created_at': session.createdAt,
        'updated_at': session.updatedAt,
      },
      'messages': [for (final row in messages) Map<String, dynamic>.from(row.data)],
      'citations': [
        for (final row in citations) Map<String, dynamic>.from(row.data),
      ],
    };
  }

  Future<void> restoreSession(Map<String, dynamic> backup) async {
    final session = Map<String, dynamic>.from(backup['session'] as Map);
    final messages = (backup['messages'] as List? ?? const [])
        .cast<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    final citations = (backup['citations'] as List? ?? const [])
        .cast<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    await _db.transaction(() async {
      await _db.customStatement(
        'INSERT OR REPLACE INTO chat_sessions '
        '(id, scope, notebook_id, grounding_mode, title, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?)',
        [
          session['id'],
          session['scope'],
          session['notebook_id'],
          session['grounding_mode'],
          session['title'],
          session['created_at'],
          session['updated_at'],
        ],
      );
      for (final m in messages) {
        await _db.customStatement(
          'INSERT OR REPLACE INTO chat_messages '
          '(id, session_id, turn_id, role, content, model_id, tool_trace_json, '
          'status, error_code, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            m['id'],
            m['session_id'],
            m['turn_id'],
            m['role'],
            m['content'],
            m['model_id'],
            m['tool_trace_json'],
            m['status'],
            m['error_code'],
            m['created_at'],
          ],
        );
      }
      for (final c in citations) {
        await _db.customStatement(
          'INSERT OR REPLACE INTO message_citations '
          '(id, message_id, source_id, chunk_id, quote_snippet, order_index) '
          'VALUES (?, ?, ?, ?, ?, ?)',
          [
            c['id'],
            c['message_id'],
            c['source_id'],
            c['chunk_id'],
            c['quote_snippet'],
            c['order_index'],
          ],
        );
      }
    });
  }

  Future<List<ChatMessageEntity>> loadMessages(String sessionId) async {
    final rows =
        await (_db.select(_db.chatMessages)
              ..where((t) => t.sessionId.equals(sessionId))
              ..orderBy([
                (t) => OrderingTerm.asc(t.createdAt),
                (t) => OrderingTerm.asc(t.id),
              ]))
            .get();
    if (rows.isEmpty) return const [];
    final ids = rows.map((r) => r.id).toList();
    final placeholders = List.filled(ids.length, '?').join(',');
    final citationRows = await _db
        .customSelect(
          'SELECT id, message_id, source_id, chunk_id, quote_snippet, order_index '
          'FROM message_citations WHERE message_id IN ($placeholders) ORDER BY order_index ASC',
          variables: ids.map(Variable.withString).toList(),
        )
        .get();
    final citations = <String, List<CitationEntity>>{};
    for (final r in citationRows) {
      final entity = CitationEntity(
        id: r.read<String>('id'),
        messageId: r.read<String>('message_id'),
        sourceId: r.read<String>('source_id'),
        chunkId: r.read<String>('chunk_id'),
        quoteSnippet: r.read<String>('quote_snippet'),
        orderIndex: r.read<int>('order_index'),
      );
      citations.putIfAbsent(entity.messageId, () => []).add(entity);
    }
    return rows
        .map(
          (r) => ChatMessageEntity(
            id: r.id,
            sessionId: r.sessionId,
            turnId: r.turnId,
            role: r.role,
            content: r.content,
            modelId: r.modelId,
            toolTrace: decodeToolTrace(r.toolTraceJson),
            status: r.status,
            errorCode: r.errorCode,
            createdAt: r.createdAt,
            citations: citations[r.id] ?? const [],
          ),
        )
        .toList();
  }

  Future<void> insertMessage({
    required String id,
    required String sessionId,
    String? turnId,
    required String role,
    required String content,
    String? modelId,
    String? toolTraceJson,
    required String status,
    String? errorCode,
    required int createdAt,
  }) async {
    await _db
        .into(_db.chatMessages)
        .insert(
          ChatMessagesCompanion.insert(
            id: id,
            sessionId: sessionId,
            turnId: Value(turnId),
            role: role,
            content: content,
            modelId: Value(modelId),
            toolTraceJson: Value(toolTraceJson),
            status: status,
            errorCode: Value(errorCode),
            createdAt: createdAt,
          ),
        );
    await touchSession(sessionId, createdAt);
  }

  Future<void> updateMessage(
    String id, {
    String? content,
    String? status,
    String? errorCode,
    String? modelId,
    String? toolTraceJson,
  }) async {
    await (_db.update(_db.chatMessages)..where((t) => t.id.equals(id))).write(
      ChatMessagesCompanion(
        content: content == null ? const Value.absent() : Value(content),
        status: status == null ? const Value.absent() : Value(status),
        errorCode: errorCode == null ? const Value.absent() : Value(errorCode),
        modelId: modelId == null ? const Value.absent() : Value(modelId),
        toolTraceJson: toolTraceJson == null
            ? const Value.absent()
            : Value(toolTraceJson),
      ),
    );
  }

  Future<void> clearError(String messageId) async {
    await (_db.update(_db.chatMessages)..where((t) => t.id.equals(messageId)))
        .write(const ChatMessagesCompanion(errorCode: Value(null)));
  }

  Future<void> insertCitations(
    String messageId,
    List<GroundedCitation> citations,
  ) async {
    if (citations.isEmpty) return;
    await _db.batch((batch) {
      batch.insertAll(_db.messageCitations, [
        for (var i = 0; i < citations.length; i++)
          MessageCitationsCompanion.insert(
            id: newId(),
            messageId: messageId,
            sourceId: citations[i].sourceId,
            chunkId: citations[i].chunkId,
            quoteSnippet: citations[i].quoteSnippet,
            orderIndex: i,
          ),
      ]);
    });
  }

  Future<void> deleteCitations(String messageId) async {
    await _db.customStatement(
      'DELETE FROM message_citations WHERE message_id = ?',
      [messageId],
    );
  }

  Future<CitationDetails?> getCitationDetails(
    String sourceId,
    String chunkId,
  ) async {
    final rows = await _db
        .customSelect(
          'SELECT s.title AS source_title, c.locator_label AS locator_label, '
          'c.raw_content AS raw_content '
          'FROM source_chunks c JOIN sources s ON s.id = c.source_id '
          'WHERE c.id = ? AND c.source_id = ?',
          variables: [Variable.withString(chunkId), Variable.withString(sourceId)],
        )
        .get();
    if (rows.isEmpty) return null;
    final row = rows.first;
    return CitationDetails(
      sourceTitle: row.read<String>('source_title'),
      locatorLabel: row.readNullable<String>('locator_label') ?? '',
      quoteSnippet: row.read<String>('raw_content'),
    );
  }

  Future<void> touchSession(String sessionId, int now) async {
    await _db.customStatement(
      'UPDATE chat_sessions SET updated_at = ? WHERE id = ?',
      [now, sessionId],
    );
  }
}
