import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../core/mcp/mcp_models.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/l10n/error_messages.dart';
import '../../../shared/widgets/error_turn_card.dart';
import '../../../shared/widgets/floating_glass_button.dart';
import '../../../shared/widgets/glass_scaffold.dart';
import '../../../shared/widgets/tool_pill.dart';
import '../../citations/presentation/citation_inspector.dart';
import '../application/chat_controller.dart';
import '../domain/chat_entities.dart';
import 'grounded_message_tile.dart';

class ChatPane extends ConsumerStatefulWidget {
  const ChatPane({super.key, this.notebookId});

  /// Null means the default general assistant chat (Mode A).
  final String? notebookId;

  @override
  ConsumerState<ChatPane> createState() => _ChatPaneState();
}

class _ChatPaneState extends ConsumerState<ChatPane> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  bool _composerFocused = false;

  bool get _isNotebook => widget.notebookId != null;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    ref.read(chatControllerProvider.notifier).setToolConfirmationHandler(
      _confirmTool,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = ref.read(chatControllerProvider.notifier);
      if (_isNotebook) {
        controller.open(widget.notebookId!);
      } else {
        controller.ensureGeneral();
      }
    });
  }

  void _onFocusChanged() {
    final focused = _focusNode.hasFocus;
    if (focused != _composerFocused && mounted) {
      setState(() => _composerFocused = focused);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<bool> _confirmTool(
    McpTool tool,
    Map<String, dynamic> arguments,
  ) async {
    if (!mounted) return false;
    final l10n = AppLocalizations.of(context);
    final argsJson = const JsonEncoder.withIndent('  ').convert(arguments);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.confirmToolTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (tool.description.trim().isNotEmpty) ...[
              Text(
                tool.description,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
            ],
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                l10n.confirmToolMessage(tool.name, argsJson),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.confirmToolRun),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.lightImpact();
    _controller.clear();
    try {
      await ref.read(chatControllerProvider.notifier).send(text);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizedError(AppLocalizations.of(context), 'unknown'),
          ),
        ),
      );
    }
  }

  Future<void> _switchModel(String assistantId) async {
    final l10n = AppLocalizations.of(context);
    final byok = ref.read(byokRepositoryProvider);
    final profiles = (await byok.getProfiles())
        .where((p) => p.isEnabled)
        .toList();
    if (!mounted) return;
    final activeId = await byok.getActiveProfileId();
    if (!mounted) return;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
              child: Text(
                l10n.switchModelTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (profiles.isEmpty)
              ListTile(title: Text(l10n.noModelsAvailable))
            else
              ...profiles.map(
                (p) => ListTile(
                  leading: Icon(
                    p.id == activeId
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(p.displayName),
                  subtitle: Text(p.defaultTextModel ?? ''),
                  onTap: () => Navigator.of(context).pop(p.id),
                ),
              ),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    await byok.setActiveProfile(chosen);
    if (!mounted) return;
    await ref.read(chatControllerProvider.notifier).retry(assistantId);
  }

  Widget _buildGroundingPill(ChatState state, AppLocalizations l10n) {
    if (!_isNotebook) return const SizedBox.shrink();
    return GlassSegmentedPill<String>(
      selected: state.groundingMode,
      onSelected: (mode) {
        HapticFeedback.lightImpact();
        ref.read(chatControllerProvider.notifier).setGroundingMode(mode);
      },
      options: [
        ('sources_only', l10n.groundingSourcesOnly),
        ('hybrid', l10n.groundingHybrid),
        ('free', l10n.groundingFree),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chatAsync = ref.watch(chatControllerProvider);

    return Column(
      children: [
        Expanded(
          child: chatAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, st) =>
                Center(child: Text(localizedError(l10n, 'unknown'))),
            data: (state) {
              final mismatched =
                  _isNotebook && state.notebookId != widget.notebookId;
              final generalMismatch =
                  !_isNotebook &&
                  (state.scope != 'general' || state.sessionId == null);
              if (mismatched || generalMismatch) {
                return const Center(child: CircularProgressIndicator());
              }
              if (state.messages.isEmpty) {
                return _EmptyChat(isNotebook: _isNotebook);
              }
              _scrollToBottom();
              return ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsetsDirectional.fromSTEB(12, 76, 12, 16),
                itemCount: state.messages.length,
                itemBuilder: (context, index) {
                  final message = state.messages[index];
                  if (message.role == 'user') {
                    return Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Container(
                        margin: const EdgeInsetsDirectional.only(bottom: 10),
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          9,
                          12,
                          9,
                        ),
                        constraints: const BoxConstraints(maxWidth: 520),
                        decoration: BoxDecoration(
                          color: scheme.onSurface.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: scheme.onSurface.withValues(alpha: 0.12),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          message.content,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    );
                  }
                  final streaming =
                      state.isStreaming &&
                      state.streamingMessageId == message.id;
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (streaming)
                          Consumer(
                            builder: (context, ref, _) => StreamingAnswerTile(
                              text: ref.watch(streamingTextProvider),
                              trace: message.toolTrace,
                            ),
                          )
                        else if (message.status == 'failed')
                          _FailedTurn(
                            message: message,
                            onRetry: () => ref
                                .read(chatControllerProvider.notifier)
                                .retry(message.id),
                            onContinue: () => ref
                                .read(chatControllerProvider.notifier)
                                .continueTurn(message.id),
                            onSwitchModel: () => _switchModel(message.id),
                            onCitationTap: (c) =>
                                showCitationInspector(context, ref, c),
                          )
                        else
                          GroundedMessageTile(
                            message: message,
                            onCitationTap: (c) =>
                                showCitationInspector(context, ref, c),
                          ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 4, 10, 8),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomCenter,
              child: Container(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(_composerFocused ? 26 : 30),
                  border: Border.all(
                    color: scheme.onSurface.withValues(alpha: 0.10),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: scheme.brightness == Brightness.dark
                            ? 0.35
                            : 0.08,
                      ),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 6, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isNotebook && chatAsync.asData?.value != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: _buildGroundingPill(
                          chatAsync.asData!.value,
                          l10n,
                        ),
                      ),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            focusNode: _focusNode,
                            minLines: 1,
                            maxLines: _composerFocused ? 5 : 2,
                            textInputAction: TextInputAction.send,
                            decoration: InputDecoration(
                              hintText: _isNotebook
                                  ? l10n.askPlaceholder
                                  : l10n.assistantPlaceholder,
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsetsDirectional.fromSTEB(
                                6,
                                10,
                                6,
                                10,
                              ),
                            ),
                            onSubmitted: (_) => _send(),
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (chatAsync.asData?.value.isStreaming ?? false)
                          FloatingGlassButton(
                            icon: Icons.stop,
                            tooltip: l10n.cancel,
                            size: 42,
                            blur: false,
                            onPressed: () => ref
                                .read(chatControllerProvider.notifier)
                                .cancelStreaming(),
                          )
                        else
                          FloatingGlassButton(
                            icon: Directionality.of(context) ==
                                    TextDirection.rtl
                                ? Icons.arrow_back
                                : Icons.arrow_upward,
                            tooltip: l10n.send,
                            size: 42,
                            blur: false,
                            onPressed: _send,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.isNotebook});

  final bool isNotebook;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(28, 88, 28, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isNotebook ? Icons.menu_book_outlined : Icons.blur_on,
              size: 42,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 14),
            Text(
              isNotebook ? l10n.notebookChatEmpty : l10n.assistantEmptyTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (!isNotebook) ...[
              const SizedBox(height: 8),
              Text(
                l10n.assistantEmptyHint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FailedTurn extends StatelessWidget {
  const _FailedTurn({
    required this.message,
    required this.onRetry,
    required this.onContinue,
    required this.onSwitchModel,
    required this.onCitationTap,
  });

  final ChatMessageEntity message;
  final VoidCallback onRetry;
  final VoidCallback onContinue;
  final VoidCallback onSwitchModel;
  final ValueChanged<CitationEntity> onCitationTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in message.toolTrace) ToolPill(entry: entry),
        if (message.content.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 8),
            child: GroundedMessageContent(
              text: message.content,
              citations: message.citations,
              onCitationTap: onCitationTap,
            ),
          ),
        ErrorTurnCard(
          turnId: message.turnId ?? message.id,
          message: localizedError(l10n, message.errorCode),
          onRetry: onRetry,
          onContinue: onContinue,
          onSwitchModel: onSwitchModel,
        ),
      ],
    );
  }
}
