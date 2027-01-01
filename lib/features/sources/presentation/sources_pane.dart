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
  bool _busy = false;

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
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        final code = e is AppFailure ? e.code : 'unknown';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(localizedError(l10n, code))));
      }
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
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(localizedError(l10n, 'file_read_failed'))),
        );
      }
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sourcesAsync = ref.watch(sourceListProvider(widget.notebookId));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.sourcesTab,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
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
        if (_busy) const LinearProgressIndicator(),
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
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: sources.length,
                itemBuilder: (context, index) {
                  final source = sources[index];
                  return _SourceTile(
                    source: source,
                    onDelete: () => _deleteSource(source),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.source, required this.onDelete});

  final SourceEntity source;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final (statusLabel, statusIcon, statusColor) = switch (source.status) {
      SourceStatus.queued => (
        l10n.sourceStatusQueued,
        Icons.schedule,
        theme.colorScheme.onSurfaceVariant,
      ),
      SourceStatus.parsing => (
        l10n.sourceStatusParsing,
        Icons.hourglass_top,
        theme.colorScheme.primary,
      ),
      SourceStatus.indexed => (
        l10n.sourceStatusIndexed,
        Icons.check_circle_outline,
        theme.colorScheme.primary,
      ),
      SourceStatus.needsOcr => (
        l10n.sourceStatusNeedsOcr,
        Icons.image_search,
        theme.colorScheme.tertiary,
      ),
      SourceStatus.failed => (
        l10n.sourceStatusFailed,
        Icons.error_outline,
        theme.colorScheme.error,
      ),
    };
    final showError =
        source.status == SourceStatus.failed ||
        source.status == SourceStatus.needsOcr;
    return ListTile(
      leading: Icon(switch (source.mimeType) {
        final String m when m.startsWith('image/') => Icons.image_outlined,
        final String m when m.startsWith('audio/') => Icons.audiotrack_outlined,
        'application/pdf' => Icons.picture_as_pdf_outlined,
        _ => Icons.description_outlined,
      }),
      title: Text(source.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(statusIcon, size: 14, color: statusColor),
              const SizedBox(width: 4),
              Text(statusLabel, style: theme.textTheme.labelSmall),
              if (source.pageCount != null) ...[
                const SizedBox(width: 8),
                Text(
                  l10n.pageCountLabel(source.pageCount!),
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ],
          ),
          if (showError && source.errorCode != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                source.errorCode == 'vision_unavailable'
                    ? l10n.errorVisionUnavailable
                    : localizedError(l10n, source.errorCode),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline),
        tooltip: l10n.delete,
        onPressed: onDelete,
      ),
    );
  }
}
