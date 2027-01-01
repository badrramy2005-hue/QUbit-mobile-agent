import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../error/app_failure.dart';
import 'mcp_models.dart';

/// JSON-RPC 2.0 client for remote MCP servers over Streamable/plain HTTP or the
/// legacy HTTP+SSE transport. Auth tokens are only placed in headers and are
/// never logged or included in error messages.
class McpClient {
  McpClient({
    Dio? dio,
    this.requestTimeout = const Duration(seconds: 30),
    this.sseConnectTimeout = const Duration(seconds: 20),
  }) : _dio = dio ?? Dio();

  final Dio _dio;
  final Duration requestTimeout;
  final Duration sseConnectTimeout;
  int _nextId = 1;

  Future<List<McpTool>> listTools({
    required String endpointUrl,
    required McpTransport transport,
    String? token,
  }) async {
    final ops = _McpSessionOps(
      endpointUrl: endpointUrl,
      transport: transport,
      token: token,
    );
    try {
      if (transport == McpTransport.sse) {
        return await _runSse(ops, () => _listToolsInner(ops));
      }
      return await _listToolsInner(ops);
    } on AppFailure {
      rethrow;
    } catch (_) {
      throw const McpFailure('mcp_unreachable');
    }
  }

  Future<McpToolResult> callTool({
    required String endpointUrl,
    required McpTransport transport,
    String? token,
    required String name,
    required Map<String, dynamic> arguments,
  }) async {
    final ops = _McpSessionOps(
      endpointUrl: endpointUrl,
      transport: transport,
      token: token,
    );
    try {
      if (transport == McpTransport.sse) {
        return await _runSse(
          ops,
          () => _callToolInner(ops, name: name, arguments: arguments),
        );
      }
      return await _callToolInner(ops, name: name, arguments: arguments);
    } on AppFailure {
      rethrow;
    } catch (_) {
      throw const McpFailure('mcp_unreachable');
    }
  }

  Future<List<McpTool>> _listToolsInner(_McpSessionOps ops) async {
    await _initialize(ops);
    final tools = <McpTool>[];
    String? cursor;
    for (var page = 0; page < 10; page++) {
      final result = await _request(
        ops,
        method: 'tools/list',
        params: {'cursor': ?cursor},
      );
      final map = result is Map ? Map<String, dynamic>.from(result) : null;
      final rawTools = map?['tools'];
      if (rawTools is List) {
        for (final raw in rawTools) {
          if (raw is! Map) continue;
          final tool = _parseTool(Map<String, dynamic>.from(raw));
          if (tool != null) tools.add(tool);
        }
      }
      final next = map?['nextCursor'];
      if (next is! String || next.isEmpty) break;
      cursor = next;
    }
    return tools;
  }

  Future<McpToolResult> _callToolInner(
    _McpSessionOps ops, {
    required String name,
    required Map<String, dynamic> arguments,
  }) async {
    await _initialize(ops);
    final result = await _request(
      ops,
      method: 'tools/call',
      params: {'name': name, 'arguments': arguments},
    );
    final map = result is Map ? Map<String, dynamic>.from(result) : null;
    if (map == null) throw const McpFailure('mcp_tool_failed');
    final isError = map['isError'] == true;
    final buffer = StringBuffer();
    final content = map['content'];
    Object? structured;
    if (content is List) {
      for (final item in content) {
        if (item is! Map) continue;
        final type = item['type'];
        if (type == 'text' && item['text'] is String) {
          if (buffer.isNotEmpty) buffer.writeln();
          buffer.write(item['text']);
        } else if (type == 'json' && item['json'] != null) {
          structured = item['json'];
        } else if (type == 'resource' && item['resource'] is Map) {
          final resource = item['resource'] as Map;
          final text = resource['text'];
          if (text is String && text.isNotEmpty) {
            if (buffer.isNotEmpty) buffer.writeln();
            buffer.write(text);
          }
        }
      }
    }
    if (map['structuredContent'] != null) structured = map['structuredContent'];
    if (structured != null && buffer.isEmpty) {
      buffer.write(jsonEncode(structured));
    }
    if (isError) {
      return McpToolResult(
        text: buffer.toString().trim(),
        structured: structured,
        isError: true,
      );
    }
    return McpToolResult(
      text: buffer.toString().trim(),
      structured: structured,
    );
  }

  Future<void> _initialize(_McpSessionOps ops) async {
    if (ops.initialized) return;
    final result = await _request(
      ops,
      method: 'initialize',
      params: {
        'protocolVersion': '2025-03-26',
        'capabilities': <String, dynamic>{},
        'clientInfo': {'name': 'Qubit-agent', 'version': '2.0.0'},
      },
      captureSessionId: true,
    );
    if (result is! Map) {
      throw const McpFailure('mcp_unreachable');
    }
    ops.initialized = true;
    // Notify the server; notification failures are non-fatal for stateless
    // servers that do not implement it.
    try {
      await _notify(ops, 'notifications/initialized');
    } catch (_) {
      // Ignore notification errors; tool discovery still proceeds.
    }
  }

