import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/tool_call_parser.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/glass_markdown.dart';
import '../../../shared/widgets/tool_pill.dart';
import '../domain/chat_entities.dart';
import '../domain/tool_trace.dart';

final RegExp _markerPattern = RegExp(r'\[(\d+)\]');

List<int> uniqueMarkersInOrder(String text) {
  final seen = <int>{};
  final result = <int>[];
  for (final match in _markerPattern.allMatches(text)) {
    final marker = int.parse(match.group(1)!);
    if (seen.add(marker)) result.add(marker);
  }
  return result;
}

class GroundedMessageContent extends StatelessWidget {
  const GroundedMessageContent({
    super.key,
    required this.text,
    required this.citations,
    required this.onCitationTap,
  });

  final String text;
  final List<CitationEntity> citations;
  final ValueChanged<CitationEntity> onCitationTap;

  @override
  Widget build(BuildContext context) {
    final sorted = [...citations]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    return GlassMarkdown(
      text: stripToolCalls(text),
      citations: sorted,
      onCitationTap: onCitationTap,
    );
  }
}

class GroundedMessageTile extends StatelessWidget {
  const GroundedMessageTile({
    super.key,
    required this.message,
    required this.onCitationTap,
    this.onCopy,
    this.onRegenerate,
    this.onBranch,
    this.onExport,
    this.onSpeak,
    this.onStopSpeak,
    this.isSpeaking = false,
  });

  final ChatMessageEntity message;
  final ValueChanged<CitationEntity> onCitationTap;
  final VoidCallback? onCopy;
  final VoidCallback? onRegenerate;
  final VoidCallback? onBranch;
  final VoidCallback? onExport;
  final VoidCallback? onSpeak;
  final VoidCallback? onStopSpeak;
  final bool isSpeaking;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return RepaintBoundary(
      key: ValueKey('assistant_turn_${message.id}'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsetsDirectional.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: scheme.onSurface.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final entry in message.toolTrace) ToolPill(entry: entry),
            GroundedMessageContent(
              text: message.content,
              citations: message.citations,
              onCitationTap: onCitationTap,
            ),
            if (message.content.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 2,
                runSpacing: 2,
                children: [
                  _MessageAction(
                    icon: Icons.copy_outlined,
                    tooltip: l10n.copyMessage,
                    onTap: onCopy ??
                        () async {
                          await Clipboard.setData(
                            ClipboardData(text: message.content),
                          );
                          await HapticFeedback.selectionClick();
                        },
                  ),
                  if (onRegenerate != null)
                    _MessageAction(
                      icon: Icons.refresh,
                      tooltip: l10n.errorTurnRetry,
                      onTap: onRegenerate!,
                    ),
                  if (onBranch != null)
                    _MessageAction(
                      icon: Icons.call_split,
                      tooltip: l10n.branchCopy,
                      onTap: onBranch!,
                    ),
                  if (onExport != null)
                    _MessageAction(
                      icon: Icons.file_download_outlined,
                      tooltip: l10n.exportSheetTitle,
                      onTap: onExport!,
                    ),
                  if (onSpeak != null)
                    _MessageAction(
                      icon: isSpeaking ? Icons.stop : Icons.volume_up_outlined,
                      tooltip: isSpeaking
                          ? l10n.stopSpeaking
                          : l10n.speakMessage,
                      onTap: isSpeaking ? (onStopSpeak ?? onSpeak!) : onSpeak!,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageAction extends StatelessWidget {
  const _MessageAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(
              icon,
              size: 16,
              color: scheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
        ),
      ),
    );
  }
}

class StreamingAnswerTile extends StatelessWidget {
  const StreamingAnswerTile({
    super.key,
    required this.text,
    this.trace = const [],
    this.citations = const [],
    this.onCitationTap,
  });

  final String text;
  final List<ToolTraceEntry> trace;
  final List<CitationEntity> citations;
  final ValueChanged<CitationEntity>? onCitationTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final visible = displayTextForStreaming(text);
    return RepaintBoundary(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsetsDirectional.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: scheme.onSurface.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final entry in trace) ToolPill(entry: entry),
            if (trace.isEmpty || visible.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.agentThinking,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            if (visible.isNotEmpty)
              RepaintBoundary(
                child: GlassMarkdown(
                  text: visible,
                  citations: citations,
                  onCitationTap: onCitationTap,
                  isStreaming: true,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
