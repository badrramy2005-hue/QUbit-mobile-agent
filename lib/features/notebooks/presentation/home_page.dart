import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  bool _showArchived = false;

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
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.deletedToast)),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errorUnknown)));
      }
    }
  }

  Future<void> _toggleArchive(NotebookSummary notebook, {bool showUndo = false}) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(notebookRepositoryProvider)
          .setArchived(notebook.id, !notebook.isArchived);
      if (!mounted || !showUndo) return;
      HapticFeedback.selectionClick();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            notebook.isArchived ? l10n.undone : l10n.archivedToast,
          ),
          action: SnackBarAction(
            label: l10n.undone,
            onPressed: () => ref
                .read(notebookRepositoryProvider)
                .setArchived(notebook.id, notebook.isArchived),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errorUnknown)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final summariesAsync = ref.watch(notebookSummariesProvider);
    final all = summariesAsync.asData?.value ?? const <NotebookSummary>[];
    final archivedCount = all.where((n) => n.isArchived).length;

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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.library_books_outlined,
                      size: 46,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.emptyNotebooks,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _createNotebook,
                      icon: const Icon(Icons.add),
                      label: Text(l10n.newNotebook),
                    ),
                  ],
                ),
              ),
            );
          }
          final query = _query.trim().toLowerCase();
          final filtered = summaries
              .where((n) => n.isArchived == _showArchived)
              .where(
                (n) =>
                    query.isEmpty ||
                    n.title.toLowerCase().contains(query) ||
                    (n.description?.toLowerCase().contains(query) ?? false),
              )
              .toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 6),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: l10n.clearSearch,
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() => _query = ''),
                          ),
                    hintText: l10n.searchNotebooks,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    isDense: true,
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 16, 8),
                child: Row(
                  children: [
                    Flexible(
                      child: GlassSegmentedPill<bool>(
                        selected: _showArchived,
                        onSelected: (value) =>
                            setState(() => _showArchived = value),
                        options: [
                          (false, l10n.activeNotebooks),
                          (
                            true,
                            archivedCount == 0
                                ? l10n.notebooksArchived
                                : '${l10n.notebooksArchived} ($archivedCount)',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: _StoragePathPill(l10n: l10n)),
                  ],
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
                                  mainAxisExtent: 178,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                ),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final notebook = filtered[index];
                              final card = _NotebookCard(
                                notebook: notebook,
                                onOpen: () =>
                                    context.push('/notebooks/${notebook.id}'),
                                onEdit: () => _editNotebook(notebook),
                                onDelete: () => _deleteNotebook(notebook),
                                onToggleArchive: () =>
                                    _toggleArchive(notebook, showUndo: true),
                              );
                              return StaggerEntrance(
                                index: index,
                                child: Dismissible(
                                  key: ValueKey('notebook_swipe_${notebook.id}'),
                                  direction: DismissDirection.horizontal,
                                  background: _SwipeBackground(
                                    alignment: AlignmentDirectional.centerStart,
                                    icon: Icons.archive_outlined,
                                    label: notebook.isArchived
                                        ? l10n.unarchiveNotebook
                                        : l10n.archiveNotebook,
                                  ),
                                  secondaryBackground: _SwipeBackground(
                                    alignment: AlignmentDirectional.centerEnd,
                                    icon: Icons.delete_outline,
                                    label: l10n.delete,
                                    destructive: true,
                                  ),
                                  confirmDismiss: (direction) async {
                                    if (direction ==
                                        DismissDirection.endToStart) {
                                      await _toggleArchive(
                                        notebook,
                                        showUndo: true,
                                      );
                                      return false;
                                    }
                                    await _deleteNotebook(notebook);
                                    return false;
                                  },
                                  child: card,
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

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({
    required this.alignment,
    required this.icon,
    required this.label,
    this.destructive = false,
  });

  final AlignmentGeometry alignment;
  final IconData icon;
  final String label;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: destructive
            ? scheme.errorContainer
            : scheme.primaryContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      alignment: alignment,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: destructive
                ? scheme.onErrorContainer
                : scheme.onPrimaryContainer,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: destructive
                  ? scheme.onErrorContainer
                  : scheme.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _StoragePathPill extends ConsumerWidget {
  const _StoragePathPill({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return FutureBuilder<String>(
      future: ref.read(externalExportManagerProvider).effectiveExportRootLabel(),
      builder: (context, snapshot) {
        final label = snapshot.data;
        return Tooltip(
          message: label == null
              ? l10n.storagePathLabel
              : '${l10n.storagePathLabel}: $label',
          child: Material(
            color: scheme.onSurface.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: label == null
                  ? null
                  : () async {
                      await Clipboard.setData(ClipboardData(text: label));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.pathCopied)),
                      );
                    },
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(10, 7, 10, 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.folder_outlined,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        label ?? l10n.storagePathLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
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
    final updated = DateFormat.yMMMd(
      locale,
    ).format(DateTime.fromMillisecondsSinceEpoch(notebook.updatedAt));
    final lastExport = notebook.lastExportAt == null
        ? l10n.neverExported
        : DateFormat.yMMMd(
            locale,
          ).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(notebook.lastExportAt!));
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
            padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        notebook.title,
                        maxLines: notebook.description == null ||
                                notebook.description!.isEmpty
                            ? 2
                            : 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: l10n.notebookActions,
                      padding: EdgeInsets.zero,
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
                    padding: const EdgeInsetsDirectional.only(top: 1, end: 8),
                    child: Text(
                      notebook.description!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _HealthChip(
                      icon: Icons.description_outlined,
                      label: l10n.sourcesCount(notebook.sourceCount),
                    ),
                    _HealthChip(
                      icon: notebook.hasIndexedSources
                          ? Icons.verified_outlined
                          : Icons.hourglass_empty,
                      label: notebook.hasIndexedSources
                          ? l10n.indexedStatus
                          : '${notebook.indexedSourceCount}/${notebook.sourceCount}',
                      accent: notebook.hasIndexedSources,
                    ),
                    if (notebook.isArchived)
                      _HealthChip(
                        icon: Icons.archive_outlined,
                        label: l10n.notebooksArchived,
                      ),
                  ],
                ),
                const Spacer(),
                Text(
                  l10n.lastExportLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  '$lastExport · ${l10n.updatedDate(updated)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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

class _HealthChip extends StatelessWidget {
  const _HealthChip({
    required this.icon,
    required this.label,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(6, 2, 7, 2),
      decoration: BoxDecoration(
        color: accent
            ? scheme.primaryContainer.withValues(alpha: 0.75)
            : scheme.onSurface.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 11,
            color: accent
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: accent
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
          ),
        ],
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
