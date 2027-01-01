import 'dart:convert';

enum McpTransport { http, sse }

McpTransport parseMcpTransport(String? value) {
  return value == 'sse' ? McpTransport.sse : McpTransport.http;
}

class McpServerEntity {
  const McpServerEntity({
    required this.id,
    required this.name,
    required this.endpointUrl,
    required this.transport,
    required this.isEnabled,
    this.allowedTools,
    this.lastSyncedAt,
  });

  final String id;
  final String name;
  final String endpointUrl;
  final McpTransport transport;
  final bool isEnabled;

  /// When null the server has never been synced. Otherwise it stores the names
  /// of tools the user has allowed this server to expose.
  final List<String>? allowedTools;
  final int? lastSyncedAt;

  bool isToolAllowed(String toolName) {
    final allowed = allowedTools;
    if (allowed == null) return false;
    return allowed.contains(toolName);
  }

  McpServerEntity copyWith({
    String? name,
    String? endpointUrl,
    McpTransport? transport,
    bool? isEnabled,
    List<String>? allowedTools,
    int? lastSyncedAt,
    bool clearAllowedTools = false,
  }) {
    return McpServerEntity(
      id: id,
      name: name ?? this.name,
      endpointUrl: endpointUrl ?? this.endpointUrl,
      transport: transport ?? this.transport,
      isEnabled: isEnabled ?? this.isEnabled,
      allowedTools: clearAllowedTools
          ? null
          : (allowedTools ?? this.allowedTools),
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }
}

class McpTool {
  const McpTool({
    required this.name,
    required this.description,
    required this.inputSchema,
    required this.annotations,
  });

  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;
  final Map<String, dynamic> annotations;

  /// Conservative classification used by the confirmation gate: anything that
  /// is not explicitly read-only and looks like it may change external state
  /// requires explicit user confirmation.
  bool get requiresConfirmation {
    final destructive = annotations['destructiveHint'];
    if (destructive == true) return true;
    final readOnly = annotations['readOnlyHint'];
    if (readOnly == true) return false;
    if (readOnly == false) return true;
    final lower = name.toLowerCase();
    final readPrefix = RegExp(
      r'^(get|list|search|read|fetch|query|find|describe|inspect|lookup|show|view|count|status|health|ping|echo|resolve|calculate|convert|translate|summarize)',
    );
    return !readPrefix.hasMatch(lower);
  }
}

class McpToolResult {
  const McpToolResult({
    required this.text,
    this.structured,
    this.isError = false,
  });

  final String text;
  final Object? structured;
  final bool isError;
}

List<String> decodeAllowedTools(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
  } on FormatException {
    return const [];
  }
}

String encodeAllowedTools(Iterable<String> names) {
  return jsonEncode(names.toSet().toList()..sort());
}
