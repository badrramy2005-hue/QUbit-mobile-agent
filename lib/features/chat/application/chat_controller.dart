import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../core/capabilities/capability_gate.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/export/export_paths.dart';
import '../../../core/export/pdf_builder.dart';
import '../../../core/mcp/mcp_models.dart';
import '../../../core/mcp/mcp_service.dart';
import '../../../core/utils/ids.dart';
import '../../../core/utils/json_extract.dart';
import '../../assistant/domain/assistant_prompts.dart';
import '../../assistant/domain/intent_router.dart';
import '../../byok/domain/byok_profile.dart';
import '../data/chat_repository.dart';
import '../domain/chat_entities.dart';
import '../domain/grounded_prompt.dart';
import '../domain/tool_trace.dart';

class ChatState {
  const ChatState({
    this.scope = 'general',
    this.notebookId,
    this.sessionId,
    this.groundingMode = 'free',
    this.messages = const [],
    this.streamingMessageId,
    this.isStreaming = false,
  });

  final String scope;
  final String? notebookId;
  final String? sessionId;
  final String groundingMode;
  final List<ChatMessageEntity> messages;
  final String? streamingMessageId;
  final bool isStreaming;

  bool get isNotebook => notebookId != null;

  ChatState copyWith({
    String? scope,
    String? notebookId,
    String? sessionId,
    String? groundingMode,
    List<ChatMessageEntity>? messages,
    String? streamingMessageId,
    bool? isStreaming,
    bool clearStreamingMessage = false,
    bool clearNotebook = false,
  }) {
    return ChatState(
      scope: scope ?? this.scope,
      notebookId: clearNotebook ? null : (notebookId ?? this.notebookId),
      sessionId: sessionId ?? this.sessionId,
      groundingMode: groundingMode ?? this.groundingMode,
      messages: messages ?? this.messages,
      streamingMessageId: clearStreamingMessage
          ? null
          : (streamingMessageId ?? this.streamingMessageId),
      isStreaming: isStreaming ?? this.isStreaming,
    );
  }
}

/// Token stream lives outside [ChatState] so only the leaf streaming widget
/// rebuilds per token.
class StreamingTextController extends Notifier<String> {
  @override
  String build() => '';

  void set(String text) => state = text;

  void clear() => state = '';
}

final streamingTextProvider =
    NotifierProvider<StreamingTextController, String>(
      StreamingTextController.new,
    );

typedef ToolConfirmationHandler =
    Future<bool> Function(McpTool tool, Map<String, dynamic> arguments);

class ChatController extends AsyncNotifier<ChatState> {
  CancelToken? _cancelToken;
  int _openEpoch = 0;
  ToolConfirmationHandler? _confirmationHandler;

  void setToolConfirmationHandler(ToolConfirmationHandler? handler) {
    _confirmationHandler = handler;
  }

  @override
  FutureOr<ChatState> build() => const ChatState();

  Future<void> open(String notebookId) async {
    final epoch = ++_openEpoch;
    _cancelToken?.cancel();
    state = const AsyncLoading();
    try {
      final repo = ref.read(chatRepositoryProvider);
      final sessionId = await repo.getOrCreateSession(notebookId);
      final session = await repo.getSession(sessionId);
      final messages = await repo.loadMessages(sessionId);
      if (epoch != _openEpoch) return;
      state = AsyncData(
        ChatState(
          scope: 'notebook',
          notebookId: notebookId,
          sessionId: sessionId,
          groundingMode: session?.groundingMode ?? 'sources_only',
          messages: messages,
        ),
      );
    } catch (e, st) {
      if (epoch != _openEpoch) return;
      state = AsyncError(e, st);
    }
  }

  Future<void> ensureGeneral() async {
    final current = state.asData?.value;
    if (current != null &&
        current.scope == 'general' &&
        current.sessionId != null) {
      return;
    }
    await openGeneral();
  }

  Future<void> openGeneral({String? sessionId}) async {
    final epoch = ++_openEpoch;
    _cancelToken?.cancel();
    state = const AsyncLoading();
    try {
      final repo = ref.read(chatRepositoryProvider);
      String? id = sessionId;
      if (id == null) {
        final latest = await repo.getLatestGeneralSession();
        id = latest?.id ?? await repo.createGeneralSession();
      }
      final messages = await repo.loadMessages(id);
      if (epoch != _openEpoch) return;
      state = AsyncData(
        ChatState(
          scope: 'general',
          sessionId: id,
          groundingMode: 'free',
          messages: messages,
        ),
      );
    } catch (e, st) {
      if (epoch != _openEpoch) return;
      state = AsyncError(e, st);
    }
  }

