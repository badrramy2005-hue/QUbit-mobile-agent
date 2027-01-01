import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/bidi.dart';
import '../../features/chat/domain/chat_entities.dart';
import '../../l10n/generated/app_localizations.dart';
import 'citation_chip.dart';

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

/// Pure-Flutter Markdown renderer used in chat bubbles and artifact previews.
/// Supports headings, paragraphs, bullet/numbered lists, blockquotes, tables,
/// fenced code blocks (with language label, wrap toggle and copy), inline
/// bold/italic/code/links and tappable source citation chips. Each block gets
/// its own Directionality so Arabic and English never scramble one another.
class GlassMarkdown extends StatelessWidget {
  const GlassMarkdown({
    super.key,
    required this.text,
    this.citations = const [],
    this.onCitationTap,
    this.isStreaming = false,
    this.baseStyle,
    this.selectable = false,
  });

  final String text;
  final List<CitationEntity> citations;
  final ValueChanged<CitationEntity>? onCitationTap;
  final bool isStreaming;
  final TextStyle? baseStyle;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = baseStyle ??
        theme.textTheme.bodyMedium?.copyWith(height: 1.55) ??
        const TextStyle(height: 1.55);
    final sorted = [...citations]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final markers = uniqueMarkersInOrder(text);
    final byMarker = <int, CitationEntity>{};
    for (var i = 0; i < markers.length && i < sorted.length; i++) {
      byMarker[markers[i]] = sorted[i];
    }
    final blocks = _parseBlocks(text);
    if (blocks.isEmpty) {
      return Text(
        isStreaming ? '…' : '',
        style: style,
        textDirection: detectTextDirection(text),
      );
    }
    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      final isLast = i == blocks.length - 1;
      children.add(
        Padding(
          padding: EdgeInsetsDirectional.only(
            bottom: block is _ParagraphBlock ? 8 : 6,
          ),
          child: _buildBlock(
            context,
            block,
            style,
            byMarker,
            trailingCursor: isStreaming && isLast,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildBlock(
    BuildContext context,
    _MarkdownBlock block,
    TextStyle style,
    Map<int, CitationEntity> byMarker, {
    required bool trailingCursor,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (block is _CodeBlock) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: _CodeBlockView(language: block.language, code: block.code),
      );
    }
    if (block is _TableBlock) {
      return Directionality(
        textDirection: detectTextDirection(block.rawText),
        child: _TableView(block: block),
      );
    }
    if (block is _HeadingBlock) {
      final headingStyle = switch (block.level) {
        1 => theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        2 => theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        _ => theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      };
      return _directionWrapper(
        block.text,
        _richText(
          context,
          block.text,
          headingStyle ?? style,
          byMarker,
          trailingCursor: trailingCursor,
          selectable: selectable,
        ),
      );
    }
    if (block is _QuoteBlock) {
      return _directionWrapper(
        block.text,
        Container(
          width: double.infinity,
          padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: scheme.onSurface.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: BorderDirectional(
              start: BorderSide(
                color: scheme.onSurface.withValues(alpha: 0.28),
                width: 3,
              ),
            ),
          ),
          child: _richText(
            context,
            block.text,
            style.copyWith(color: scheme.onSurfaceVariant),
            byMarker,
            trailingCursor: trailingCursor,
            selectable: selectable,
          ),
        ),
      );
    }
    if (block is _DividerBlock) {
      return Divider(color: scheme.onSurface.withValues(alpha: 0.10));
    }
    if (block is _ListBlock) {
      return Directionality(
        textDirection: detectTextDirection(block.rawText),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < block.items.length; i++)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 26,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(top: 1),
                        child: Text(
                          block.ordered ? '${i + 1}.' : '•',
                          style: style.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _richText(
                        context,
                        block.items[i],
                        style,
                        byMarker,
                        trailingCursor:
                            trailingCursor && i == block.items.length - 1,
                        selectable: selectable,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    final paragraph = block as _ParagraphBlock;
    return _directionWrapper(
      paragraph.text,
      _richText(
        context,
        paragraph.text,
        style,
        byMarker,
        trailingCursor: trailingCursor,
        selectable: selectable,
      ),
    );
  }

  Widget _directionWrapper(String text, Widget child) {
    return Directionality(
      textDirection: detectTextDirection(text),
      child: SizedBox(width: double.infinity, child: child),
    );
  }

  Widget _richText(
    BuildContext context,
    String source,
    TextStyle style,
    Map<int, CitationEntity> byMarker, {
    required bool trailingCursor,
    required bool selectable,
  }) {
    final spans = _inlineSpans(
      context,
      source,
      style,
      byMarker,
      trailingCursor: trailingCursor,
    );
    if (selectable) {
      return SelectableText.rich(TextSpan(children: spans), style: style);
    }
    return Text.rich(TextSpan(children: spans), style: style);
  }

  List<InlineSpan> _inlineSpans(
    BuildContext context,
    String source,
    TextStyle style,
    Map<int, CitationEntity> byMarker, {
    required bool trailingCursor,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final spans = <InlineSpan>[];
    final pattern = RegExp(
      r'\*\*([^*]+)\*\*|__([^_]+)__|(?<!\*)\*([^*\n]+)\*(?!\*)|(?<!_)_([^_\n]+)_(?!_)|`([^`]+)`|\[([^\]]+)\]\(([^)]+)\)|\[(\d+)\]',
    );
    var cursor = 0;
    for (final match in pattern.allMatches(source)) {
      if (match.start > cursor) {
        final plain = source.substring(cursor, match.start);
        spans.add(TextSpan(text: plain));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') || token.startsWith('__')) {
        final content = match.group(1) ?? match.group(2) ?? '';
        spans.add(
          TextSpan(
            text: content,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      } else if (token.startsWith('`')) {
        final code = match.group(5) ?? '';
        spans.add(
          TextSpan(
            text: isolateBidi(code),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: (style.fontSize ?? 14) * 0.92,
              backgroundColor: scheme.onSurface.withValues(alpha: 0.08),
            ),
          ),
        );
      } else if (token.startsWith('[') && match.group(6) != null) {
        final label = match.group(6)!;
        spans.add(
          TextSpan(
            text: isolateBidi(label),
            style: TextStyle(
              color: scheme.primary,
              decoration: TextDecoration.underline,
              decorationColor: scheme.primary,
            ),
          ),
        );
      } else if (match.group(8) != null) {
        final marker = int.parse(match.group(8)!);
        final citation = byMarker[marker];
        if (citation != null && onCitationTap != null) {
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: CitationChip(
                marker: marker,
                onTap: () => onCitationTap!(citation),
              ),
            ),
          );
        } else {
          spans.add(TextSpan(text: match.group(0)));
        }
      } else {
        // Single *italic* or _italic_.
        final content = match.group(3) ?? match.group(4) ?? '';
        spans.add(
          TextSpan(
            text: isolateBidi(content),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      }
      cursor = match.end;
    }
    if (cursor < source.length) {
      final tail = source.substring(cursor);
      final trimmed = tail.replaceAll(RegExp(r'^#{1,6}\s+'), '');
      spans.add(TextSpan(text: trimmed));
    }
    if (trailingCursor) {
      spans.add(const WidgetSpan(child: _BlinkingCursor()));
    }
    return spans;
  }
}

class _BlinkingCursor extends StatefulWidget {
  const _BlinkingCursor();

  @override
  State<_BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<_BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return FadeTransition(
      opacity: Tween<double>(begin: 0.2, end: 1).animate(_controller),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 2),
        child: Container(
          width: 2,
          height: 16,
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

class _CodeBlockView extends StatefulWidget {
  const _CodeBlockView({required this.language, required this.code});

  final String language;
  final String code;

  @override
  State<_CodeBlockView> createState() => _CodeBlockViewState();
}

class _CodeBlockViewState extends State<_CodeBlockView> {
  bool _wrap = false;
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copied = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final label = widget.language.trim().isEmpty ? 'code' : widget.language;
    final codeStyle = TextStyle(
      fontFamily: 'monospace',
      fontSize: 12.5,
      height: 1.5,
      color: scheme.onSurface,
    );
    final child = _wrap
        ? Text(widget.code, style: codeStyle)
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Text(widget.code, style: codeStyle),
          );
    return Container(
      width: double.infinity,
      margin: const EdgeInsetsDirectional.only(bottom: 4),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.onSurface.withValues(alpha: 0.09)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
            color: scheme.onSurface.withValues(alpha: 0.04),
            child: Row(
              children: [
                Icon(Icons.code, size: 14, color: scheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _wrap = !_wrap),
                  child: Text(_wrap ? l10n.markdownNoWrap : l10n.markdownWrap),
                ),
                TextButton.icon(
                  onPressed: _copy,
                  icon: Icon(
                    _copied ? Icons.check : Icons.copy_outlined,
                    size: 14,
                  ),
                  label: Text(_copied ? l10n.copiedMessage : l10n.markdownCopy),
                ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(12), child: child),
        ],
      ),
    );
  }
}

class _TableView extends StatelessWidget {
  const _TableView({required this.block});

  final _TableBlock block;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (block.rows.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder.all(
          color: scheme.onSurface.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        children: [
          for (var r = 0; r < block.rows.length; r++)
            TableRow(
              decoration: r == 0
                  ? BoxDecoration(
                      color: scheme.onSurface.withValues(alpha: 0.06),
                    )
                  : null,
              children: [
                for (final cell in block.rows[r])
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Text(
                      cell.replaceAll(RegExp(r'\*\*([^*]+)\*\*'), r'$1'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: r == 0 ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

sealed class _MarkdownBlock {
  const _MarkdownBlock();
}

class _ParagraphBlock extends _MarkdownBlock {
  const _ParagraphBlock(this.text);
  final String text;
}

class _HeadingBlock extends _MarkdownBlock {
  const _HeadingBlock(this.level, this.text);
  final int level;
  final String text;
}

class _ListBlock extends _MarkdownBlock {
  _ListBlock({required this.ordered, required this.items, required this.rawText});
  final bool ordered;
  final List<String> items;
  final String rawText;
}

class _QuoteBlock extends _MarkdownBlock {
  const _QuoteBlock(this.text);
  final String text;
}

class _CodeBlock extends _MarkdownBlock {
  const _CodeBlock(this.language, this.code);
  final String language;
  final String code;
}

class _TableBlock extends _MarkdownBlock {
  _TableBlock(this.rows, this.rawText);
  final List<List<String>> rows;
  final String rawText;
}

class _DividerBlock extends _MarkdownBlock {
  const _DividerBlock();
}

List<_MarkdownBlock> _parseBlocks(String source) {
  final normalized = source.replaceAll('\r\n', '\n');
  final lines = normalized.split('\n');
  final blocks = <_MarkdownBlock>[];
  var i = 0;
  final paragraph = <String>[];
  List<String>? listItems;
  bool listOrdered = false;

  void flushParagraph() {
    if (paragraph.isEmpty) return;
    blocks.add(_ParagraphBlock(paragraph.join('\n').trim()));
    paragraph.clear();
  }

  void flushList() {
    if (listItems == null || listItems!.isEmpty) {
      listItems = null;
      return;
    }
    blocks.add(
      _ListBlock(
        ordered: listOrdered,
        items: List.of(listItems!),
        rawText: listItems!.join('\n'),
      ),
    );
    listItems = null;
  }

  while (i < lines.length) {
    final line = lines[i];
    final trimmed = line.trim();

    // Fenced code block.
    final fence = RegExp(r'^```([a-zA-Z0-9_+-]*)\s*$').firstMatch(trimmed);
    if (fence != null) {
      flushParagraph();
      flushList();
      final language = fence.group(1) ?? '';
      final codeLines = <String>[];
      i++;
      while (i < lines.length && lines[i].trim() != '```') {
        codeLines.add(lines[i]);
        i++;
      }
      if (i < lines.length) i++;
      blocks.add(_CodeBlock(language, codeLines.join('\n')));
      continue;
    }

    // Table.
    if (trimmed.startsWith('|') &&
        i + 1 < lines.length &&
        RegExp(r'^\s*\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?\s*$')
            .hasMatch(lines[i + 1])) {
      flushParagraph();
      flushList();
      final tableLines = <String>[line, lines[i + 1]];
      i += 2;
      while (i < lines.length && lines[i].trim().startsWith('|')) {
        tableLines.add(lines[i]);
        i++;
      }
      blocks.add(_TableBlock(_parseTable(tableLines), tableLines.join('\n')));
      continue;
    }

    if (trimmed.isEmpty) {
      flushParagraph();
      flushList();
      i++;
      continue;
    }

    if (RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
      flushParagraph();
      flushList();
      blocks.add(const _DividerBlock());
      i++;
      continue;
    }

    final heading = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(trimmed);
    if (heading != null) {
      flushParagraph();
      flushList();
      blocks.add(
        _HeadingBlock(heading.group(1)!.length, heading.group(2)!.trim()),
      );
      i++;
      continue;
    }

    if (trimmed.startsWith('> ')) {
      flushParagraph();
      flushList();
      final quoteLines = <String>[];
      while (i < lines.length && lines[i].trim().startsWith('> ')) {
        quoteLines.add(lines[i].trim().substring(2));
        i++;
      }
      blocks.add(_QuoteBlock(quoteLines.join(' ')));
      continue;
    }

    final bullet = RegExp(r'^[-*+]\s+(.+)$').firstMatch(trimmed);
    final ordered = RegExp(r'^(\d+)[.)]\s+(.+)$').firstMatch(trimmed);
    if (bullet != null || ordered != null) {
      flushParagraph();
      final isOrdered = ordered != null;
      if (listItems != null && listOrdered != isOrdered) flushList();
      listOrdered = isOrdered;
      listItems ??= <String>[];
      listItems!.add(
        (isOrdered ? ordered.group(2)! : bullet!.group(1)!)
            .replaceFirst(RegExp(r'^\[[ xX]\]\s*'), ''),
      );
      i++;
      continue;
    }

    flushList();
    paragraph.add(trimmed);
    i++;
  }
  flushParagraph();
  flushList();
  return blocks;
}

List<List<String>> _parseTable(List<String> lines) {
  final rows = <List<String>>[];
  for (var i = 0; i < lines.length; i++) {
    if (i == 1) continue; // separator row
    final trimmed = lines[i].trim();
    final inner = trimmed.startsWith('|') ? trimmed.substring(1) : trimmed;
    final withoutTrail = inner.endsWith('|')
        ? inner.substring(0, inner.length - 1)
        : inner;
    rows.add(withoutTrail.split('|').map((c) => c.trim()).toList());
  }
  return rows;
}
