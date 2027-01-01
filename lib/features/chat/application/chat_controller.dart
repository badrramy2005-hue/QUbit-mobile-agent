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
import '../../../core/utils/tool_call_parser.dart';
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

typedef _TraceToolRunner =
    Future<ToolTraceEntry> Function(
      String name,
      Future<void> Function(ToolTraceEntry Function(ToolTraceEntry) update) body,
    );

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

  /// Creates a branched copy of the current conversation up to [messageId]
  /// and opens it in the general chat area.
  Future<void> forkFromMessage(String messageId) async {
    final current = state.asData?.value;
    final sessionId = current?.sessionId;
    if (current == null || sessionId == null || current.isStreaming) return;
    final branchId = await ref
        .read(chatRepositoryProvider)
        .forkGeneralSession(sessionId: sessionId, upToMessageId: messageId);
    await openGeneral(sessionId: branchId);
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
      final stopwatch = Stopwatch()..start();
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

      ToolTraceEntry stamp(ToolTraceEntry next) {
        return ToolTraceEntry(
          id: entry.id,
          name: next.name,
          status: next.status,
          summary: next.summary,
          detail: next.detail,
          actionKind: next.actionKind,
          actionUri: next.actionUri,
          durationMs:
              next.status == ToolTraceStatus.completed ||
                  next.status == ToolTraceStatus.failed
              ? stopwatch.elapsedMilliseconds
              : next.durationMs,
          argumentsJson: next.argumentsJson,
        );
      }

      try {
        await body((next) {
          final merged = stamp(next);
          patch(merged);
          return merged;
        });
        if (currentEntry.status == ToolTraceStatus.running) {
          patch(stamp(currentEntry.copyWith(status: ToolTraceStatus.completed)));
        }
        await persistTrace();
        return currentEntry;
      } catch (e) {
        final code = e is AppFailure ? e.code : 'unknown';
        patch(
          stamp(
            currentEntry.copyWith(
              status: ToolTraceStatus.failed,
              detail: currentEntry.detail ?? code,
              summary: currentEntry.summary ?? code,
            ),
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
      // Greetings/meta turns never trigger tools in any grounding mode; in a
      // notebook, `sources_only` keeps external tools off while `hybrid` and
      // `free` may use them consistently.
      final allowBuiltInTools =
          !decision.isCasual &&
          (!scopeNotebook || groundingMode != 'sources_only');
      if (allowBuiltInTools) {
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
          ref.read(streamingTextProvider.notifier).set(
            displayTextForStreaming(fullText),
          );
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
            // Tool-call JSON is never rendered as prose while streaming.
            ref
                .read(streamingTextProvider.notifier)
                .set(displayTextForStreaming(fullText));
          }
          var answerText = stripToolCalls(fullText);
          final modelToolCalls = extractToolCalls(fullText);
          if (modelToolCalls.isNotEmpty) {
            final stopwatch = Stopwatch()..start();
            final beforeParts = toolParts.length;
            await _executeModelToolCalls(
              calls: modelToolCalls,
              profile: profile,
              question: question,
              toolParts: toolParts,
              runTool: runTool,
            );
            final toolChanged = toolParts.length > beforeParts;
            if (toolChanged || answerText.trim().isEmpty) {
              try {
                final followUp = await _completeWithProfile(
                  profile,
                  system:
                      '$assistantSystemPrompt\n'
                      'Tool calls already executed. Use their real output below '
                      'to answer. Never print raw tool-call JSON.',
                  user: buildAssistantUserPrompt(
                    question: question,
                    toolContext: toolParts.isEmpty
                        ? null
                        : toolParts.join('\n\n'),
                    extractedContext: extractedParts.isEmpty
                        ? null
                        : extractedParts.join('\n\n---\n\n'),
                  ),
                );
                final cleaned = stripToolCalls(followUp).trim();
                if (cleaned.isNotEmpty) answerText = cleaned;
              } catch (_) {
                // Keep any prose the model already produced.
              }
            }
            if (answerText.trim().isEmpty && trace.isNotEmpty) {
              final summaries = trace
                  .map((e) => e.summary ?? e.name)
                  .where((s) => s.trim().isNotEmpty)
                  .join(' · ');
              if (summaries.isNotEmpty) answerText = summaries;
            }
            if (stopwatch.elapsedMilliseconds > 0) {
              // Trace durations are recorded per tool invocation already.
            }
          }
          answerText = stripToolCalls(answerText).trim();
          if (answerText.isEmpty) throw const EmptyResponseFailure();
          await repo.deleteCitations(assistantId);
          if (useCitations && groundedPrompt != null) {
            final parsed = parseGroundedAnswer(
              response: answerText,
              sources: groundedPrompt.sources,
            );
            await repo.insertCitations(assistantId, parsed.citations);
          }
          await repo.updateMessage(
            assistantId,
            content: answerText,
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

  /// Executes tool calls emitted by the model as JSON (never as prose),
  /// mapping built-in names and MCP tool names onto real handlers.
  Future<void> _executeModelToolCalls({
    required List<ParsedToolCall> calls,
    required ByokProfile profile,
    required String question,
    required List<String> toolParts,
    required _TraceToolRunner runTool,
  }) async {
    for (final call in calls) {
      final key = call.name.toLowerCase().replaceAll(
        RegExp(r'[^a-z0-9]'),
        '',
      );
      String argsJson;
      try {
        argsJson = const JsonEncoder.withIndent(
          '  ',
        ).convert(call.arguments);
      } catch (_) {
        argsJson = '{}';
      }
      try {
        if (_isFileToolName(key)) {
          await _runModelFileTool(
            call: call,
            key: key,
            profile: profile,
            question: question,
            toolParts: toolParts,
            runTool: runTool,
            argsJson: argsJson,
          );
        } else if (_isWebSearchToolName(key)) {
          await _runModelWebSearchTool(
            call: call,
            question: question,
            toolParts: toolParts,
            runTool: runTool,
            argsJson: argsJson,
          );
        } else if (_isExtractToolName(key)) {
          await _runModelExtractTool(
            call: call,
            question: question,
            toolParts: toolParts,
            runTool: runTool,
            argsJson: argsJson,
          );
        } else {
          await _runModelMcpTool(
            call: call,
            toolParts: toolParts,
            runTool: runTool,
            argsJson: argsJson,
          );
        }
      } catch (_) {
        // Individual handler failures are captured by runTool trace entries.
      }
    }
  }

  bool _isFileToolName(String key) {
    if (key.contains('websearch') || key.contains('extract')) return false;
    return key.contains('generatepdf') ||
        key.contains('exportpdf') ||
        key.contains('createpdf') ||
        key.contains('generatefile') ||
        key.contains('createfile') ||
        key.contains('writefile') ||
        key.contains('savefile') ||
        key.contains('exportfile') ||
        key.contains('generatedocument') ||
        key.contains('createdocument') ||
        key.contains('fileexporter');
  }

  bool _isWebSearchToolName(String key) {
    return key.contains('websearch') ||
        key == 'search' ||
        key == 'googlesearch' ||
        key == 'internetsearch' ||
        key == 'searchweb' ||
        key == 'websearch';
  }

  bool _isExtractToolName(String key) {
    return key.contains('extractlink') ||
        key.contains('extracturl') ||
        key.contains('linkextractor') ||
        key.contains('readurl') ||
        key.contains('fetchurl') ||
        key.contains('openurl') ||
        key.contains('fetchturl');
  }

  String? _toolArgString(ParsedToolCall call, List<String> keys) {
    for (final key in keys) {
      final value = call.arguments[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  Future<void> _runModelFileTool({
    required ParsedToolCall call,
    required String key,
    required ByokProfile profile,
    required String question,
    required List<String> toolParts,
    required _TraceToolRunner runTool,
    required String argsJson,
  }) async {
    final explicitFormat = (_toolArgString(call, ['format', 'extension', 'type']) ?? '')
        .toLowerCase()
        .replaceAll('.', '');
    final fileNameArg = _toolArgString(call, [
      'filename',
      'file_name',
      'fileName',
    ]);
    var format = explicitFormat;
    if (format == 'markdown') format = 'md';
    if (format == 'htm') format = 'html';
    if (format.isEmpty && fileNameArg != null) {
      final ext = RegExp(r'\.([a-zA-Z0-9]+)$').firstMatch(fileNameArg)
          ?.group(1)
          ?.toLowerCase();
      if (ext != null) format = ext == 'markdown' ? 'md' : ext;
    }
    if (format.isEmpty) format = key.contains('pdf') ? 'pdf' : 'md';
    const supported = {'md', 'txt', 'html', 'json', 'csv', 'pdf'};
    if (!supported.contains(format)) format = 'md';

    final contentArg = _toolArgString(call, [
      'content',
      'markdown',
      'text',
      'body',
      'data',
      'code',
    ]);
    String content;
    if (contentArg != null && contentArg.trim().isNotEmpty) {
      content = _stripCodeFence(contentArg);
    } else {
      content = await _completeWithProfile(
        profile,
        system: buildFileGenerationSystemPrompt(format),
        user: question,
      );
      content = _stripCodeFence(content);
    }
    if (content.trim().isEmpty) throw const EmptyResponseFailure();

    final titleArg = _toolArgString(call, [
      'title',
      'name',
      'filename',
      'file_name',
      'fileName',
    ]);
    final title = titleArg == null
        ? _fileTitleFromQuestion(question)
        : titleArg
              .replaceFirst(RegExp(r'\.[A-Za-z0-9]{1,6}$'), '')
              .replaceAll(RegExp(r'^[\\/]+'), '')
              .trim();
    final safeTitle = title.isEmpty
        ? _fileTitleFromQuestion(question)
        : title;
    final fileName = buildArtifactFileName(
      title: safeTitle,
      extension: format,
    );
    final bytes = await _renderGeneratedFile(
      format: format,
      title: safeTitle,
      content: content,
    );
    final exportManager = ref.read(externalExportManagerProvider);
    final result = await exportManager.writeFile(
      relativeFolder: 'QubitAgent/AgentChat',
      fileName: fileName,
      bytes: bytes,
      format: format,
    );
    toolParts.add(
      'Generated and verified file "$fileName" (${bytes.length} bytes) at '
      '${result.relativePath}:\n'
      '${content.length > 8000 ? '${content.substring(0, 8000)}…' : content}',
    );
    await runTool(call.name, (update) async {
      update(
        ToolTraceEntry(
          id: '',
          name: call.name,
          status: ToolTraceStatus.completed,
          summary: fileName,
          detail: result.relativePath,
          actionKind: 'openFile',
          actionUri: result.record.externalUri,
          argumentsJson: argsJson,
        ),
      );
    });
  }

  Future<void> _runModelWebSearchTool({
    required ParsedToolCall call,
    required String question,
    required List<String> toolParts,
    required _TraceToolRunner runTool,
    required String argsJson,
  }) async {
    final query =
        _toolArgString(call, ['query', 'q', 'term', 'search', 'text']) ??
        question;
    await runTool(call.name, (update) async {
      final searchService = ref.read(webSearchServiceProvider);
      final results = await searchService.search(query);
      if (results.isEmpty) {
        update(
          ToolTraceEntry(
            id: '',
            name: call.name,
            status: ToolTraceStatus.completed,
            summary: query,
            detail: 'No results returned.',
            argumentsJson: argsJson,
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
      final context = buffer.toString().trim();
      toolParts.add('Web search results for "$query":\n$context');
      update(
        ToolTraceEntry(
          id: '',
          name: call.name,
          status: ToolTraceStatus.completed,
          summary: '${results.length} results · $query',
          detail: context,
          argumentsJson: argsJson,
        ),
      );
    });
  }

  Future<void> _runModelExtractTool({
    required ParsedToolCall call,
    required String question,
    required List<String> toolParts,
    required _TraceToolRunner runTool,
    required String argsJson,
  }) async {
    final url = _toolArgString(call, ['url', 'link', 'uri']) ??
        extractUrls(question).firstOrNull ??
        question;
    await runTool(call.name, (update) async {
      final extractor = ref.read(linkMediaExtractorProvider);
      final content = await extractor.extractUrl(url);
      final text = content.text.length > 8000
          ? '${content.text.substring(0, 8000)}…'
          : content.text;
      toolParts.add('${content.title} ($url):\n$text');
      update(
        ToolTraceEntry(
          id: '',
          name: call.name,
          status: ToolTraceStatus.completed,
          summary: content.title,
          detail: '${content.originType} · ${content.remoteUrl ?? url}\n$text',
          argumentsJson: argsJson,
        ),
      );
    });
  }

  Future<void> _runModelMcpTool({
    required ParsedToolCall call,
    required List<String> toolParts,
    required _TraceToolRunner runTool,
    required String argsJson,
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
    final name = call.name.trim();
    final selected = enabled.where((e) {
      return '${e.server.id}::${e.tool.name}' == name ||
          e.tool.name == name ||
          e.tool.name.toLowerCase() == name.toLowerCase();
    }).firstOrNull;

    if (selected == null) {
      await runTool(name, (update) async {
        update(
          ToolTraceEntry(
            id: '',
            name: name,
            status: ToolTraceStatus.failed,
            summary: 'Tool unavailable',
            detail: 'No enabled MCP server exposes "$name".',
            argumentsJson: argsJson,
          ),
        );
        toolParts.add(
          'Tool "$name" is not available in this session; tell the user '
          'honestly instead of inventing a result.',
        );
      });
      return;
    }

    final args = Map<String, dynamic>.from(call.arguments);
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
        await runTool(selected.tool.name, (update) async {
          update(
            ToolTraceEntry(
              id: '',
              name: selected.tool.name,
              status: ToolTraceStatus.failed,
              summary: 'Declined',
              detail: 'User did not approve this tool action.',
              argumentsJson: argsJson,
            ),
          );
          toolParts.add(
            'The user declined running "${selected.tool.name}". Do not claim '
            'it ran.',
          );
        });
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
          argumentsJson: argsJson,
        ),
      );
    });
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
