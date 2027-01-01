import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/di/providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/glass_scaffold.dart';
import '../../../shared/widgets/glass_side_bar.dart';
import '../../../shared/widgets/stagger_entrance.dart';
import '../../notebooks/domain/notebook_summary.dart';

/// Notebooks (Study Hub) library — Mode B entry.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  String _query = '';

  Future<void> _createNotebook() async {
    final l10n = AppLocalizations.of(context);
    final result = await showDialog<_NotebookFormResult>(
      context: context,
      builder: (context) => const _NotebookFormDialog(),
    );
    if (result == null) return;
    try {
      await ref
          .read(notebookRepositoryProvider)
          .create(title: result.title, description: result.description);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errorUnknown)));
      }
    }
  }

  Future<void> _editNotebook(NotebookSummary notebook) async {
    final l10n = AppLocalizations.of(context);
    final result = await showDialog<_NotebookFormResult>(
      context: context,
      builder: (context) => _NotebookFormDialog(
        initialTitle: notebook.title,
        initialDescription: notebook.description,
      ),
    );
    if (result == null) return;
    try {
      await ref
          .read(notebookRepositoryProvider)
          .update(
            id: notebook.id,
            title: result.title,
            description: result.description,
          );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errorUnknown)));
      }
    }
  }

  Future<void> _deleteNotebook(NotebookSummary notebook) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteNotebookTitle),
        content: Text(l10n.deleteNotebookMessage(notebook.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(notebookRepositoryProvider).delete(notebook.id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errorUnknown)));
      }
    }
  }

  Future<void> _toggleArchive(NotebookSummary notebook) async {
    try {
      await ref
          .read(notebookRepositoryProvider)
          .setArchived(notebook.id, !notebook.isArchived);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).errorUnknown)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final summariesAsync = ref.watch(notebookSummariesProvider);

    return GlassScaffold(
      title: l10n.notebooksStudyHub,
      drawer: const GlassSideBar(),
      floatingBottom: _NewNotebookPill(onPressed: _createNotebook),
      body: summariesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text(l10n.errorUnknown)),
        data: (summaries) {
          if (summaries.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(28, 96, 28, 120),
                child: Text(
                  l10n.emptyNotebooks,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            );
          }
          final query = _query.trim().toLowerCase();
          final filtered = query.isEmpty
              ? summaries
              : summaries
                    .where(
                      (n) =>
                          n.title.toLowerCase().contains(query) ||
                          (n.description?.toLowerCase().contains(query) ??
                              false),
                    )
                    .toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 76, 16, 10),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: l10n.searchNotebooks,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    isDense: true,
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          l10n.noMatches,
                          style: theme.textTheme.bodyMedium,
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final columns = width >= 1200
                              ? 4
                              : width >= 820
                              ? 3
                              : width >= 560
                              ? 2
                              : 1;
                          return GridView.builder(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              16,
                              4,
                              16,
                              110,
                            ),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisExtent: 156,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                ),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final notebook = filtered[index];
                              return StaggerEntrance(
                                index: index,
                                child: _NotebookCard(
                                  notebook: notebook,
                                  onOpen: () =>
                                      context.push('/notebooks/${notebook.id}'),
                                  onEdit: () => _editNotebook(notebook),
                                  onDelete: () => _deleteNotebook(notebook),
                                  onToggleArchive: () =>
                                      _toggleArchive(notebook),
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NewNotebookPill extends StatelessWidget {
  const _NewNotebookPill({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      color: Theme.of(
        context,
      ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.85),
      shape: StadiumBorder(
        side: BorderSide(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.10),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 11, 18, 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add, size: 18),
              const SizedBox(width: 8),
              Text(l10n.newNotebook, style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotebookCard extends StatelessWidget {
  const _NotebookCard({
    required this.notebook,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleArchive,
  });

  final NotebookSummary notebook;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleArchive;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateFormat.yMMMd(
      locale,
    ).format(DateTime.fromMillisecondsSinceEpoch(notebook.updatedAt));
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: scheme.onSurface.withValues(alpha: 0.09),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 6, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        notebook.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: l10n.notebookActions,
                      onSelected: (value) {
                        switch (value) {
                          case 'edit':
                            onEdit();
                          case 'archive':
                            onToggleArchive();
                          case 'delete':
                            onDelete();
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(value: 'edit', child: Text(l10n.edit)),
                        PopupMenuItem(
                          value: 'archive',
                          child: Text(
                            notebook.isArchived
                                ? l10n.unarchiveNotebook
                                : l10n.archiveNotebook,
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(l10n.delete),
                        ),
                      ],
                    ),
                  ],
                ),
                if (notebook.description != null &&
                    notebook.description!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 2, end: 8),
                    child: Text(
                      notebook.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                const Spacer(),
                Text(
                  l10n.sourcesCount(notebook.sourceCount),
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.updatedDate(date),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotebookFormResult {
  const _NotebookFormResult({required this.title, this.description});

  final String title;
  final String? description;
}

class _NotebookFormDialog extends StatefulWidget {
  const _NotebookFormDialog({this.initialTitle, this.initialDescription});

  final String? initialTitle;
  final String? initialDescription;

  @override
  State<_NotebookFormDialog> createState() => _NotebookFormDialogState();
}

class _NotebookFormDialogState extends State<_NotebookFormDialog> {
  late final TextEditingController _title = TextEditingController(
    text: widget.initialTitle ?? '',
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.initialDescription ?? '',
  );

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isEdit = widget.initialTitle != null;
    final valid = _title.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(isEdit ? l10n.edit : l10n.newNotebook),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _title,
            autofocus: true,
            decoration: InputDecoration(labelText: l10n.notebookTitleLabel),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _description,
            decoration: InputDecoration(
              labelText: l10n.notebookDescriptionLabel,
            ),
            minLines: 2,
            maxLines: 4,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: valid
              ? () {
                  final description = _description.text.trim();
                  Navigator.of(context).pop(
                    _NotebookFormResult(
                      title: _title.text.trim(),
                      description: description.isEmpty ? null : description,
                    ),
                  );
                }
              : null,
          child: Text(isEdit ? l10n.save : l10n.create),
        ),
      ],
    );
  }
}
