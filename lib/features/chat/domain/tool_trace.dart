import 'dart:convert';

enum ToolTraceStatus { running, completed, failed }

class ToolTraceEntry {
  const ToolTraceEntry({
    required this.id,
    required this.name,
    required this.status,
    this.summary,
    this.detail,
    this.actionKind,
    this.actionUri,
    this.durationMs,
    this.argumentsJson,
  });

  final String id;
  final String name;
  final ToolTraceStatus status;
  final String? summary;
  final String? detail;

  /// Optional direct action shown in the Tool Activity Pill, e.g. `openFile`.
  final String? actionKind;
  final String? actionUri;

  /// Elapsed time for this tool invocation.
  final int? durationMs;

  /// Raw tool-call payload, shown only when the JSON inspector is enabled.
  final String? argumentsJson;

  ToolTraceEntry copyWith({
    ToolTraceStatus? status,
    String? summary,
    String? detail,
    String? actionKind,
    String? actionUri,
    int? durationMs,
    String? argumentsJson,
  }) {
    return ToolTraceEntry(
      id: id,
      name: name,
      status: status ?? this.status,
      summary: summary ?? this.summary,
      detail: detail ?? this.detail,
      actionKind: actionKind ?? this.actionKind,
      actionUri: actionUri ?? this.actionUri,
      durationMs: durationMs ?? this.durationMs,
      argumentsJson: argumentsJson ?? this.argumentsJson,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'status': status.name,
    if (summary != null) 'summary': summary,
    if (detail != null) 'detail': detail,
    if (actionKind != null) 'actionKind': actionKind,
    if (actionUri != null) 'actionUri': actionUri,
    if (durationMs != null) 'durationMs': durationMs,
    if (argumentsJson != null) 'argumentsJson': argumentsJson,
  };

  factory ToolTraceEntry.fromJson(Map<String, dynamic> json) {
    final statusRaw = json['status'];
    return ToolTraceEntry(
      id: json['id'] is String ? json['id'] as String : '',
      name: json['name'] is String ? json['name'] as String : 'tool',
      status: switch (statusRaw) {
        'completed' => ToolTraceStatus.completed,
        'failed' => ToolTraceStatus.failed,
        _ => ToolTraceStatus.running,
      },
      summary: json['summary'] is String ? json['summary'] as String : null,
      detail: json['detail'] is String ? json['detail'] as String : null,
      actionKind: json['actionKind'] is String
          ? json['actionKind'] as String
          : null,
      actionUri: json['actionUri'] is String
          ? json['actionUri'] as String
          : null,
      durationMs: (json['durationMs'] as num?)?.toInt(),
      argumentsJson: json['argumentsJson'] is String
          ? json['argumentsJson'] as String
          : null,
    );
  }
}

List<ToolTraceEntry> decodeToolTrace(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    final entries = <ToolTraceEntry>[];
    for (final item in decoded) {
      if (item is Map) {
        entries.add(ToolTraceEntry.fromJson(Map<String, dynamic>.from(item)));
      }
    }
    return entries;
  } on FormatException {
    return const [];
  }
}

String encodeToolTrace(List<ToolTraceEntry> entries) {
  return jsonEncode(entries.map((e) => e.toJson()).toList());
}
