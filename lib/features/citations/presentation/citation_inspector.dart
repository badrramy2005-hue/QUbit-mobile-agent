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
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => CitationInspectorSheet(citation: citation, ref: ref),
  );
}

class CitationInspectorSheet extends StatelessWidget {
  const CitationInspectorSheet({
    super.key,
    required this.citation,
    required this.ref,
  });

  final CitationEntity citation;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 24),
        child: FutureBuilder<CitationDetails?>(
          future: ref
              .read(chatRepositoryProvider)
              .getCitationDetails(citation.sourceId, citation.chunkId),
          builder: (context, snapshot) {
            final details = snapshot.data;
            final title = details?.sourceTitle ?? '';
            final locator = details?.locatorLabel ?? '';
            final quote = details?.quoteSnippet ?? citation.quoteSnippet;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.citationInspectorTitle,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.sourceLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(title, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 12),
                Text(
                  l10n.locatorLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(locator, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 12),
                Text(
                  l10n.quoteLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsetsDirectional.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isolateBidi(quote),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