  McpTool? _parseTool(Map<String, dynamic> raw) {
    final name = raw['name'];
    if (name is! String || name.trim().isEmpty) return null;
    final description = raw['description'];
    final inputSchema = raw['inputSchema'];
    final annotations = raw['annotations'];
    return McpTool(
      name: name.trim(),
      description: description is String ? description.trim() : '',
      inputSchema: inputSchema is Map
          ? Map<String, dynamic>.from(inputSchema)
          : const {'type': 'object', 'properties': <String, dynamic>{}},
      annotations: annotations is Map
          ? Map<String, dynamic>.from(annotations)
          : const {},
    );
  }

  Future<Object?> _request(
    _McpSessionOps ops, {
    required String method,
    Map<String, dynamic>? params,
    bool captureSessionId = false,
  }) async {
    final id = _nextId++;
    final payload = <String, dynamic>{
      'jsonrpc': '2.0',
      'id': id,
      'method': method,
      'params': ?params,
    };
    if (ops.transport == McpTransport.sse) {
      final completer = Completer<Map<String, dynamic>>();
      ops.pending[id] = completer;
      unawaited(_ssePost(ops, payload));
      final response = await completer.future.timeout(
        requestTimeout,
        onTimeout: () {
          ops.pending.remove(id);
          throw const McpFailure('mcp_unreachable');
        },
      );
      return _unwrap(response, id);
    }
    Map<String, dynamic> response;
    try {
      final res = await _dio.post<dynamic>(
        ops.endpointUrl,
        options: Options(
          headers: ops.headers(accept: 'application/json, text/event-stream'),
          responseType: ResponseType.plain,
          sendTimeout: requestTimeout,
          receiveTimeout: requestTimeout,
        ),
        data: payload,
      );
      if (captureSessionId) {
        final session = res.headers.value('mcp-session-id');
        if (session != null && session.trim().isNotEmpty) {
          ops.sessionId = session.trim();
        }
      }
      response = _decodeRpcResponse(res.data, id);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
    return _unwrap(response, id);
  }

  Future<void> _notify(_McpSessionOps ops, String method) async {
    final payload = <String, dynamic>{
      'jsonrpc': '2.0',
      'method': method,
    };
    if (ops.transport == McpTransport.sse) {
      await _ssePost(ops, payload);
      return;
    }
    try {
      await _dio.post<dynamic>(
        ops.endpointUrl,
        options: Options(
          headers: ops.headers(accept: 'application/json, text/event-stream'),
          responseType: ResponseType.plain,
          sendTimeout: requestTimeout,
          receiveTimeout: requestTimeout,
        ),
        data: payload,
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Map<String, dynamic> _decodeRpcResponse(dynamic data, int id) {
    if (data == null) throw const McpFailure('mcp_unreachable');
    final text = data is String ? data : jsonEncode(data);
    if (text.trimLeft().startsWith('event:') ||
        text.contains('\ndata:') ||
        text.trimLeft().startsWith('data:')) {
      final events = _parseSseText(text);
      for (final event in events.reversed) {
        final decoded = _tryDecode(event);
        if (decoded != null && decoded['id'] == id) return decoded;
      }
      final last = events.isEmpty ? null : _tryDecode(events.last);
      if (last != null) return last;
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } on FormatException {
      // Handled below.
    }
    throw const McpFailure('mcp_unreachable');
  }

  Object? _unwrap(Map<String, dynamic> response, int id) {
    final error = response['error'];
    if (error != null) {
      final message = error is Map && error['message'] is String
          ? error['message'] as String
          : '';
      final code = _classifyRpcError(message);
      throw McpFailure(code, message.isEmpty ? null : message);
    }
    return response['result'];
  }

  String _classifyRpcError(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('argument') ||
        lower.contains('schema') ||
        lower.contains('invalid param') ||
        lower.contains('validation')) {
      return 'mcp_invalid_args';
    }
    return 'mcp_tool_failed';
  }

  AppFailure _mapDioError(DioException e) {
    if (CancelToken.isCancel(e)) return const CancelledFailure();
    final status = e.response?.statusCode;
    if (status == 401 || status == 403) {
      return const McpFailure('mcp_unreachable');
    }
    return const McpFailure('mcp_unreachable');
  }

  Future<T> _runSse<T>(_McpSessionOps ops, Future<T> Function() action) async {
    final connect = Completer<void>();
    final streamDone = Completer<void>();
    CancelToken? cancelToken;
    StreamSubscription<String>? lineSub;
    try {
      cancelToken = CancelToken();
      final response = await _dio.get<ResponseBody>(
        ops.endpointUrl,
        options: Options(
          headers: ops.headers(accept: 'text/event-stream'),
          responseType: ResponseType.stream,
          receiveTimeout: Duration.zero,
          sendTimeout: sseConnectTimeout,
        ),
        cancelToken: cancelToken,
      );
      final body = response.data;
      if (body == null) throw const McpFailure('mcp_unreachable');
      String? eventName;
      final dataLines = <String>[];
      void dispatch() {
        if (dataLines.isEmpty) {
          eventName = null;
          return;
        }
        final data = dataLines.join('\n');
        final event = eventName ?? 'message';
        eventName = null;
        dataLines.clear();
        if (event == 'endpoint') {
          final resolved = Uri.parse(
            ops.endpointUrl,
          ).resolve(data.trim()).toString();
          ops.sseMessageUrl = resolved;
          if (!connect.isCompleted) connect.complete();
          return;
        }
        if (event == 'message' || event == '') {
          final decoded = _tryDecode(data);
          if (decoded != null) {
            final id = decoded['id'];
            if (id is int) {
              final pending = ops.pending.remove(id);
              if (pending != null && !pending.isCompleted) {
                pending.complete(decoded);
              }
            }
          }
        }
      }

      lineSub = utf8.decoder
          .bind(body.stream)
          .transform(const LineSplitter())
          .listen(
            (line) {
              if (line.isEmpty) {
                dispatch();
              } else if (line.startsWith('event:')) {
                eventName = line.substring(6).trim();
              } else if (line.startsWith('data:')) {
                dataLines.add(line.substring(5).trimLeft());
              } else if (line.startsWith(':')) {
                // Heartbeat comment.
              }
              // Some servers stream the endpoint event and keep the socket
              // open; dispatch immediately for endpoint guidance if no blank
              // line arrived yet.
              if (eventName == 'endpoint' &&
                  dataLines.isNotEmpty &&
                  !connect.isCompleted) {
                final candidate = dataLines.join('\n').trim();
                if (candidate.startsWith('/') || candidate.startsWith('http')) {
                  dispatch();
                }
              }
            },
            onError: (_) {
              if (!connect.isCompleted) {
                connect.completeError(const McpFailure('mcp_unreachable'));
              }
              if (!streamDone.isCompleted) streamDone.complete();
            },
            onDone: () {
              if (!connect.isCompleted) {
                connect.completeError(const McpFailure('mcp_unreachable'));
              }
              if (!streamDone.isCompleted) streamDone.complete();
            },
            cancelOnError: false,
          );
      await connect.future.timeout(
        sseConnectTimeout,
        onTimeout: () => throw const McpFailure('mcp_unreachable'),
      );
      return await action();
    } on AppFailure {
      rethrow;
    } on TimeoutException {
      throw const McpFailure('mcp_unreachable');
    } on DioException catch (e) {
      throw _mapDioError(e);
    } catch (_) {
      throw const McpFailure('mcp_unreachable');
    } finally {
      await lineSub?.cancel();
      cancelToken?.cancel();
      if (!connect.isCompleted) connect.complete();
      if (!streamDone.isCompleted) streamDone.complete();
    }
  }

  Future<void> _ssePost(_McpSessionOps ops, Map<String, dynamic> payload) async {
    final url = ops.sseMessageUrl;
    if (url == null) throw const McpFailure('mcp_unreachable');
    try {
      final res = await _dio.post<dynamic>(
        url,
        options: Options(
          headers: ops.headers(accept: 'application/json, text/event-stream'),
          responseType: ResponseType.plain,
          sendTimeout: requestTimeout,
          receiveTimeout: requestTimeout,
        ),
        data: payload,
      );
      // Legacy SSE servers normally return 202 Accepted with no body and push
      // the JSON-RPC response over the event stream. Some servers reply
      // directly with JSON; handle that as well.
      final data = res.data;
      if (data is String && data.trim().isNotEmpty) {
        final decoded = _tryDecode(data);
        final id = decoded?['id'];
        if (id is int && decoded != null) {
          if (!payload.containsKey('id') || id == payload['id']) {
            final pending = ops.pending.remove(id);
            if (pending != null && !pending.isCompleted) {
              pending.complete(decoded);
            }
          }
        }
      }
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  List<String> _parseSseText(String text) {
    final events = <String>[];
    final data = <String>[];
    void flush() {
      if (data.isNotEmpty) {
        events.add(data.join('\n'));
        data.clear();
      }
    }

    for (final line in const LineSplitter().convert(text)) {
      if (line.isEmpty) {
        flush();
      } else if (line.startsWith('data:')) {
        data.add(line.substring(5).trimLeft());
      }
    }
    flush();
    return events;
  }

  Map<String, dynamic>? _tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } on FormatException {
      return null;
    }
    return null;
  }
}

class _McpSessionOps {
  _McpSessionOps({
    required this.endpointUrl,
    required this.transport,
    required this.token,
  });

  final String endpointUrl;
  final McpTransport transport;
  final String? token;
  bool initialized = false;
  String? sessionId;
  String? sseMessageUrl;
  final Map<int, Completer<Map<String, dynamic>>> pending = {};

  Map<String, String> headers({required String accept}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': accept,
    };
    final trimmed = token?.trim() ?? '';
    if (trimmed.isNotEmpty) {
      headers['Authorization'] = 'Bearer $trimmed';
    }
    if (sessionId != null) {
      headers['Mcp-Session-Id'] = sessionId!;
    }
    if (initialized) {
      headers['MCP-Protocol-Version'] = '2025-03-26';
    }
    return headers;
  }
}
