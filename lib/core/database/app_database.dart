import 'package:drift/drift.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Notebooks,
    Sources,
    SourceChunks,
    ChatSessions,
    ChatMessages,
    MessageCitations,
    StudioArtifacts,
    McpServers,
    ByokProfiles,
    ExportedFiles,
    AppPreferences,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createFtsObjects();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await _migrateV1ToV2(m);
      }
    },
  );

  Future<void> _migrateV1ToV2(Migrator m) async {
    // Rebuild tables whose column contract changed in v2. Children keep their
    // `REFERENCES` by table name, which is restored after the rename.
    await customStatement(
      'CREATE TABLE chat_sessions_v2 ('
      'id TEXT NOT NULL PRIMARY KEY, '
      "scope TEXT NOT NULL DEFAULT 'notebook', "
      'notebook_id TEXT NULL REFERENCES notebooks(id), '
      "grounding_mode TEXT NOT NULL DEFAULT 'sources_only', "
      'title TEXT NOT NULL, '
      'created_at INTEGER NOT NULL, '
      'updated_at INTEGER NOT NULL)',
    );
    await customStatement(
      'INSERT INTO chat_sessions_v2 '
      '(id, scope, notebook_id, grounding_mode, title, created_at, updated_at) '
      "SELECT id, 'notebook', notebook_id, 'sources_only', title, created_at, "
      'updated_at FROM chat_sessions',
    );
    await customStatement('DROP TABLE chat_sessions');
    await customStatement('ALTER TABLE chat_sessions_v2 RENAME TO chat_sessions');

    await customStatement(
      'ALTER TABLE chat_messages ADD COLUMN tool_trace_json TEXT NULL',
    );

    await customStatement(
      'CREATE TABLE studio_artifacts_v2 ('
      'id TEXT NOT NULL PRIMARY KEY, '
      'notebook_id TEXT NOT NULL REFERENCES notebooks(id), '
      'type TEXT NOT NULL, '
      'title TEXT NOT NULL, '
      'payload_json TEXT NULL, '
      'media_path TEXT NULL, '
      'exported_path TEXT NULL, '
      'created_at INTEGER NOT NULL)',
    );
    await customStatement(
      'INSERT INTO studio_artifacts_v2 '
      '(id, notebook_id, type, title, payload_json, media_path, exported_path, '
      'created_at) '
      'SELECT id, notebook_id, type, title, payload_json, media_path, NULL, '
      'created_at FROM notes_and_artifacts',
    );
    await customStatement('DROP TABLE notes_and_artifacts');
    await customStatement(
      'ALTER TABLE studio_artifacts_v2 RENAME TO studio_artifacts',
    );

    await m.createTable(mcpServers);
    await m.createTable(exportedFiles);
    await _createFtsObjects();
  }

  Future<void> _createFtsObjects() async {
    await customStatement(
      "CREATE VIRTUAL TABLE IF NOT EXISTS chunks_fts USING fts5("
      "normalized_content, locator_label, "
      "content='source_chunks', content_rowid='rowid')",
    );
    await customStatement(
      'CREATE TRIGGER IF NOT EXISTS source_chunks_ai AFTER INSERT ON source_chunks BEGIN '
      'INSERT INTO chunks_fts(rowid, normalized_content, locator_label) '
      'VALUES (new.rowid, new.normalized_content, new.locator_label); '
      'END',
    );
    await customStatement(
      'CREATE TRIGGER IF NOT EXISTS source_chunks_ad AFTER DELETE ON source_chunks BEGIN '
      'INSERT INTO chunks_fts(chunks_fts, rowid, normalized_content, locator_label) '
      "VALUES ('delete', old.rowid, old.normalized_content, old.locator_label); "
      'END',
    );
    await customStatement(
      'CREATE TRIGGER IF NOT EXISTS source_chunks_au AFTER UPDATE ON source_chunks BEGIN '
      'INSERT INTO chunks_fts(chunks_fts, rowid, normalized_content, locator_label) '
      "VALUES ('delete', old.rowid, old.normalized_content, old.locator_label); "
      'INSERT INTO chunks_fts(rowid, normalized_content, locator_label) '
      'VALUES (new.rowid, new.normalized_content, new.locator_label); '
      'END',
    );
  }

  Future<List<QueryRow>> searchChunks({
    required String notebookId,
    required String ftsQuery,
    int limit = 10,
  }) {
    return customSelect(
      'SELECT c.id AS id, c.source_id AS source_id, c.locator_label AS locator_label, '
      'c.raw_content AS raw_content, s.title AS source_title, c.chunk_index AS chunk_index, '
      'bm25(chunks_fts) AS score '
      'FROM chunks_fts '
      'JOIN source_chunks c ON c.rowid = chunks_fts.rowid '
      'JOIN sources s ON s.id = c.source_id '
      'WHERE chunks_fts MATCH ? AND c.notebook_id = ? '
      'ORDER BY score LIMIT ?',
      variables: [
        Variable.withString(ftsQuery),
        Variable.withString(notebookId),
        Variable.withInt(limit),
      ],
    ).get();
  }

  /// Cross-notebook FTS5 search used by the General Assistant's
  /// `grounded_query` route.
  Future<List<QueryRow>> searchChunksGlobal({
    required String ftsQuery,
    int limit = 20,
  }) {
    return customSelect(
      'SELECT c.id AS id, c.source_id AS source_id, c.locator_label AS locator_label, '
      'c.raw_content AS raw_content, s.title AS source_title, c.chunk_index AS chunk_index, '
      'c.notebook_id AS notebook_id, bm25(chunks_fts) AS score '
      'FROM chunks_fts '
      'JOIN source_chunks c ON c.rowid = chunks_fts.rowid '
      'JOIN sources s ON s.id = c.source_id '
      'WHERE chunks_fts MATCH ? '
      'ORDER BY score LIMIT ?',
      variables: [Variable.withString(ftsQuery), Variable.withInt(limit)],
    ).get();
  }

  Future<bool> hasIndexedSources() async {
    final rows = await customSelect(
      'SELECT 1 AS present FROM source_chunks LIMIT 1',
    ).get();
    return rows.isNotEmpty;
  }
}
