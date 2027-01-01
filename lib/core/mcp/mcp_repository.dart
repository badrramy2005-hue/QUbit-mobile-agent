import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../utils/ids.dart';
import 'mcp_models.dart';

class McpRepository {
  McpRepository(this._db);

  final AppDatabase _db;

  McpServerEntity _map(McpServer row) {
    return McpServerEntity(
      id: row.id,
      name: row.name,
      endpointUrl: row.endpointUrl,
      transport: parseMcpTransport(row.transport),
      isEnabled: row.isEnabled != 0,
      allowedTools: row.allowedToolsJson == null
          ? null
          : decodeAllowedTools(row.allowedToolsJson),
      lastSyncedAt: row.lastSyncedAt,
    );
  }

  Stream<List<McpServerEntity>> watchServers() {
    return _db
        .select(_db.mcpServers)
        .watch()
        .map((rows) => rows.map(_map).toList());
  }

  Future<List<McpServerEntity>> getServers() async {
    final rows = await _db.select(_db.mcpServers).get();
    return rows.map(_map).toList();
  }

  Future<McpServerEntity?> getServer(String id) async {
    final row = await (_db.select(_db.mcpServers)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _map(row);
  }

  Future<McpServerEntity> upsertServer({
    String? id,
    required String name,
    required String endpointUrl,
    required McpTransport transport,
    required bool isEnabled,
  }) async {
    final serverId = id ?? newId();
    final existing = id == null ? null : await getServer(id);
    await _db
        .into(_db.mcpServers)
        .insertOnConflictUpdate(
          McpServersCompanion(
            id: Value(serverId),
            name: Value(name.trim()),
            endpointUrl: Value(endpointUrl.trim()),
            transport: Value(transport == McpTransport.sse ? 'sse' : 'http'),
            isEnabled: Value(isEnabled ? 1 : 0),
            allowedToolsJson: Value(existing?.allowedTools == null
                ? null
                : encodeAllowedTools(existing!.allowedTools!)),
            lastSyncedAt: Value(existing?.lastSyncedAt),
          ),
        );
    return (await getServer(serverId))!;
  }

  Future<void> setEnabled(String id, bool enabled) async {
    await (_db.update(_db.mcpServers)..where((t) => t.id.equals(id))).write(
      McpServersCompanion(isEnabled: Value(enabled ? 1 : 0)),
    );
  }

  Future<void> setAllowedTools(String id, List<String> toolNames) async {
    await (_db.update(_db.mcpServers)..where((t) => t.id.equals(id))).write(
      McpServersCompanion(
        allowedToolsJson: Value(encodeAllowedTools(toolNames)),
      ),
    );
  }

  Future<void> setLastSynced(String id, int timestamp) async {
    await (_db.update(_db.mcpServers)..where((t) => t.id.equals(id))).write(
      McpServersCompanion(lastSyncedAt: Value(timestamp)),
    );
  }

  Future<void> deleteServer(String id) async {
    await (_db.delete(_db.mcpServers)..where((t) => t.id.equals(id))).go();
  }
}
