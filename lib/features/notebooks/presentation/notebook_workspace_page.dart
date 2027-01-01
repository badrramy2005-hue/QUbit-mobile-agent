import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/glass_scaffold.dart';
import '../../chat/application/chat_controller.dart';
import '../../chat/domain/chat_entities.dart';
import '../../chat/presentation/chat_pane.dart';
import '../../citations/presentation/citation_inspector.dart';
import '../../sources/presentation/sources_pane.dart';
import '../../studio/domain/studio_models.dart';
import '../../studio/presentation/studio_pane.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/floating_glass_button.dart';

class NotebookWorkspacePage extends ConsumerWidget {
  const NotebookWorkspacePage({super.key, required this.notebookId});

  final String notebookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final summariesAsync = ref.watch(notebookSummariesProvider);

    return summariesAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, st) => GlassScaffold(
        showBack: true,
        body: Center(child: Text(l10n.errorUnknown)),
      ),
      data: (summaries) {
        final notebook = summaries
            .where((n) => n.id == notebookId)
            .firstOrNull;
        if (notebook == null) {
          return GlassScaffold(
            showBack: true,
            body: Center(child: Text(l10n.notebookNotFound)),
          );
        }
        return AdaptiveScaffold(
          title: notebook.title,
          actions: [
            FloatingGlassButton(
              icon: Icons.bookmarks_outlined,
              tooltip: l10n.notesAndCitations,
              onPressed: () => _showNotesAndCitations(
                context,
                ref,
                l10n,
                notebookId,
              ),
            ),
          ],
          sourcesPane: SourcesPane(notebookId: notebookId),
          chatPane: ChatPane(
            key: ValueKey('chat_$notebookId'),
            notebookId: notebookId,
          ),
          studioPane: StudioPane(notebookId: notebookId),
        );
      },
    );
  }
}

void _showNotesAndCitations(
  BuildContext context,
  WidgetRef ref,
  AppLocalizations l10n,
  String notebookId,
) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      return Consumer(
        builder: (context, ref, _) {
          final chatState = ref.watch(chatControllerProvider).asData?.value;
          final citations = <CitationEntity>[];
          if (chatState != null) {
            for (final message in chatState.messages) {
              citations.addAll(message.citations);
            }
          }
          final artifacts =
              ref.watch(studioArtifactsProvider(notebookId)).asData?.value ??
              const <StudioArtifact>[];
          final pinnedNotes = artifacts
              .where(
                (a) =>
                    a.type == 'note' &&
                    NoteArtifact.fromJson(a.payload ?? const {}).pinned,
              )
              .toList();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.notesAndCitations,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  if (pinnedNotes.isEmpty)
                    Text(
                      l10n.pinnedNotesEmpty,
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  else
                    for (final note in pinnedNotes)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.push_pin),
                        title: Text(
                          note.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          NoteArtifact.fromJson(
                            note.payload ?? const {},
                          ).content,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () =>
                            showArtifactViewer(context, ref, note),
                      ),
                  if (citations.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: citations
                            .map(
                              (citation) => ListTile(
                                leading: const Icon(Icons.format_quote),
                                title: Text(
                                  citation.quoteSnippet,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () => showCitationInspector(
                                  context,
                                  ref,
                                  citation,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
