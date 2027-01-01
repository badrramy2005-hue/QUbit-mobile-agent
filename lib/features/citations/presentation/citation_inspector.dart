import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../core/utils/bidi.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../chat/domain/chat_entities.dart';

Future<void> showCitationInspector(
  BuildContext context,
  WidgetRef ref,
  CitationEntity citation,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (context) => CitationInspectorSheet(citation: citation, ref: ref),
  );
}

class CitationInspectorSheet extends ConsumerStatefulWidget {
  const CitationInspectorSheet({
    super.key,
    required this.citation,
    required this.ref,
  });

  final CitationEntity citation;
  final WidgetRef ref;

  @override
  ConsumerState<CitationInspectorSheet> createState() =>
      _CitationInspectorSheetState();
}

class _CitationInspectorSheetState
    extends ConsumerState<CitationInspectorSheet> {
  CitationDetails? _details;
  List<String> _chunks = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    CitationDetails? details;
    var chunks = const <String>[];
    try {
      details = await ref
          .read(chatRepositoryProvider)
          .getCitationDetails(
            widget.citation.sourceId,
            widget.citation.chunkId,
          );
      chunks = await ref
          .read(sourceRepositoryProvider)
          .getChunkContents(widget.citation.sourceId);
    } catch (_) {
      // Fall back to the citation's stored snippet when the source is gone.
    }
    if (!mounted) return;
    setState(() {
      _details = details;
      _chunks = chunks;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final citation = widget.citation;
    final details = _details;
    final title = details?.sourceTitle ?? '';
    final locator = details?.locatorLabel ?? '';
    final quote = (details?.quoteSnippet ?? citation.quoteSnippet).trim();
    final rest = _chunks.where((c) => c.trim() != quote).toList();

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            color: (isDark ? const Color(0xFF0B0B0E) : Colors.white).withValues(
              alpha: 0.94,
            ),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(28),
            ),
            border: Border.all(
              color: scheme.onSurface.withValues(alpha: 0.10),
            ),
          ),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.86,
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: scheme.onSurface.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.format_quote_outlined,
                          size: 20,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.citationInspectorTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.close,
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                      ],
                    ),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 36),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (title.isNotEmpty) ...[
                                Text(
                                  l10n.sourceLabel,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isolateBidi(title),
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: 10),
                              ],
                              if (locator.isNotEmpty) ...[
                                Text(
                                  l10n.locatorLabel,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isolateBidi(locator),
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 10),
                              ],
                              if (quote.isNotEmpty) ...[
                                Text(
                                  l10n.citationHighlighted,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsetsDirectional.all(12),
                                  decoration: BoxDecoration(
                                    color: scheme.tertiaryContainer.withValues(
                                      alpha: 0.85,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: scheme.tertiary.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: SelectableText(
                                    isolateBidi(quote),
                                    style: theme.textTheme.bodyMedium
                                        ?.copyWith(
                                          color: scheme.onTertiaryContainer,
                                          height: 1.45,
                                        ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                              ],
                              if (rest.isNotEmpty) ...[
                                Text(
                                  l10n.sourcePreviewTitle,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                for (var i = 0; i < rest.length; i++)
                                  Container(
                                    margin: const EdgeInsetsDirectional.only(
                                      bottom: 8,
                                    ),
                                    padding: const EdgeInsetsDirectional.all(10),
                                    decoration: BoxDecoration(
                                      color: scheme.surfaceContainerHighest
                                          .withValues(alpha: 0.45),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: scheme.onSurface.withValues(
                                          alpha: 0.07,
                                        ),
                                      ),
                                    ),
                                    child: SelectableText(
                                      isolateBidi(rest[i]),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(height: 1.45),
                                    ),
                                  ),
                              ] else if (quote.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 18,
                                  ),
                                  child: Text(
                                    l10n.noSourcesForCitation,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
