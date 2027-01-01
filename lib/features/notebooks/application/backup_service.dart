import 'dart:convert';

import '../../../core/database/app_database.dart';

class BackupException implements Exception {
  const BackupException(this.code);

  final String code;

  @override
  String toString() => 'BackupException($code)';
}

class _TableSpec {
  const _TableSpec(this.name, this.columns);
  final String name;
  final List<String> columns;
}

const List<_TableSpec> _backupTables = [
  _TableSpec('notebooks', [
    'id',
    'title',
    'description',
    'created_at',
    'updated_at',
    'is_archived',
  ]),
  _TableSpec('sources', [
    'id',
    'notebook_id',
    'title',
    'mime_type',
    'origin_type',
    'local_path',
    'remote_url',
    'status',
    'error_code',
    'page_count',
    'created_at',
  ]),
  _TableSpec('source_chunks', [
    'id',
    'source_id',
    'notebook_id',
    'chunk_index',
    'locator_label',
    'raw_content',
    'normalized_content',
    'token_estimate',
  ]),
  _TableSpec('chat_sessions', [
    'id',
    'scope',
    'notebook_id',
    'grounding_mode',
    'title',
    'created_at',
    'updated_at',
  ]),
  _TableSpec('chat_messages', [
    'id',
    'session_id',
    'turn_id',
    'role',
    'content',
    'model_id',
    'tool_trace_json',
    'status',
    'error_code',
    'created_at',
  ]),
  _TableSpec('message_citations', [
    'id',
    'message_id',
    'source_id',
    'chunk_id',
    'quote_snippet',
    'order_index',
  ]),
  _TableSpec('studio_artifacts', [
    'id',
    'notebook_id',
    'type',
    'title',
    'payload_json',
    'media_path',
    'exported_path',
    'created_at',
  ]),
  _TableSpec('mcp_servers', [
    'id',
    'name',
    'endpoint_url',
    'transport',
    'is_enabled',
    'allowed_tools_json',
    'last_synced_at',
  ]),
  _TableSpec('exported_files', [
    'id',
    'notebook_id',
    'artifact_id',
    'file_name',
    'format',
    'external_uri',
    'size_bytes',
    'created_at',
  ]),
  _TableSpec('byok_profiles', [
    'id',
    'provider_id',
    'display_name',
    'base_url',
    'default_text_model',
    'default_vision_model',
    'default_image_model',
    'default_audio_model',
    'capabilities_json',
    'is_enabled',
  ]),
  _TableSpec('app_preferences', ['key', 'value']),
];

/// Exports/imports all user data as JSON. API keys live exclusively in
/// flutter_secure_storage and are never read or exported here.
class BackupService {
  BackupService(this._db);

  final AppDatabase _db;

  static const int backupVersion = 2;

  Future<String> exportJson() async {
    final data = <String, dynamic>{'version': backupVersion};
    for (final table in _backupTables) {
      final rows = await _db
          .customSelect(
            'SELECT ${table.columns.join(', ')} FROM ${table.name}',
          )
          .get();
      data[table.name] = rows.map((r) => r.data).toList();
    }
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<void> importJson(String raw) async {
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const BackupException('invalid_json');
    }
    if (decoded is! Map || decoded['version'] != backupVersion) {
      throw const BackupException('unsupported_backup');
    }
    for (final table in _backupTables) {
      if (decoded[table.name] is! List) {
        throw const BackupException('invalid_backup');
      }
    }

    await _db.transaction(() async {
      // Restore replaces existing local data so stale rows never survive or
      // desynchronise the FTS index.
      for (final table in const [
        'message_citations',
        'chat_messages',
        'chat_sessions',
        'source_chunks',
        'sources',
        'studio_artifacts',
        'mcp_servers',
        'exported_files',
        'notebooks',
        'byok_profiles',
        'app_preferences',
      ]) {
        await _db.customStatement('DELETE FROM $table');
      }
      for (final table in _backupTables) {
        final rows = decoded[table.name] as List;
        final columnList = table.columns.join(', ');
        final placeholders = List.filled(
          table.columns.length,
          '?',
        ).join(', ');
        final sql =
            'INSERT INTO ${table.name} ($columnList) VALUES ($placeholders)';
        for (final rawRow in rows) {
          if (rawRow is! Map) throw const BackupException('invalid_backup');
          final values = <Object?>[];
          for (final column in table.columns) {
            final value = rawRow[column];
            if (value != null &&
                value is! String &&
                value is! int &&
                value is! double &&
                value is! bool) {
              throw const BackupException('invalid_backup');
            }
            values.add(value is bool ? (value ? 1 : 0) : value);
          }
          await _db.customStatement(sql, values);
        }
      }
      // Rebuild FTS from the restored content to guarantee index consistency.
      await _db.customStatement(
        "INSERT INTO chunks_fts(chunks_fts) VALUES('rebuild')",
      );
    });
  }
}
