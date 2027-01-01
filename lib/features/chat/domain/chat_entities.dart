import 'tool_trace.dart';

class CitationDetails {
  const CitationDetails({
    required this.sourceTitle,
    required this.locatorLabel,
    required this.quoteSnippet,
  });

  final String sourceTitle;
  final String locatorLabel;
  final String quoteSnippet;
}

class CitationEntity {
  const CitationEntity({
    required this.id,
    required this.messageId,
    required this.sourceId,
    required this.chunkId,
    required this.quoteSnippet,
    required this.orderIndex,
  });

  final String id;
  final String messageId;
  final String sourceId;
  final String chunkId;
  final String quoteSnippet;
  final int orderIndex;
}

class ChatMessageEntity {
  const ChatMessageEntity({
    required this.id,
    required this.sessionId,
    this.turnId,
    required this.role,
    required this.content,
    this.modelId,
    this.toolTrace = const [],
    required this.status,
    this.errorCode,
    required this.createdAt,
    this.citations = const [],
  });

  final String id;
  final String sessionId;
  final String? turnId;
  final String role;
  final String content;
  final String? modelId;
  final List<ToolTraceEntry> toolTrace;
  final String status;
  final String? errorCode;
  final int createdAt;
  final List<CitationEntity> citations;
}

class ChatSessionEntity {
  const ChatSessionEntity({
    required this.id,
    required this.scope,
    this.notebookId,
    required this.groundingMode,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String scope;
  final String? notebookId;
  final String groundingMode;
  final String title;
  final int createdAt;
  final int updatedAt;
}
