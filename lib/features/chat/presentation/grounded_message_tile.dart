import 'package:flutter/material.dart';

import '../../../shared/widgets/citation_chip.dart';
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
    final theme = Theme.of(context);
    final sorted = [...citations]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final markers = uniqueMarkersInOrder(text);
    final byMarker = <int, CitationEntity>{};
    for (var i = 0; i < markers.length && i < sorted.length; i++) {
      byMarker[markers[i]] = sorted[i];
    }

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in _markerPattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      final marker = int.parse(match.group(1)!);
      final citation = byMarker[marker];
      if (citation != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: CitationChip(
              marker: marker,
              onTap: () => onCitationTap(citation),
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: match.group(0)));
      }
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return Text.rich(
      TextSpan(children: spans),
      style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
    );
  }
}

class GroundedMessageTile extends StatelessWidget {
  const GroundedMessageTile({
    super.key,
    required this.message,
    required this.onCitationTap,
  });

  final ChatMessageEntity message;
  final ValueChanged<CitationEntity> onCitationTap;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: ValueKey('assistant_turn_${message.id}'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsetsDirectional.all(12),
        decoration: BoxDecoration(
          color: Theme.of(
            context,
          ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final entry in message.toolTrace)
              ToolPill(entry: entry),
            GroundedMessageContent(
              text: message.content,
              citations: message.citations,
              onCitationTap: onCitationTap,
            ),
          ],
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
  });

  final String text;
  final List<ToolTraceEntry> trace;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsetsDirectional.all(12),
        decoration: BoxDecoration(
          color: Theme.of(
            context,
          ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final entry in trace) ToolPill(entry: entry),
            RepaintBoundary(
              child: Text(
                text.isEmpty ? '…' : text,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
