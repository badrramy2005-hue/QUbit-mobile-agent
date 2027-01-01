import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/export/export_paths.dart';
import '../../../core/export/pdf_builder.dart';
import '../../../core/mcp/mcp_models.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/l10n/error_messages.dart';
import '../../../shared/widgets/error_turn_card.dart';
import '../../../shared/widgets/floating_glass_button.dart';
import '../../../shared/widgets/glass_shimmer.dart';
import '../../../shared/widgets/glass_scaffold.dart';
import '../../../shared/widgets/tool_pill.dart';
import '../../byok/domain/byok_profile.dart';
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
  final FlutterTts _tts = FlutterTts();
  bool _composerFocused = false;
  bool _showJumpToBottom = false;
  int _unread = 0;
  int _lastMessageCount = 0;
  String? _speakingMessageId;
  bool _transcribing = false;
  Future<(ByokProfile?, bool)>? _modelFuture;

  bool get _isNotebook => widget.notebookId != null;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    _scrollController.addListener(_onScroll);
    _modelFuture = _loadActiveModel();
    unawaitedTtsConfigure();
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

  void unawaitedTtsConfigure() {
    // Default language is set per utterance before speaking.
  }

  Future<(ByokProfile?, bool)> _loadActiveModel() async {
    final repo = ref.read(byokRepositoryProvider);
    final profile = await repo.getActiveProfile();
    final hasKey = profile == null ? false : await repo.hasApiKey(profile.id);
    return (profile, hasKey);
  }

  void _onFocusChanged() {
    final focused = _focusNode.hasFocus;
    if (focused != _composerFocused && mounted) {
      setState(() => _composerFocused = focused);
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final atBottom = pos.maxScrollExtent - pos.pixels < 120;
    if (atBottom && (_showJumpToBottom || _unread > 0)) {
      setState(() {
        _showJumpToBottom = false;
        _unread = 0;
      });
    } else if (!atBottom && !_showJumpToBottom) {
      setState(() => _showJumpToBottom = true);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _scrollController.removeListener(_onScroll);
    _focusNode.dispose();
    _controller.dispose();
    _scrollController.dispose();
    _tts.stop();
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

  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (animated) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scrollController.jumpTo(target);
      }
      if (mounted && _unread > 0) setState(() => _unread = 0);
    });
  }

  void _trackNewMessages(int count) {
    if (count == _lastMessageCount) return;
    final grew = _lastMessageCount > 0 && count > _lastMessageCount;
    _lastMessageCount = count;
    if (grew) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        final pos = _scrollController.position;
        if (pos.maxScrollExtent - pos.pixels < 140) {
          _scrollToBottom();
        } else {
          setState(() {
            _unread += count;
            _showJumpToBottom = true;
          });
        }
      });
    } else if (_lastMessageCount <= 2) {
      _scrollToBottom(animated: false);
    }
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

  Future<void> _attachFile() async {
    final l10n = AppLocalizations.of(context);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['txt', 'md', 'csv', 'json'],
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: true).trim();
      if (text.isEmpty) return;
      final clipped = text.length > 12000
          ? '${text.substring(0, 12000)}\n…'
          : text;
      _controller.text = _controller.text.trim().isEmpty
          ? '${file.name}\n\n$clipped'
          : '${_controller.text}\n\n${file.name}\n\n$clipped';
      setState(() {});
      _focusNode.requestFocus();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizedError(l10n, 'file_read_failed'))),
      );
    }
  }

  Future<void> _voiceInput() async {
    final l10n = AppLocalizations.of(context);
    if (_transcribing) return;
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['mp3', 'wav', 'm4a', 'ogg', 'webm'],
    );
    if (file == null || !mounted) return;
    setState(() => _transcribing = true);
    try {
      final byok = ref.read(byokRepositoryProvider);
      final profile = await byok.getActiveProfile();
      if (profile == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.errorNoByokProfile)),
          );
        }
        return;
      }
      final key = await byok.readApiKey(profile.id);
      final bytes = await file.readAsBytes();
      final transcript = await ref
          .read(byokApiClientProvider)
          .transcribeAudio(
            profile: profile,
            apiKey: key,
            audioBytes: bytes,
            filename: file.name,
          );
      if (!mounted) return;
      if (transcript.trim().isNotEmpty) {
        _controller.text = _controller.text.trim().isEmpty
            ? transcript.trim()
            : '${_controller.text.trim()} ${transcript.trim()}';
        setState(() {});
        _focusNode.requestFocus();
      }
    } catch (e) {
      if (!mounted) return;
      final code = e is AppFailure ? e.code : 'stt_unavailable';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizedError(l10n, code))),
      );
    } finally {
      if (mounted) setState(() => _transcribing = false);
    }
  }

  Future<void> _copyMessage(String content) async {
    await Clipboard.setData(ClipboardData(text: content));
    await HapticFeedback.selectionClick();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).copiedMessage)),
    );
  }

  Future<void> _speakMessage(ChatMessageEntity message) async {
    if (_speakingMessageId == message.id) {
      await _stopSpeaking();
      return;
    }
    final locale = Localizations.localeOf(context).toLanguageTag();
    try {
      await _tts.stop();
      await _tts.setLanguage(locale.startsWith('ar') ? 'ar-SA' : 'en-US');
      await _tts.setSpeechRate(0.5);
      setState(() => _speakingMessageId = message.id);
      await _tts.speak(message.content);
    } catch (_) {
      if (mounted) setState(() => _speakingMessageId = null);
    }
  }

  Future<void> _stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
    if (mounted) setState(() => _speakingMessageId = null);
  }

  Future<void> _exportMessage(ChatMessageEntity message) async {
    final l10n = AppLocalizations.of(context);
    final contextLocale = Localizations.localeOf(context).languageCode;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.exportSheetTitle,
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.description_outlined, size: 16),
                    label: const Text('Markdown'),
                    onPressed: () => Navigator.of(sheetContext).pop('md'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                    label: const Text('PDF'),
                    onPressed: () => Navigator.of(sheetContext).pop('pdf'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    try {
      final title = message.content
          .split('\n')
          .firstWhere((l) => l.trim().isNotEmpty, orElse: () => 'answer')
          .replaceAll(RegExp(r'^[#*\->\s]+'), '')
          .trim();
      final bytes = choice == 'pdf'
          ? await buildMarkdownPdf(
              title: title.isEmpty ? 'answer' : title,
              markdown: message.content,
              rtl: contextLocale == 'ar',
            )
          : Uint8List.fromList(utf8.encode(message.content));
      final fileName = buildArtifactFileName(
        title: title.isEmpty ? 'answer' : title,
        extension: choice,
      );
      final result = await ref
          .read(externalExportManagerProvider)
          .writeFile(
            relativeFolder: 'QubitAgent/AgentChat',
            fileName: fileName,
            bytes: bytes,
            format: choice,
          );
      if (!mounted) return;
      final scheme = Theme.of(context).colorScheme;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.exportedTo(result.relativePath)),
          action: SnackBarAction(
            label: l10n.toolOpenAction,
            onPressed: () => ref
                .read(externalExportManagerProvider)
                .openFile(result.record.externalUri),
          ),
          backgroundColor: scheme.inverseSurface,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final code = e is AppFailure ? e.code : 'unknown';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizedError(l10n, code))),
      );
    }
  }

  Future<void> _showModelPicker() async {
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
    setState(() => _modelFuture = _loadActiveModel());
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
    setState(() => _modelFuture = _loadActiveModel());
    await ref.read(chatControllerProvider.notifier).retry(assistantId);
  }

  Widget _buildModelPill(AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<(ByokProfile?, bool)>(
      future: _modelFuture,
      builder: (context, snapshot) {
        final profile = snapshot.data?.$1;
        final hasKey = snapshot.data?.$2 ?? false;
        final label = profile == null
            ? l10n.noModelsAvailable
            : (profile.defaultTextModel ?? profile.displayName);
        return Tooltip(
          message: l10n.modelLabel,
          child: Material(
            color: scheme.onSurface.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _showModelPicker,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 10, 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      hasKey ? Icons.key : Icons.key_off_outlined,
                      size: 14,
                      color: hasKey
                          ? scheme.onSurfaceVariant
                          : scheme.error,
                    ),
                    const SizedBox(width: 5),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 190),
                      child: Text(
                        profile == null ? label : '$label · ${hasKey ? l10n.apiKeyHealthy : l10n.noApiKeySet}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      Icons.expand_more,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGroundingMeter(
    ChatState state,
    AppLocalizations l10n,
  ) {
    if (!_isNotebook) return const SizedBox.shrink();
    final sourceCount =
        ref.watch(sourceListProvider(widget.notebookId!)).asData?.value.length ??
        0;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(9, 4, 9, 4),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.onSurface.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.track_changes, size: 13, color: scheme.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(
            '${l10n.contextMeterLabel}: ${l10n.contextMeterValue(sourceCount)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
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
            loading: () => const Padding(
              padding: EdgeInsetsDirectional.fromSTEB(12, 16, 12, 0),
              child: GlassShimmerList(count: 4, height: 96),
            ),
            error: (e, st) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 36,
                      color: scheme.error,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      localizedError(l10n, e is AppFailure ? e.code : 'unknown'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: () => ref.invalidate(chatControllerProvider),
                          icon: const Icon(Icons.refresh, size: 16),
                          label: Text(l10n.errorTurnRetry),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.push('/settings/byok'),
                          icon: const Icon(Icons.key_outlined, size: 16),
                          label: Text(l10n.checkKeyAction),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            data: (state) {
              final mismatched =
                  _isNotebook && state.notebookId != widget.notebookId;
              final generalMismatch =
                  !_isNotebook &&
                  (state.scope != 'general' || state.sessionId == null);
              if (mismatched || generalMismatch) {
                return const Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(12, 16, 12, 0),
                  child: GlassShimmerList(count: 4, height: 96),
                );
              }
              if (state.messages.isEmpty) {
                return _EmptyChat(
                  isNotebook: _isNotebook,
                  onStarter: (prompt) {
                    _controller.text = prompt;
                    _send();
                  },
                );
              }
              _trackNewMessages(state.messages.length);
              return Stack(
                children: [
                  ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 28),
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
                                builder: (context, ref, _) =>
                                    StreamingAnswerTile(
                                      text: ref.watch(streamingTextProvider),
                                      trace: message.toolTrace,
                                      citations: message.citations,
                                      onCitationTap: (c) =>
                                          showCitationInspector(context, ref, c),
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
                                onCheckKey: () => context.push('/settings/byok'),
                                onCitationTap: (c) =>
                                    showCitationInspector(context, ref, c),
                              )
                            else
                              GroundedMessageTile(
                                message: message,
                                onCitationTap: (c) =>
                                    showCitationInspector(context, ref, c),
                                onCopy: () => _copyMessage(message.content),
                                onRegenerate: state.isStreaming
                                    ? null
                                    : () => ref
                                          .read(
                                            chatControllerProvider.notifier,
                                          )
                                          .retry(message.id),
                                onBranch: state.isStreaming
                                    ? null
                                    : () => ref
                                          .read(
                                            chatControllerProvider.notifier,
                                          )
                                          .forkFromMessage(message.id),
                                onExport: () => _exportMessage(message),
                                onSpeak: () => _speakMessage(message),
                                onStopSpeak: _stopSpeaking,
                                isSpeaking: _speakingMessageId == message.id,
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (_showJumpToBottom || _unread > 0)
                    Positioned(
                      bottom: 10,
                      right: Directionality.of(context) == TextDirection.rtl
                          ? 12
                          : null,
                      left: Directionality.of(context) == TextDirection.rtl
                          ? null
                          : 12,
                      child: Material(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.9,
                        ),
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _scrollToBottom(),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              8,
                              7,
                              10,
                              7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.arrow_downward, size: 16),
                                if (_unread > 0) ...[
                                  const SizedBox(width: 5),
                                  Text(
                                    '$_unread',
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        if (chatAsync.asData?.value.isStreaming ?? false)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 4),
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 6),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: scheme.onSurface.withValues(alpha: 0.08),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 1.8),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      (chatAsync.asData?.value.messages.isNotEmpty ?? false)
                          ? '${l10n.agentPlanTitle} · ${l10n.agentThinking}'
                          : l10n.agentThinking,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (chatAsync.asData?.value.isStreaming ?? false)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      tooltip: l10n.cancel,
                      icon: const Icon(Icons.stop_circle_outlined, size: 18),
                      onPressed: () => ref
                          .read(chatControllerProvider.notifier)
                          .cancelStreaming(),
                    ),
                ],
              ),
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
                  borderRadius: BorderRadius.circular(
                    _composerFocused ? 26 : 30,
                  ),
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
                padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 6, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isNotebook && chatAsync.asData?.value != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _buildGroundingPill(
                              chatAsync.asData!.value,
                              l10n,
                            ),
                            _buildGroundingMeter(
                              chatAsync.asData!.value,
                              l10n,
                            ),
                          ],
                        ),
                      ),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        IconButton(
                          tooltip: l10n.addSource,
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.attach_file, size: 20),
                          onPressed: _attachFile,
                        ),
                        IconButton(
                          tooltip: l10n.speakMessage,
                          visualDensity: VisualDensity.compact,
                          icon: _transcribing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.mic_none, size: 20),
                          onPressed: _transcribing ? null : _voiceInput,
                        ),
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
                                4,
                                10,
                                4,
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
                    if (_isNotebook) const SizedBox(height: 4),
                    if (_isNotebook)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: _buildModelPill(l10n),
                        ),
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
  const _EmptyChat({required this.isNotebook, required this.onStarter});

  final bool isNotebook;
  final ValueChanged<String> onStarter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final starters = isNotebook
        ? [
            l10n.starterNotebookKeyPoints,
            l10n.starterNotebookQuiz,
            l10n.starterNotebookExplain,
          ]
        : [
            l10n.starterExplainConcept,
            l10n.starterDraftPlan,
            l10n.starterSummarizeText,
          ];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 24, 24, 24),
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
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final starter in starters)
                  ActionChip(
                    avatar: const Icon(Icons.auto_awesome_outlined, size: 15),
                    label: Text(
                      starter,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => onStarter(starter),
                  ),
              ],
            ),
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
    required this.onCheckKey,
    required this.onCitationTap,
  });

  final ChatMessageEntity message;
  final VoidCallback onRetry;
  final VoidCallback onContinue;
  final VoidCallback onSwitchModel;
  final VoidCallback onCheckKey;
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
          onCheckKey: onCheckKey,
        ),
      ],
    );
  }
}
