import '../error/app_failure.dart';
import '../security/secure_vault.dart';
import 'json_schema_validator.dart';
import 'mcp_client.dart';
import 'mcp_models.dart';
import 'mcp_repository.dart';

class EnabledMcpTool {
  const EnabledMcpTool({required this.server, required this.tool});

  final McpServerEntity server;
  final McpTool tool;
}

class McpService {
  McpService({
    required this.repository,
    required this.vault,
    required this.client,
  });

  final McpRepository repository;
  final SecureVault vault;
  final McpClient client;

  final Map<String, List<McpTool>> _catalog = {};
  final Map<String, String> _lastSyncErrors = {};

  Map<String, String> get lastSyncErrors => Map.unmodifiable(_lastSyncErrors);

  List<McpTool>? cachedTools(String serverId) => _catalog[serverId];

  Future<String?> readToken(String serverId) => vault.readMcpToken(serverId);

  Future<bool> hasToken(String serverId) async {
    final token = await vault.readMcpToken(serverId);
    return token != null && token.trim().isNotEmpty;
  }

  Future<void> saveToken(String serverId, String token) {
    return vault.saveMcpToken(serverId, token.trim());
  }

  Future<void> clearToken(String serverId) {
    return vault.deleteMcpToken(serverId);
  }

  Future<McpServerEntity> saveServer({
    String? id,
    required String name,
    required String endpointUrl,
    required McpTransport transport,
    required bool isEnabled,
    String? token,
    bool clearToken = false,
  }) async {
    final saved = await repository.upsertServer(
      id: id,
      name: name,
      endpointUrl: endpointUrl,
      transport: transport,
      isEnabled: isEnabled,
    );
    if (clearToken) {
      await vault.deleteMcpToken(saved.id);
    } else if (token != null && token.trim().isNotEmpty) {
      await vault.saveMcpToken(saved.id, token.trim());
    }
    if (id == null || !isEnabled) {
      _catalog.remove(saved.id);
    }
    return saved;
  }

  Future<void> deleteServer(String serverId) async {
    _catalog.remove(serverId);
    _lastSyncErrors.remove(serverId);
    await repository.deleteServer(serverId);
    await vault.deleteMcpToken(serverId);
  }

  Future<void> toggleTool(String serverId, String toolName, bool enabled) async {
    final server = await repository.getServer(serverId);
    if (server == null) return;
    final allowed = {...?server.allowedTools};
    if (enabled) {
      allowed.add(toolName);
    } else {
      allowed.remove(toolName);
    }
    await repository.setAllowedTools(serverId, allowed.toList());
  }

  /// Calls `tools/list`, updates `allowed_tools_json` and `last_synced_at`.
  /// Existing per-tool choices are preserved; newly discovered tools default
  /// to disabled when the server was synced before.
  Future<List<McpTool>> syncTools(McpServerEntity server) async {
    final token = await vault.readMcpToken(server.id);
    try {
      final tools = await client.listTools(
        endpointUrl: server.endpointUrl,
        transport: server.transport,
        token: token,
      );
      _catalog[server.id] = tools;
      _lastSyncErrors.remove(server.id);
      final discovered = tools.map((t) => t.name).toSet();
      final previous = server.allowedTools;
      final allowed = previous == null
          ? discovered.toList()
          : previous.where(discovered.contains).toList();
      await repository.setAllowedTools(server.id, allowed);
      await repository.setLastSynced(
        server.id,
        DateTime.now().millisecondsSinceEpoch,
      );
      return tools;
    } on AppFailure catch (e) {
      _lastSyncErrors[server.id] = e.code;
      throw McpFailure(e.code);
    } catch (_) {
      _lastSyncErrors[server.id] = 'mcp_unreachable';
      throw const McpFailure('mcp_unreachable');
    }
  }

  Future<List<EnabledMcpTool>> loadEnabledTools({
    bool refresh = false,
  }) async {
    final servers = await repository.getServers();
    final result = <EnabledMcpTool>[];
    for (final server in servers) {
      if (!server.isEnabled) continue;
      List<McpTool>? tools =
          refresh ? null : _catalog[server.id];
      if (tools == null) {
        try {
          tools = await syncTools(server);
        } on AppFailure {
          continue;
        }
      }
      final freshServer = await repository.getServer(server.id) ?? server;
      for (final tool in tools) {
        if (freshServer.isToolAllowed(tool.name)) {
          result.add(EnabledMcpTool(server: freshServer, tool: tool));
        }
      }
    }
    return result;
  }

  Future<McpToolResult> callTool({
    required String serverId,
    required String toolName,
    required Map<String, dynamic> arguments,
  }) async {
    final server = await repository.getServer(serverId);
    if (server == null || !server.isEnabled) {
      throw const McpFailure('mcp_unreachable');
    }
    if (!server.isToolAllowed(toolName)) {
      throw const McpFailure('mcp_tool_failed');
    }
    List<McpTool>? tools = _catalog[serverId];
    if (tools == null) {
      try {
        tools = await syncTools(server);
      } on AppFailure {
        rethrow;
      }
    }
    final tool = tools.where((t) => t.name == toolName).firstOrNull;
    if (tool == null) {
      throw const McpFailure('mcp_tool_failed');
    }
    final errors = validateJsonSchema(tool.inputSchema, arguments);
    if (errors.isNotEmpty) {
      throw McpFailure('mcp_invalid_args', errors.join('; '));
    }
    final token = await vault.readMcpToken(serverId);
    try {
      final result = await client.callTool(
        endpointUrl: server.endpointUrl,
        transport: server.transport,
        token: token,
        name: toolName,
        arguments: arguments,
      );
      if (result.isError) {
        throw McpFailure('mcp_tool_failed', result.text);
      }
      return result;
    } on AppFailure {
      rethrow;
    } catch (e) {
      throw McpFailure('mcp_tool_failed', e.toString());
    }
  }
}
