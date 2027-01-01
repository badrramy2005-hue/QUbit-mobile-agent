import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/database/app_database.dart';
import 'package:qubit_agent/features/notebooks/application/backup_service.dart';

void main() {
  late AppDatabase db;
  late BackupService backup;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    backup = BackupService(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seed() async {
    await db.customStatement(
      "INSERT INTO notebooks (id, title, description, created_at, updated_at, is_archived) "
      "VALUES ('n1', 'Biology', 'Notes', 1, 2, 0)",
    );
    await db.customStatement(
      "INSERT INTO sources (id, notebook_id, title, mime_type, origin_type, status, created_at) "
      "VALUES ('s1', 'n1', 'Cell.pdf', 'application/pdf', 'file', 'indexed', 3)",
    );
    await db.customStatement(
      "INSERT INTO source_chunks (id, source_id, notebook_id, chunk_index, locator_label, raw_content, normalized_content, token_estimate) "
      "VALUES ('c1', 's1', 'n1', 0, 'p. 1', 'Cells', 'cells', 2)",
    );
    await db.customStatement(
      "INSERT INTO chat_sessions (id, notebook_id, title, created_at, updated_at) "
      "VALUES ('sess1', 'n1', 'Chat', 4, 4)",
    );
    await db.customStatement(
      "INSERT INTO chat_messages (id, session_id, turn_id, role, content, status, created_at) "
      "VALUES ('m1', 'sess1', 't1', 'user', 'What is a cell?', 'complete', 5)",
    );
    await db.customStatement(
      "INSERT INTO message_citations (id, message_id, source_id, chunk_id, quote_snippet, order_index) "
      "VALUES ('cit1', 'm1', 's1', 'c1', 'Cells', 0)",
    );
    await db.customStatement(
      "INSERT INTO studio_artifacts (id, notebook_id, type, title, payload_json, created_at) "
      "VALUES ('a1', 'n1', 'note', 'Note', '{\"title\":\"Note\",\"content\":\"Hi\",\"pinned\":true}', 6)",
    );
    await db.customStatement(
      "INSERT INTO byok_profiles (id, provider_id, display_name, base_url, default_text_model, capabilities_json, is_enabled) "
      "VALUES ('p1', 'openai', 'One', 'https://api.test/v1', 'm1', '[\"text\"]', 1)",
    );
    await db.customStatement(
      "INSERT INTO app_preferences (key, value) VALUES ('byok_profile_id', 'p1'), ('theme_mode', 'dark')",
    );
  }

  test('export contains all tables and never API keys', () async {
    await seed();
    final json = await backup.exportJson();
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded['version'], BackupService.backupVersion);
    expect((decoded['notebooks'] as List).single['title'], 'Biology');
    expect((decoded['source_chunks'] as List).single['id'], 'c1');
    expect((decoded['message_citations'] as List).single['chunk_id'], 'c1');
    expect((decoded['studio_artifacts'] as List).single['type'], 'note');
    expect((decoded['byok_profiles'] as List).single['id'], 'p1');
    expect((decoded['app_preferences'] as List), hasLength(2));
    final lower = json.toLowerCase();
    expect(lower.contains('api_key'), isFalse);
    expect(lower.contains('secret'), isFalse);
  });

  test('import restores exported data into an empty database', () async {
    await seed();
    final json = await backup.exportJson();

    final target = AppDatabase(NativeDatabase.memory());
    addTearDown(target.close);
    await BackupService(target).importJson(json);

    final notebooks = await target
        .customSelect('SELECT title FROM notebooks')
        .get();
    expect(notebooks.single.read<String>('title'), 'Biology');
    final prefs = await target
        .customSelect(
          "SELECT value FROM app_preferences WHERE key = 'byok_profile_id'",
        )
        .get();
    expect(prefs.single.read<String>('value'), 'p1');
    final chunks = await target
        .customSelect(
          "SELECT c.id FROM source_chunks c JOIN chunks_fts f ON f.rowid = c.rowid "
          "WHERE chunks_fts MATCH 'cells'",
        )
        .get();
    expect(chunks.single.read<String>('id'), 'c1');
  });

  test('import replaces existing data and keeps FTS in sync', () async {
    await seed();
    final json = await backup.exportJson();

    final target = AppDatabase(NativeDatabase.memory());
    addTearDown(target.close);
    await target.customStatement(
      "INSERT INTO notebooks (id, title, description, created_at, updated_at, is_archived) "
      "VALUES ('old', 'Old notebook', NULL, 1, 1, 0)",
    );
    await target.customStatement(
      "INSERT INTO sources (id, notebook_id, title, mime_type, origin_type, status, created_at) "
      "VALUES ('old_s', 'old', 'Old.pdf', 'application/pdf', 'file', 'indexed', 1)",
    );
    await target.customStatement(
      "INSERT INTO source_chunks (id, source_id, notebook_id, chunk_index, locator_label, raw_content, normalized_content, token_estimate) "
      "VALUES ('old_c', 'old_s', 'old', 0, 'p. 1', 'Legacy content', 'legacy content', 2)",
    );

    await BackupService(target).importJson(json);

    final notebooks = await target
        .customSelect('SELECT id, title FROM notebooks')
        .get();
    expect(notebooks.map((r) => r.read<String>('id')), ['n1']);

    final oldHits = await target
        .customSelect(
          "SELECT rowid FROM chunks_fts WHERE chunks_fts MATCH 'legacy'",
        )
        .get();
    expect(oldHits, isEmpty);

    final newHits = await target
        .customSelect(
          "SELECT c.id FROM source_chunks c JOIN chunks_fts f ON f.rowid = c.rowid "
          "WHERE chunks_fts MATCH 'cells'",
        )
        .get();
    expect(newHits.single.read<String>('id'), 'c1');
  });

  test('rejects invalid and unsupported payloads', () async {
    expect(
      () => backup.importJson('not json'),
      throwsA(
        isA<BackupException>().having((e) => e.code, 'code', 'invalid_json'),
      ),
    );
    expect(
      () => backup.importJson('{"version":999}'),
      throwsA(
        isA<BackupException>().having(
          (e) => e.code,
          'code',
          'unsupported_backup',
        ),
      ),
    );
    expect(
      () => backup.importJson('{"version":1}'),
      throwsA(
        isA<BackupException>().having(
          (e) => e.code,
          'code',
          'unsupported_backup',
        ),
      ),
    );
  });
}
