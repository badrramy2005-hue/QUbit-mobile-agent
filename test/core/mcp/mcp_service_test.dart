import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/database/app_database.dart';
import 'package:qubit_agent/core/error/app_failure.dart';
import 'package:qubit_agent/core/mcp/mcp_client.dart';
import 'package:qubit_agent/core/mcp/mcp_models.dart';
import 'package:qubit_agent/core/mcp/mcp_repository.dart';
import 'package:qubit_agent/core/mcp/mcp_service.dart';
import 'package:qubit_agent/core/security/secure_vault.dart';
import 'package:qubit_agent/features/notebooks/application/backup_service.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _MemoryVault extends SecureVault {
  final Map<String, String> values = {};

  @override
  Future<void> saveApiKey(String profileId, String apiKey) async {
    values['api.$profileId'] = apiKey;
  }

  @override
  Future<String?> readApiKey(String profileId) async =>
      values['api.$profileId'];

  @override
  Future<void> deleteApiKey(String profileId) async {
    values.remove('api.$profileId');
  }

  @override
  Future<void> saveMcpToken(String serverId, String token) async {
    values['mcp.$serverId'] = token;
  }

  @override
  Future<String?> readMcpToken(String serverId) async =>
      values['mcp.$serverId'];

  @override
  Future<void> deleteMcpToken(String serverId) async {
    values.remove('mcp.$serverId');
  }
}

ResponseBody _json(Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

const _toolsResult = {
  'tools': [
    {
      'name': 'search_notes',
      'description': 'Search notes',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'query': {'type': 'string'},
        },
        'required': ['query'],
      },
      'annotations': {'readOnlyHint': true},
    },
    {
      'name': 'delete_note',
      'description': 'Delete note',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'id': {'type': 'string'},
        },
        'required': ['id'],
      },
      'annotations': {'destructiveHint': true},
    },
  ],
};

void main() {
  late AppDatabase db;
  late _MemoryVault vault;
  late McpRepository repository;
  late bool serverReachable;
  late List<RequestOptions> requests;
  late McpService service;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    vault = _MemoryVault();
    repository = McpRepository(db);
    serverReachable = true;
    requests = [];
    final dio = Dio();
    dio.httpClientAdapter = _FakeAdapter((options) async {
      requests.add(options);
      if (!serverReachable) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: 'offline',
        );
      }
      final payload = options.data as Map<String, dynamic>;
      final method = payload['method'];
      final id = payload['id'];
      if (method == 'initialize') {
        return _json({
          'jsonrpc': '2.0',
          'id': id,
          'result': {
            'protocolVersion': '2025-03-26',
            'capabilities': {'tools': {}},
            'serverInfo': {'name': 'test', 'version': '1'},
          },
        });
      }
      if (method == 'notifications/initialized') {
        return ResponseBody.fromString('', 202);
      }
      if (method == 'tools/list') {
        return _json({'jsonrpc': '2.0', 'id': id, 'result': _toolsResult});
      }
      if (method == 'tools/call') {
        return _json({
          'jsonrpc': '2.0',
          'id': id,
          'result': {
            'content': [
              {'type': 'text', 'text': 'found 3 notes'},
            ],
          },
        });
      }
      return _json({
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': -32601, 'message': 'unknown method'},
      });
    });
    service = McpService(
      repository: repository,
      vault: vault,
      client: McpClient(dio: dio),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('stores tokens only in secure storage, never in SQLite or backups', () async {
    const token = 'mcp-secret-token-123';
    final saved = await service.saveServer(
      name: 'Notes server',
      endpointUrl: 'https://mcp.example.test/mcp',
      transport: McpTransport.http,
      isEnabled: true,
      token: token,
    );

    expect(vault.values['mcp.${saved.id}'], token);
    expect(await service.readToken(saved.id), token);
    expect(await service.hasToken(saved.id), isTrue);
    final rows = await db.customSelect('SELECT * FROM mcp_servers').get();
    expect(jsonEncode(rows.map((r) => r.data).toList()), isNot(contains(token)));
    final backup = await BackupService(db).exportJson();
    expect(backup, isNot(contains(token)));
    expect(backup, isNot(contains('mcp-secret')));
  });

  test('lists tools, toggles per-tool permissions and calls with schema validation', () async {
    const token = 'token-abc';
    final saved = await service.saveServer(
      name: 'Notes',
      endpointUrl: 'https://mcp.example.test/mcp',
      transport: McpTransport.http,
      isEnabled: true,
      token: token,
    );

    final tools = await service.syncTools(saved);
    expect(tools.map((t) => t.name), ['search_notes', 'delete_note']);
    expect(tools.first.requiresConfirmation, isFalse);
    expect(tools.last.requiresConfirmation, isTrue);

    for (final request in requests.where((r) => r.data is Map)) {
      final headers = request.headers;
      expect(headers['Authorization'], 'Bearer $token');
    }

    final synced = (await repository.getServer(saved.id))!;
    expect(synced.lastSyncedAt, isNotNull);
    expect(synced.allowedTools, ['delete_note', 'search_notes']);

    await service.toggleTool(saved.id, 'delete_note', false);
    final enabled = await service.loadEnabledTools();
    expect(enabled.map((e) => e.tool.name), ['search_notes']);

    await expectLater(
      service.callTool(
        serverId: saved.id,
        toolName: 'search_notes',
        arguments: <String, dynamic>{},
      ),
      throwsA(
        isA<McpFailure>().having((e) => e.code, 'code', 'mcp_invalid_args'),
      ),
    );

    final result = await service.callTool(
      serverId: saved.id,
      toolName: 'search_notes',
      arguments: {'query': 'cells'},
    );
    expect(result.text, 'found 3 notes');

    await expectLater(
      service.callTool(
        serverId: saved.id,
        toolName: 'delete_note',
        arguments: {'id': '1'},
      ),
      throwsA(
        isA<McpFailure>().having((e) => e.code, 'code', 'mcp_tool_failed'),
      ),
    );
  });

  test('unreachable server reports failure and recovers on the next sync', () async {
    const token = 'token-recovery';
    final saved = await service.saveServer(
      name: 'Notes',
      endpointUrl: 'https://mcp.example.test/mcp',
      transport: McpTransport.http,
      isEnabled: true,
      token: token,
    );

    serverReachable = false;
    await expectLater(
      service.syncTools(saved),
      throwsA(
        isA<McpFailure>()
            .having((e) => e.code, 'code', 'mcp_unreachable')
            .having((e) => e.toString(), 'message', isNot(contains(token))),
      ),
    );
    expect(service.lastSyncErrors[saved.id], 'mcp_unreachable');
    expect(await service.loadEnabledTools(), isEmpty);

    serverReachable = true;
    final tools = await service.syncTools(saved);
    expect(tools, hasLength(2));
    expect(service.lastSyncErrors.containsKey(saved.id), isFalse);
    expect(await service.loadEnabledTools(), hasLength(2));
  });

  test('deleteServer removes cached tools and the stored token', () async {
    final saved = await service.saveServer(
      name: 'Notes',
      endpointUrl: 'https://mcp.example.test/mcp',
      transport: McpTransport.http,
      isEnabled: true,
      token: 'token-delete',
    );
    await service.syncTools(saved);
    expect(service.cachedTools(saved.id), isNotNull);

    await service.deleteServer(saved.id);

    expect(service.cachedTools(saved.id), isNull);
    expect(await service.readToken(saved.id), isNull);
    expect(await repository.getServer(saved.id), isNull);
  });
}
