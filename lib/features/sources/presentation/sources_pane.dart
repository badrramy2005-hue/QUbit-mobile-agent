import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../core/error/app_failure.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/l10n/error_messages.dart';
import '../domain/source_entity.dart';

const List<String> _allowedExtensions = [
  'pdf',
  'docx',
  'txt',
  'md',
  'csv',
  'json',
  'png',
  'jpg',
  'jpeg',
  'webp',
  'mp3',
  'wav',
  'm4a',
  'ogg',
];

class SourcesPane extends ConsumerStatefulWidget {
  const SourcesPane({super.key, required this.notebookId});

  final String notebookId;

  @override
  ConsumerState<SourcesPane> createState() => _SourcesPaneState();
}

class _SourcesPaneState extends ConsumerState<SourcesPane> {
  final TextEditingController _search = TextEditingController();
  final Set<String> _selected = {};
  bool _busy = false;
  bool _selecting = false;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _showError(String code) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(localizedError(l10n, code))));
  }

  Future<void> _run(Future<SourceEntity> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await action();
      if (!mounted) return;
      if (result.status == SourceStatus.failed ||
          result.status == SourceStatus.needsOcr) {
        final l10n = AppLocalizations.of(context);
        final message = result.errorCode == 'vision_unavailable'
            ? l10n.errorVisionUnavailable
            : localizedError(l10n, result.errorCode);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      _showError(e is AppFailure ? e.code : 'unknown');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addFile() async {
    final PlatformFile? file;
    try {
      file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
      );
    } catch (_) {
      _showError('file_read_failed');
      return;
    }
    final selected = file;
    if (selected == null) return;
    await _run(
      () => ref
          .read(sourceIngestionServiceProvider)
          .addFile(notebookId: widget.notebookId, file: selected),
    );
  }

  Future<void> _addPastedText() async {
    final titleController = TextEditingController();
    final textController = TextEditingController();
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final valid =
              titleController.text.trim().isNotEmpty &&
              textController.text.trim().isNotEmpty;
          return AlertDialog(
            title: Text(l10n.addPastedText),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: InputDecoration(labelText: l10n.pasteTitleLabel),
                  onChanged: (_) => setDialogState(() {}),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: textController,
                  decoration: InputDecoration(labelText: l10n.pasteTextLabel),
                  minLines: 4,
                  maxLines: 8,
                  onChanged: (_) => setDialogState(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: valid
                    ? () => Navigator.of(context).pop(true)
                    : null,
                child: Text(l10n.create),
              ),
            ],
          );
        },
      ),
    );
    final title = titleController.text.trim();
    final text = textController.text.trim();
    titleController.dispose();
    textController.dispose();
    if (confirmed != true) return;
    await _run(
      () => ref
          .read(sourceIngestionServiceProvider)
          .addPastedText(
            notebookId: widget.notebookId,
            title: title,
            text: text,
          ),
    );
  }

  Future<void> _addUrl() async {
    final urlController = TextEditingController();
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text(l10n.addUrl),
            content: TextField(
              controller: urlController,
              decoration: InputDecoration(labelText: l10n.urlLabel),
              keyboardType: TextInputType.url,
              onChanged: (_) => setDialogState(() {}),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: urlController.text.trim().isEmpty
                    ? null
                    : () => Navigator.of(context).pop(true),
                child: Text(l10n.create),
              ),
            ],
          );
        },
      ),
    );
    final url = urlController.text.trim();
    urlController.dispose();
    if (confirmed != true) return;
    await _run(
      () => ref
          .read(sourceIngestionServiceProvider)
          .addUrl(notebookId: widget.notebookId, url: url),
    );
  }

  Future<void> _deleteSource(SourceEntity source) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteSourceTitle),
        content: Text(l10n.deleteSourceMessage(source.title)),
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
    await _run(() async {
      await ref.read(sourceRepositoryProvider).deleteSource(source.id);
      return SourceEntity(
        id: source.id,
        notebookId: source.notebookId,
        title: source.title,
        mimeType: source.mimeType,
        originType: source.originType,
        status: SourceStatus.indexed,
        createdAt: source.createdAt,
      );
    });
  }

  Future<void> _batchReindex(List<SourceEntity> sources) async {
    if (_busy) return;
    final targets = sources.where((s) => _selected.contains(s.id)).toList();
    if (targets.isEmpty) return;
    setState(() => _busy = true);
    var failures = 0;
    try {
      final service = ref.read(sourceIngestionServiceProvider);
      for (final source in targets) {
        try {
          final result = await service.reindex(source);
          if (result.status == SourceStatus.failed) failures++;
        } catch (_) {
          failures++;
        }
      }
      if (!mounted) return;
      if (failures > 0) {
        _showError('unknown');
      }
      setState(() {
        _selected.clear();
        _selecting = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _batchRemove() async {
    if (_busy || _selected.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.removeSelected),
        content: Text(l10n.selectedItems(_selected.length)),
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
    setState(() => _busy = true);
    try {
      final repo = ref.read(sourceRepositoryProvider);
      for (final id in _selected.toList()) {
        await repo.deleteSource(id);
      }
      if (mounted) {
        setState(() {
          _selected.clear();
          _selecting = false;
        });
      }
    } catch (e) {
      _showError(e is AppFailure ? e.code : 'unknown');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPreview(SourceEntity source) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface.withValues(
        alpha: 0.96,
      ),
      builder: (context) => _SourcePreviewSheet(source: source),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final sourcesAsync = ref.watch(sourceListProvider(widget.notebookId));
    final all = sourcesAsync.asData?.value ?? const <SourceEntity>[];
    final q = _query.trim().toLowerCase();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.sourcesTab,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (all.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() {
                    _selecting = !_selecting;
                    if (!_selecting) _selected.clear();
                  }),
                  child: Text(_selecting ? l10n.batchDone : l10n.batchSelect),
                ),
              PopupMenuButton<String>(
                enabled: !_busy,
                icon: const Icon(Icons.add),
                tooltip: l10n.addSource,
                onSelected: (value) {
                  switch (value) {
                    case 'file':
                      _addFile();
                    case 'paste':
                      _addPastedText();
                    case 'url':
                      _addUrl();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'file', child: Text(l10n.addFile)),
                  PopupMenuItem(value: 'paste', child: Text(l10n.addPastedText)),
                  PopupMenuItem(value: 'url', child: Text(l10n.addUrl)),
                ],
              ),
            ],
          ),
        ),
        if (all.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 6),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search, size: 18),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.clearSearch,
                        icon: const Icon(Icons.clear, size: 16),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
                hintText: l10n.searchingSources,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
                isDense: true,
              ),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
          ),
        if (_selecting && all.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 6),
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 4, 6, 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.62,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.selectedItems(_selected.length),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _selected.isEmpty || _busy
                        ? null
                        : () => _batchReindex(all),
                    icon: const Icon(Icons.refresh, size: 15),
                    label: Text(l10n.reIndex),
                  ),
                  TextButton.icon(
                    onPressed: _selected.isEmpty || _busy
                        ? null
                        : _batchRemove,
                    icon: const Icon(Icons.delete_outline, size: 15),
                    label: Text(l10n.removeSelected),
                  ),
                ],
              ),
            ),
          ),
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: sourcesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, st) => Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  localizedError(l10n, e is AppFailure ? e.code : 'unknown'),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            data: (sources) {
              if (sources.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.noSources,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                );
              }
              final filtered = q.isEmpty
                  ? sources
                  : sources
                        .where(
                          (s) =>
                              s.title.toLowerCase().contains(q) ||
                              s.originType.toLowerCase().contains(q),
                        )
                        .toList();
              return Column(
                children: [
                  if (q.isNotEmpty)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: 2),
                      child: Text(
                        l10n.visibleSources(filtered.length, sources.length),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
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
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final source = filtered[index];
                              return _SourceTile(
                                source: source,
                                selecting: _selecting,
                                selected: _selected.contains(source.id) ||
                                    (!_selecting && false),
                                onToggle: () => setState(() {
                                  if (!_selected.remove(source.id)) {
                                    _selected.add(source.id);
                                  }
                                }),
                                onTap: _selecting
                                    ? () => setState(() {
                                        if (!_selected.remove(source.id)) {
                                          _selected.add(source.id);
                                        }
                                      })
                                    : () => _openPreview(source),
                                onDelete: _selecting
                                    ? null
                                    : () => _deleteSource(source),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.source,
    required this.selecting,
    required this.selected,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
  });

  final SourceEntity source;
  final bool selecting;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (statusLabel, statusIcon, statusColor) = switch (source.status) {
      SourceStatus.queued => (
        l10n.sourceStatusQueued,
        Icons.schedule,
        scheme.onSurfaceVariant,
      ),
      SourceStatus.parsing => (
        l10n.sourceStatusParsing,
        Icons.hourglass_top,
        scheme.primary,
      ),
      SourceStatus.indexed => (
        l10n.sourceStatusIndexed,
        Icons.check_circle_outline,
        scheme.primary,
      ),
      SourceStatus.needsOcr => (
        l10n.sourceStatusNeedsOcr,
        Icons.image_search,
        scheme.tertiary,
      ),
      SourceStatus.failed => (
        l10n.sourceStatusFailed,
        Icons.error_outline,
        scheme.error,
      ),
    };
    final inProgress =
        source.status == SourceStatus.queued ||
        source.status == SourceStatus.parsing;
    final showError =
        source.status == SourceStatus.failed ||
        source.status == SourceStatus.needsOcr;
    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(8, 2, 8, 4),
      decoration: BoxDecoration(
        color: selected
            ? scheme.primaryContainer.withValues(alpha: 0.45)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsetsDirectional.fromSTEB(8, 0, 4, 0),
        leading: selecting
            ? Checkbox(
                value: selected,
                onChanged: (_) => onToggle(),
              )
            : Icon(switch (source.mimeType) {
                final String m when m.startsWith('image/') =>
                  Icons.image_outlined,
                final String m when m.startsWith('audio/') =>
                  Icons.audiotrack_outlined,
                'application/pdf' => Icons.picture_as_pdf_outlined,
                _ => Icons.description_outlined,
              }),
        title: Text(
          source.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(statusIcon, size: 14, color: statusColor),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    statusLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
                if (source.pageCount != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    l10n.pageCountLabel(source.pageCount!),
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ],
            ),
            if (inProgress)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    value: null,
                  ),
                ),
              ),
            if (showError && source.errorCode != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  source.errorCode == 'vision_unavailable'
                      ? l10n.errorVisionUnavailable
                      : localizedError(l10n, source.errorCode),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.error,
                  ),
                ),
              ),
          ],
        ),
        trailing: selecting
            ? null
            : IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: l10n.delete,
                onPressed: onDelete,
              ),
      ),
    );
  }
}

class _SourcePreviewSheet extends ConsumerWidget {
  const _SourcePreviewSheet({required this.source});

  final SourceEntity source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chunksAsync = ref.watch(
      FutureProvider.autoDispose<List<String>>(
        (ref) => ref
            .read(sourceRepositoryProvider)
            .getChunkContents(source.id),
      ),
    );
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.84,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.sourcePreviewTitle,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                source.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _MetaChip(label: source.originType),
                  _MetaChip(label: source.mimeType),
                  if (source.pageCount != null)
                    _MetaChip(label: l10n.pageCountLabel(source.pageCount!)),
                  _MetaChip(label: source.status.wire),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: chunksAsync.when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (e, st) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(l10n.errorUnknown),
                  ),
                  data: (chunks) {
                    if (chunks.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          l10n.sourcePreviewEmpty,
                          style: theme.textTheme.bodyMedium,
                        ),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: chunks.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) => Container(
                        padding: const EdgeInsetsDirectional.all(10),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withValues(
                            alpha: 0.5,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: scheme.onSurface.withValues(alpha: 0.08),
                          ),
                        ),
                        child: SelectableText(
                          chunks[index],
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(7, 2, 7, 2),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