  Future<void> newGeneralSession() async {
    final epoch = ++_openEpoch;
    _cancelToken?.cancel();
    final repo = ref.read(chatRepositoryProvider);
    final id = await repo.createGeneralSession();
    if (epoch != _openEpoch) return;
    state = AsyncData(
      ChatState(scope: 'general', sessionId: id, groundingMode: 'free'),
    );
  }

  Future<void> setGroundingMode(String mode) async {
    final current = state.asData?.value;
    final sessionId = current?.sessionId;
    if (current == null ||
        sessionId == null ||
        current.notebookId == null ||
        current.isStreaming) {
      return;
    }
    if (current.groundingMode == mode) return;
    await ref.read(chatRepositoryProvider).setGroundingMode(sessionId, mode);
    final latest = state.asData?.value;
    if (latest != null && latest.sessionId == sessionId) {
      state = AsyncData(latest.copyWith(groundingMode: mode));
    }
  }

  Future<void> send(String question) async {
    final current = state.asData?.value;
    final sessionId = current?.sessionId;
    final trimmed = question.trim();
    if (current == null ||
        sessionId == null ||
        current.isStreaming ||
        trimmed.isEmpty) {
      return;
    }
    final repo = ref.read(chatRepositoryProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    final turnId = newId();
    final userMsg = ChatMessageEntity(
      id: newId(),
      sessionId: sessionId,
      turnId: turnId,
      role: 'user',
      content: trimmed,
      status: 'complete',
      createdAt: now,
    );
    final assistantId = newId();
    final assistantMsg = ChatMessageEntity(
      id: assistantId,
      sessionId: sessionId,
      turnId: turnId,
      role: 'assistant',
      content: '',
      status: 'streaming',
      createdAt: now + 1,
    );
    await repo.insertMessage(
      id: userMsg.id,
      sessionId: sessionId,
      turnId: turnId,
      role: 'user',
      content: trimmed,
      status: 'complete',
      createdAt: now,
    );
    if (current.scope == 'general' && current.messages.isEmpty) {
      final title = trimmed.length > 48
          ? '${trimmed.substring(0, 48).trim()}…'
          : trimmed;
      await repo.renameSession(sessionId, title);
    }
    await repo.insertMessage(
      id: assistantId,
      sessionId: sessionId,
      turnId: turnId,
      role: 'assistant',
      content: '',
      status: 'streaming',
      createdAt: now + 1,
    );
    state = AsyncData(
      current.copyWith(
        messages: [...current.messages, userMsg, assistantMsg],
        streamingMessageId: assistantId,
        isStreaming: true,
      ),
    );
    ref.read(streamingTextProvider.notifier).clear();
    await _generate(
      notebookId: current.notebookId,
      sessionId: sessionId,
      turnId: turnId,
      question: trimmed,
      assistantId: assistantId,
      previousPartial: null,
    );
  }

  Future<void> retry(String assistantId) async {
    final current = state.asData?.value;
    final sessionId = current?.sessionId;
    if (current == null || sessionId == null || current.isStreaming) return;
    final assistant = current.messages
        .where((m) => m.id == assistantId)
        .firstOrNull;
    if (assistant == null) return;
    final user = current.messages
        .where((m) => m.turnId == assistant.turnId && m.role == 'user')
        .firstOrNull;
    if (user == null) return;
    await _prepareRetry(current, assistantId, '');
    await _generate(
      notebookId: current.notebookId,
      sessionId: sessionId,
      turnId: assistant.turnId ?? newId(),
      question: user.content,
      assistantId: assistantId,
      previousPartial: null,
    );
  }

  Future<void> continueTurn(String assistantId) async {
    final current = state.asData?.value;
    final sessionId = current?.sessionId;
    if (current == null || sessionId == null || current.isStreaming) return;
    final assistant = current.messages
        .where((m) => m.id == assistantId)
        .firstOrNull;
    if (assistant == null) return;
    final user = current.messages
        .where((m) => m.turnId == assistant.turnId && m.role == 'user')
        .firstOrNull;
    if (user == null) return;
    final partial = assistant.content;
    await _prepareRetry(current, assistantId, partial);
    await _generate(
      notebookId: current.notebookId,
      sessionId: sessionId,
      turnId: assistant.turnId ?? newId(),
      question: user.content,
      assistantId: assistantId,
      previousPartial: partial.isEmpty ? null : partial,
    );
  }

  Future<void> _prepareRetry(
    ChatState current,
    String assistantId,
    String partial,
  ) async {
    final repo = ref.read(chatRepositoryProvider);
    await repo.deleteCitations(assistantId);
    await repo.updateMessage(
      assistantId,
      content: partial,
      status: 'streaming',
      toolTraceJson: encodeToolTrace(const []),
    );
    await repo.clearError(assistantId);
    final updated = current.messages
        .map(
          (m) => m.id == assistantId
              ? ChatMessageEntity(
                  id: m.id,
                  sessionId: m.sessionId,
                  turnId: m.turnId,
                  role: m.role,
                  content: partial,
                  modelId: m.modelId,
                  toolTrace: const [],
                  status: 'streaming',
                  createdAt: m.createdAt,
                )
              : m,
        )
        .toList();
    state = AsyncData(
      current.copyWith(
        messages: updated,
        streamingMessageId: assistantId,
        isStreaming: true,
      ),
    );
    ref.read(streamingTextProvider.notifier).set(partial);
  }

  Future<void> _generate({
    required String? notebookId,
    required String sessionId,
    required String turnId,
    required String question,
    required String assistantId,
    required String? previousPartial,
  }) async {
    final repo = ref.read(chatRepositoryProvider);
    final byok = ref.read(byokRepositoryProvider);
    final router = ref.read(modelRouterProvider);
    final chatService = ref.read(chatServiceProvider);
    final baseText = previousPartial ?? '';
    var fullText = baseText;
    final trace = <ToolTraceEntry>[];

    void syncStateMessage({
      String? content,
      String? status,
      String? errorCode,
      String? modelId,
    }) {
      final s = state.asData?.value;
      if (s == null || s.sessionId != sessionId) return;
      final updated = s.messages
          .map(
            (m) => m.id == assistantId
                ? ChatMessageEntity(
                    id: m.id,
                    sessionId: m.sessionId,
                    turnId: m.turnId,
                    role: m.role,
                    content: content ?? m.content,
                    modelId: modelId ?? m.modelId,
                    toolTrace: List.unmodifiable(trace),
                    status: status ?? m.status,
                    errorCode: errorCode ?? m.errorCode,
                    createdAt: m.createdAt,
                    citations: m.citations,
                  )
                : m,
          )
          .toList();
      state = AsyncData(s.copyWith(messages: updated));
    }

    Future<void> persistTrace() async {
      await repo.updateMessage(
        assistantId,
        toolTraceJson: encodeToolTrace(trace),
      );
    }

    Future<ToolTraceEntry> runTool(
      String name,
      Future<void> Function(ToolTraceEntry Function(ToolTraceEntry) update) body,
    ) async {
      final entry = ToolTraceEntry(
        id: newId(),
        name: name,
        status: ToolTraceStatus.running,
      );
      trace.add(entry);
      syncStateMessage();
      await persistTrace();
      ToolTraceEntry currentEntry = entry;
      ToolTraceEntry patch(ToolTraceEntry next) {
        final idx = trace.indexWhere((e) => e.id == entry.id);
        if (idx >= 0) trace[idx] = next;
        currentEntry = next;
        syncStateMessage();
        return next;
      }

      try {
        await body((next) {
          final merged = ToolTraceEntry(
            id: entry.id,
            name: next.name,
            status: next.status,
            summary: next.summary,
            detail: next.detail,
            actionKind: next.actionKind,
            actionUri: next.actionUri,
          );
          patch(merged);
          return merged;
        });
        await persistTrace();
        return currentEntry;
      } catch (e) {
        final code = e is AppFailure ? e.code : 'unknown';
        patch(
          currentEntry.copyWith(
            status: ToolTraceStatus.failed,
            detail: currentEntry.detail ?? code,
            summary: currentEntry.summary ?? code,
          ),
        );
        await persistTrace();
        return currentEntry;
      }
    }

    try {
      final allowFallback = await byok.getFallbackRoutingEnabled();
      final candidates = await router.routeCandidates(
        allowFallback: allowFallback,
      );
      if (candidates.isEmpty) throw const NoProfileFailure();

      final currentState = state.asData?.value;
      final scopeNotebook = notebookId != null;
      final groundingMode = scopeNotebook
          ? (currentState?.groundingMode ?? 'sources_only')
          : 'free';
      final decision = routeTurn(
        question,
        notebookScoped: scopeNotebook,
        groundingMode: groundingMode,
      );

      final extractedParts = <String>[];
      String? searchContext;
      final toolParts = <String>[];
      final primary = candidates.first;

      // Built-in tools (web search, URL/media extraction, file generation).
      if (!decision.isCasual && !scopeNotebook || (!decision.isCasual && scopeNotebook && groundingMode != 'sources_only')) {
        if (decision.has(BuiltInTool.extractLink)) {
          final extractor = ref.read(linkMediaExtractorProvider);
          for (final url in decision.urls) {
            await runTool('toolLinkExtractor', (update) async {
              final content = await extractor.extractUrl(url);
              update(
                ToolTraceEntry(
                  id: '',
                  name: 'toolLinkExtractor',
                  status: ToolTraceStatus.completed,
                  summary: content.title,
                  detail:
                      '${content.originType} · ${content.remoteUrl ?? url}\n'
                      '${content.text.length > 4000 ? '${content.text.substring(0, 4000)}…' : content.text}',
                ),
              );
              final text = content.text.length > 8000
                  ? content.text.substring(0, 8000)
                  : content.text;
              extractedParts.add('${content.title} ($url):\n$text');
            });
          }
        }
        if (decision.has(BuiltInTool.webSearch)) {
          final searchService = ref.read(webSearchServiceProvider);
          final query = decision.searchQuery ?? question;
          await runTool('toolWebSearch', (update) async {
            final results = await searchService.search(query);
            if (results.isEmpty) {
              update(
                ToolTraceEntry(
                  id: '',
                  name: 'toolWebSearch',
                  status: ToolTraceStatus.completed,
                  summary: query,
                  detail: 'No results returned.',
                ),
              );
              return;
            }
            final buffer = StringBuffer();
            for (var i = 0; i < results.length; i++) {
              final r = results[i];
              buffer.writeln('[${i + 1}] ${r.title}');
              if (r.url.isNotEmpty) buffer.writeln(r.url);
              buffer.writeln(r.snippet);
              buffer.writeln();
            }
            searchContext = buffer.toString().trim();
            update(
              ToolTraceEntry(
                id: '',
                name: 'toolWebSearch',
                status: ToolTraceStatus.completed,
                summary: '${results.length} results · $query',
                detail: searchContext,
              ),
            );
          });
        }
        if (decision.has(BuiltInTool.generateFile)) {
          await runTool('toolFileExporter', (update) async {
            final format = decision.fileFormat ?? 'md';
            final raw = await _completeWithProfile(
              primary,
              system: buildFileGenerationSystemPrompt(format),
              user: question,
            );
            if (raw.trim().isEmpty) throw const EmptyResponseFailure();
            final cleaned = _stripCodeFence(raw);
            final exportManager = ref.read(externalExportManagerProvider);
            final title = _fileTitleFromQuestion(question);
            final bytes = await _renderGeneratedFile(
              format: format,
              title: title,
              content: cleaned,
            );
            final fileName = buildArtifactFileName(
              title: title,
              extension: format,
            );
            final result = await exportManager.writeFile(
              relativeFolder: 'QubitAgent/AgentChat',
              fileName: fileName,
              bytes: bytes,
              format: format,
            );
            toolParts.add(
              'Generated file for the user request ("$fileName"):\n${cleaned.length > 8000 ? '${cleaned.substring(0, 8000)}…' : cleaned}',
            );
            update(
              ToolTraceEntry(
                id: '',
                name: 'toolFileExporter',
                status: ToolTraceStatus.completed,
                summary: fileName,
                detail: result.relativePath,
                actionKind: 'openFile',
                actionUri: result.record.externalUri,
              ),
            );
          });
        }
      }

      // MCP tools (Mode A general chat only).
      if (!scopeNotebook && !decision.isCasual) {
        await _runMcpIfPlanned(
          question: question,
          profile: primary,
          toolParts: toolParts,
          trace: trace,
          updateTrace: (entry) {
            final idx = trace.indexWhere((e) => e.id == entry.id);
            if (idx < 0) {
              trace.add(entry);
            } else {
              trace[idx] = entry;
            }
            syncStateMessage();
          },
          persistTrace: persistTrace,
          runTool: runTool,
        );
      }

      final hasContext =
          extractedParts.isNotEmpty ||
          (searchContext?.isNotEmpty ?? false) ||
          toolParts.isNotEmpty;

      GroundedPrompt? groundedPrompt;
      var useCitations = false;
      if (scopeNotebook && groundingMode != 'free' && !decision.isCasual) {
        final chunks = await chatService.retrieve(
          notebookId: notebookId,
          question: question,
        );
        groundedPrompt = buildGroundedPrompt(
          question: _buildPromptQuestion(
            question: question,
            previousPartial: previousPartial,
            extractedParts: extractedParts,
            searchContext: searchContext,
            toolParts: toolParts,
          ),
          chunks: chunks,
        );
        useCitations = true;
      } else if (decision.intent == AssistantIntent.groundedQuery &&
          scopeNotebook &&
          groundingMode == 'free') {
        // Free chat in notebook: no sources retrieved and no refusal.
      }

      String system;
      String user;
      if (groundedPrompt != null) {
        system = groundedPrompt.system;
        if (hasContext) {
          system =
              '$system\nAdditional web/extracted/tool context is included in the '
              'question. Use it when relevant, in addition to the numbered '
              'sources, and cite web results with their URLs.';
        }
        user = groundedPrompt.user;
      } else {
        system = assistantSystemPrompt;
        user = buildAssistantUserPrompt(
          question: _buildPromptQuestion(
            question: question,
            previousPartial: previousPartial,
            extractedParts: extractedParts,
            searchContext: searchContext,
            toolParts: toolParts,
            includesQuestionHeader: false,
          ),
          extractedContext: extractedParts.isEmpty
              ? null
              : extractedParts.join('\n\n---\n\n'),
          searchContext: searchContext,
          toolContext: toolParts.isEmpty ? null : toolParts.join('\n\n'),
        );
        if (previousPartial != null) {
          user =
              '$user\n\nPrevious partial answer:\n$previousPartial\n'
              'Continue the answer from where it stopped.';
        }
      }

      for (var i = 0; i < candidates.length; i++) {
        final profile = candidates[i];
        final isLast = i == candidates.length - 1;
        try {
          if (!profile.capabilities.contains(Capability.text)) {
            throw const CapabilityFailure({'text'});
          }
          final apiKey = await byok.readApiKey(profile.id);
          final cancelToken = CancelToken();
          _cancelToken = cancelToken;
          fullText = baseText;
          ref.read(streamingTextProvider.notifier).set(fullText);
          await for (final token in ref
              .read(byokApiClientProvider)
              .streamChat(
                profile: profile,
                apiKey: apiKey,
                system: system,
                user: user,
                cancelToken: cancelToken,
              )) {
            fullText += token;
            ref.read(streamingTextProvider.notifier).set(fullText);
          }
          if (fullText.trim().isEmpty) throw const EmptyResponseFailure();
          await repo.deleteCitations(assistantId);
          if (useCitations && groundedPrompt != null) {
            final parsed = parseGroundedAnswer(
              response: fullText,
              sources: groundedPrompt.sources,
            );
            await repo.insertCitations(assistantId, parsed.citations);
          }
          await repo.updateMessage(
            assistantId,
            content: fullText,
            status: 'complete',
            modelId: profile.defaultTextModel,
            toolTraceJson: encodeToolTrace(trace),
          );
          await repo.clearError(assistantId);
          final messages = await repo.loadMessages(sessionId);
          final s = state.asData?.value;
          if (s != null && s.sessionId == sessionId) {
            state = AsyncData(
              s.copyWith(
                messages: messages,
                isStreaming: false,
                clearStreamingMessage: true,
              ),
            );
          }
          return;
        } on AppFailure catch (e) {
          if (e is CancelledFailure || isLast) rethrow;
          // Opt-in fallback: try the next enabled profile.
        }
      }
    } on AppFailure catch (e) {
      await _fail(
        repo,
        sessionId,
        assistantId,
        fullText,
        e.code,
        trace: trace,
      );
    } catch (_) {
      await _fail(
        repo,
        sessionId,
        assistantId,
        fullText,
        'unknown',
        trace: trace,
      );
    } finally {
      _cancelToken = null;
      ref.read(streamingTextProvider.notifier).clear();
    }
  }

  String _buildPromptQuestion({
    required String question,
    required String? previousPartial,
    required List<String> extractedParts,
    required String? searchContext,
    required List<String> toolParts,
    bool includesQuestionHeader = true,
  }) {
    if (!includesQuestionHeader) {
      final buffer = StringBuffer()..writeln(question);
      return buffer.toString().trim();
    }
    final buffer = StringBuffer();
    if (extractedParts.isNotEmpty) {
      buffer
        ..writeln('Extracted content from shared links/media:')
        ..writeln(extractedParts.join('\n\n---\n\n'))
        ..writeln();
    }
    if (searchContext != null && searchContext.trim().isNotEmpty) {
      buffer
        ..writeln('Web search results:')
        ..writeln(searchContext)
        ..writeln();
    }
    if (toolParts.isNotEmpty) {
      buffer
        ..writeln('Tool output:')
        ..writeln(toolParts.join('\n\n'))
        ..writeln();
    }
    buffer.writeln('Question: $question');
    if (previousPartial != null) {
      buffer.writeln(
        'Previous partial answer:\n$previousPartial\n'
        'Continue the answer from where it stopped, keeping the same citations.',
      );
    }
    return buffer.toString().trim();
  }

  Future<void> _runMcpIfPlanned({
    required String question,
    required ByokProfile profile,
    required List<String> toolParts,
    required List<ToolTraceEntry> trace,
    required void Function(ToolTraceEntry entry) updateTrace,
    required Future<void> Function() persistTrace,
    required Future<ToolTraceEntry> Function(
      String name,
      Future<void> Function(ToolTraceEntry Function(ToolTraceEntry) update) body,
    )
    runTool,
  }) async {
    final mcpService = ref.read(mcpServiceProvider);
    List<EnabledMcpTool> enabled;
    try {
      enabled = await mcpService.loadEnabledTools();
    } on AppFailure {
      enabled = const [];
    } catch (_) {
      enabled = const [];
    }
    if (enabled.isEmpty) return;

    final description = StringBuffer();
    for (final entry in enabled) {
      final schema = jsonEncode(entry.tool.inputSchema);
      description.writeln(
        '- id: "${entry.server.id}::${entry.tool.name}" | server: '
        '${entry.server.name} | description: ${entry.tool.description} | '
        'inputSchema: $schema',
      );
    }
    String raw;
    try {
      raw = await _completeWithProfile(
        profile,
        system: buildMcpPlannerPrompt(
          question: question,
          toolsDescription: description.toString(),
        ),
        user: question,
      );
    } catch (_) {
      return;
    }
    final jsonText = extractJsonObjectText(raw);
    if (jsonText == null) return;
    Map<String, dynamic> plan;
    try {
      final decoded = jsonDecode(jsonText);
      if (decoded is! Map) return;
      plan = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return;
    }
    final toolId = plan['tool'];
    if (toolId is! String || toolId.trim().isEmpty) return;
    final selected = enabled.where((e) {
      return '${e.server.id}::${e.tool.name}' == toolId.trim();
    }).firstOrNull;
    if (selected == null) return;
    final rawArgs = plan['arguments'];
    final args = rawArgs is Map
        ? Map<String, dynamic>.from(rawArgs)
        : <String, dynamic>{};

    if (selected.tool.requiresConfirmation) {
      var approved = false;
      final handler = _confirmationHandler;
      if (handler != null) {
        try {
          approved = await handler(selected.tool, args);
        } catch (_) {
          approved = false;
        }
      }
      if (!approved) {
        final entry = ToolTraceEntry(
          id: newId(),
          name: selected.tool.name,
          status: ToolTraceStatus.failed,
          summary: 'Declined',
          detail: 'User did not approve this tool action.',
        );
        updateTrace(entry);
        await persistTrace();
        return;
      }
    }

    await runTool(selected.tool.name, (update) async {
      final result = await mcpService.callTool(
        serverId: selected.server.id,
        toolName: selected.tool.name,
        arguments: args,
      );
      final text = result.text.trim();
      toolParts.add(
        'MCP tool ${selected.server.name} / ${selected.tool.name} returned:\n'
        '${text.length > 8000 ? '${text.substring(0, 8000)}…' : text}',
      );
      update(
        ToolTraceEntry(
          id: '',
          name: selected.tool.name,
          status: ToolTraceStatus.completed,
          summary: selected.server.name,
          detail: text.isEmpty ? 'Completed.' : text,
        ),
      );
    });
  }

  Future<String> _completeWithProfile(
    ByokProfile profile, {
    required String system,
    required String user,
  }) async {
    if (!profile.capabilities.contains(Capability.text)) {
      throw const CapabilityFailure({'text'});
    }
    final apiKey = await ref.read(byokRepositoryProvider).readApiKey(profile.id);
    final text = await ref
        .read(byokApiClientProvider)
        .complete(
          profile: profile,
          apiKey: apiKey,
          system: system,
          user: user,
        );
    if (text.trim().isEmpty) throw const EmptyResponseFailure();
    return text;
  }

  String _stripCodeFence(String raw) {
    final trimmed = raw.trim();
    final match = RegExp(
      r'^```[a-zA-Z0-9_-]*\s*\n([\s\S]*?)\n```$',
    ).firstMatch(trimmed);
    return match?.group(1)?.trim() ?? trimmed;
  }

  String _fileTitleFromQuestion(String question) {
    var title = question.trim();
    title = title.replaceAll(
      RegExp(
        r'^(please\s+)?(create|write|generate|make|save|export|download)\s+(a\s+|an\s+|the\s+)?(file|document|report)?\s*(as|to|in)?\s*',
        caseSensitive: false,
      ),
      '',
    );
    title = title.replaceAll(
      RegExp(r'\.(md|markdown|txt|html|htm|pdf|csv|json|docx?)\b', caseSensitive: false),
      '',
    );
    title = title.trim();
    if (title.isEmpty) return 'Generated_File';
    final words = title.split(RegExp(r'\s+')).take(8).join(' ');
    return words.length > 60 ? words.substring(0, 60) : words;
  }

  Future<Uint8List> _renderGeneratedFile({
    required String format,
    required String title,
    required String content,
  }) async {
    switch (format) {
      case 'md':
        return Uint8List.fromList(utf8.encode(content));
      case 'txt':
        return Uint8List.fromList(utf8.encode(content));
      case 'json':
        return Uint8List.fromList(utf8.encode(content));
      case 'csv':
        return Uint8List.fromList(utf8.encode(content));
      case 'html':
        final escaped = content
            .replaceAll('&', '&amp;')
            .replaceAll('<', '&lt;')
            .replaceAll('>', '&gt;');
        final rtl = content.contains(RegExp(r'[\u0600-\u06FF]'));
        return Uint8List.fromList(
          utf8.encode(
            '<!DOCTYPE html><html lang="${rtl ? 'ar' : 'en'}" '
            'dir="${rtl ? 'rtl' : 'ltr'}"><head><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1">'
            '<title>${title.replaceAll('<', '&lt;')}</title>'
            '<style>body{margin:0;padding:24px;font-family:system-ui,sans-serif;'
            'background:#0a0a0c;color:#fff;line-height:1.6}pre{white-space:pre-wrap;'
            'word-wrap:break-word;font-family:inherit}</style></head><body>'
            '<h1>${title.replaceAll('<', '&lt;')}</h1><pre>$escaped</pre></body></html>',
          ),
        );
      case 'pdf':
        final bytes = await buildMarkdownPdf(title: title, markdown: content);
        return bytes;
      default:
        return Uint8List.fromList(utf8.encode(content));
    }
  }

  Future<void> _fail(
    ChatRepository repo,
    String sessionId,
    String assistantId,
    String partial,
    String errorCode, {
    List<ToolTraceEntry> trace = const [],
  }) async {
    await repo.updateMessage(
      assistantId,
      content: partial,
      status: 'failed',
      errorCode: errorCode,
      toolTraceJson: encodeToolTrace(trace),
    );
    final messages = await repo.loadMessages(sessionId);
    final s = state.asData?.value;
    if (s != null && s.sessionId == sessionId) {
      state = AsyncData(
        s.copyWith(
          messages: messages,
          isStreaming: false,
          clearStreamingMessage: true,
        ),
      );
    }
  }

  void cancelStreaming() {
    _cancelToken?.cancel();
  }
}

final chatControllerProvider =
    AsyncNotifierProvider<ChatController, ChatState>(ChatController.new);
