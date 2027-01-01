import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/di/providers.dart';
import '../../../core/export/external_export_manager.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/glass_markdown.dart';
import '../../../shared/widgets/glass_scaffold.dart';
import '../../../shared/widgets/glass_side_bar.dart';
import '../../../shared/widgets/glass_shimmer.dart';
import '../../../shared/widgets/stagger_entrance.dart';
import '../../notebooks/domain/notebook_summary.dart';
import '../data/exported_files_repository.dart';

class ExportsVaultPage extends ConsumerStatefulWidget {
  const ExportsVaultPage({super.key});

  @override
  ConsumerState<ExportsVaultPage> createState() => _ExportsVaultPageState();
}

class _ExportsVaultPageState extends ConsumerState<ExportsVaultPage> {
  String? _directoryUri;
  String? _rootLabel;
  String? _storageStatus;
  ExportVerification? _lastVerification;
  bool _loaded = false;
  bool _scanning = false;
  int _refreshTick = 0;

  @override
  void initState() {
    super.initState();
    _loadDirectory();
  }

  Future<void> _loadDirectory() async {
    final manager = ref.read(externalExportManagerProvider);
    final uri = await manager.getExportDirectoryUri();
    final root = await manager.effectiveExportRootLabel();
    final status = await manager.storageAccessStatus();
    final verification = await manager.getLastVerification();
    if (!mounted) return;
    setState(() {
      _directoryUri = uri;
      _rootLabel = root;
      _storageStatus = status;
      _lastVerification = verification;
      _loaded = true;
    });
  }

  Future<void> _chooseFolder() async {
    final l10n = AppLocalizations.of(context);
    try {
      final uri = await ref
          .read(externalExportManagerProvider)
          .pickExportDirectory();
      if (!mounted) return;
      if (uri != null) {
        setState(() => _directoryUri = uri);
        await _loadDirectory();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.openFailed)));
    }
  }

  Future<void> _resetFolder() async {
    await ref
        .read(externalExportManagerProvider)
        .setExportDirectoryUri(null);
    if (!mounted) return;
    setState(() => _directoryUri = null);
    await _loadDirectory();
  }

  Future<void> _copyRoot() async {
    final l10n = AppLocalizations.of(context);
    final root = _rootLabel;
    if (root == null) return;
    await Clipboard.setData(ClipboardData(text: root));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.pathCopied)));
  }

  Future<void> _revealFolder() async {
    final l10n = AppLocalizations.of(context);
    final ok = await ref
        .read(externalExportManagerProvider)
        .revealExportFolder();
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.openFailed)));
    }
  }

  Future<void> _repairScan() async {
    if (_scanning) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _scanning = true);
    try {
      final report = await ref
          .read(externalExportManagerProvider)
          .repairIndex();
      if (!mounted) return;
      setState(() => _refreshTick++);
      await _loadDirectory();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.repairScanResult(
              report.checked,
              report.verified,
              report.missingRemoved + report.emptyRemoved,
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errorUnknown)));
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filesAsync = ref.watch(exportedFilesProvider);
    final summaries =
        ref.watch(notebookSummariesProvider).asData?.value ??
        const <NotebookSummary>[];
    final notebookTitles = {
      for (final n in summaries) n.id: n.title,
    };
    final hasDirectory = _directoryUri != null && _directoryUri!.isNotEmpty;

    return GlassScaffold(
      title: l10n.exportedFiles,
      drawer: const GlassSideBar(),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 14, 24),
        children: [
          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: scheme.onSurface.withValues(alpha: 0.09),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.exportDirectoryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (hasDirectory)
                      Container(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          7,
                          2,
                          7,
                          2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _storageStatus ?? '',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _rootLabel ??
                      (hasDirectory
                          ? Uri.decodeComponent(_directoryUri!)
                          : (_loaded
                                ? l10n.exportDirectoryNotSet
                                : l10n.exporting)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _chooseFolder,
                      icon: const Icon(Icons.folder_open_outlined, size: 18),
                      label: Text(l10n.chooseFolder),
                    ),
                    if (hasDirectory)
                      TextButton.icon(
                        onPressed: _resetFolder,
                        icon: const Icon(Icons.close, size: 18),
                        label: Text(l10n.resetFolder),
                      ),
                    OutlinedButton.icon(
                      onPressed: _copyRoot,
                      icon: const Icon(Icons.copy_outlined, size: 16),
                      label: Text(l10n.copyPath),
                    ),
                    OutlinedButton.icon(
                      onPressed: _revealFolder,
                      icon: const Icon(Icons.folder_shared_outlined, size: 16),
                      label: Text(l10n.revealFolder),
                    ),
                    OutlinedButton.icon(
                      onPressed: _scanning ? null : _repairScan,
                      icon: _scanning
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.healing_outlined, size: 16),
                      label: Text(l10n.repairScan),
                    ),
                  ],
                ),
                if (_lastVerification != null) ...[
                  const SizedBox(height: 10),
                  Divider(
                    height: 1,
                    color: scheme.onSurface.withValues(alpha: 0.08),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        _lastVerification!.verified
                            ? Icons.verified_outlined
                            : Icons.error_outline,
                        size: 16,
                        color: _lastVerification!.verified
                            ? scheme.primary
                            : scheme.error,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${_lastVerification!.verified ? l10n.verifiedStatus : l10n.failedStatus}'
                          ' · ${_sizeLabel(_lastVerification!.sizeBytes)}'
                          ' · ${_formatDate(context, _lastVerification!.timestamp)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _lastVerification!.path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          filesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.only(top: 8),
              child: GlassShimmerList(count: 4, height: 76),
            ),
            error: (e, st) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.errorUnknown),
            ),
            data: (files) {
              if (files.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 40,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.folder_off_outlined,
                          size: 40,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.exportedFilesEmpty,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => context.go('/notebooks'),
                          icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                          label: Text(l10n.notebooksStudyHub),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < files.length; i++)
                    StaggerEntrance(
                      index: i,
                      child: _ExportedFileCard(
                        key: ValueKey(
                          '${files[i].id}_$_refreshTick',
                        ),
                        file: files[i],
                        notebookTitle:
                            files[i].notebookId == null
                            ? null
                            : notebookTitles[files[i].notebookId],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

String _sizeLabel(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
}

String _formatDate(BuildContext context, int timestamp) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  return DateFormat.yMMMd(
    locale,
  ).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(timestamp));
}

class _ExportedFileCard extends ConsumerStatefulWidget {
  const _ExportedFileCard({
    super.key,
    required this.file,
    this.notebookTitle,
  });

  final ExportedFileEntity file;
  final String? notebookTitle;

  @override
  ConsumerState<_ExportedFileCard> createState() => _ExportedFileCardState();
}

class _ExportedFileCardState extends ConsumerState<_ExportedFileCard> {
  late Future<ExportVerification> _verifyFuture;

  ExportedFileEntity get file => widget.file;

  @override
  void initState() {
    super.initState();
    _verifyFuture = ref
        .read(externalExportManagerProvider)
        .verifyRecord(file);
  }

  IconData get _icon => switch (file.format) {
    'html' || 'htm' => Icons.language_outlined,
    'pdf' => Icons.picture_as_pdf_outlined,
    'md' || 'txt' => Icons.description_outlined,
    'json' || 'csv' => Icons.table_chart_outlined,
    'png' || 'svg' => Icons.image_outlined,
    'mp3' || 'm4a' || 'srt' || 'vtt' => Icons.headphones_outlined,
    'zip' || 'apkg' => Icons.folder_zip_outlined,
    _ => Icons.insert_drive_file_outlined,
  };

  Future<void> _open() async {
    final l10n = AppLocalizations.of(context);
    final ok = await ref
        .read(externalExportManagerProvider)
        .openFile(file.externalUri);
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.openFailed)));
    }
  }

  Future<void> _share() async {
    final l10n = AppLocalizations.of(context);
    final ok = await ref
        .read(externalExportManagerProvider)
        .shareFile(file.externalUri);
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.openFailed)));
    }
  }

  Future<void> _copyPath() async {
    final l10n = AppLocalizations.of(context);
    final path = file.externalUri.startsWith('file:')
        ? Uri.parse(file.externalUri).toFilePath()
        : file.externalUri;
    await Clipboard.setData(ClipboardData(text: path));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.pathCopied)));
  }

  Future<void> _reveal() async {
    final l10n = AppLocalizations.of(context);
    final ok = await ref
        .read(externalExportManagerProvider)
        .revealExportFolder(externalUri: file.externalUri);
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.openFailed)));
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.delete),
        content: Text(file.fileName),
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
    await ref
        .read(externalExportManagerProvider)
        .deleteRecordAndFile(file);
  }

  bool get _canPreview {
    final fmt = file.format.toLowerCase();
    return (fmt == 'md' || fmt == 'html' || fmt == 'htm' || fmt == 'txt') &&
        file.externalUri.startsWith('file:');
  }

  Future<void> _preview() async {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    String content;
    try {
      final path = Uri.parse(file.externalUri).toFilePath();
      final raw = await File(path).readAsString();
      content = raw.length > 24000 ? '${raw.substring(0, 24000)}\n…' : raw;
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.openFailed)));
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.86,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.filePreviewTitle,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.closePreview,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
                Text(
                  file.fileName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: file.format.toLowerCase() == 'md'
                        ? GlassMarkdown(text: content)
                        : SelectableText(
                            content,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontFamily: 'monospace',
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.onSurface.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(6, 4, 4, 0),
                child: Icon(_icon),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.fileName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Badge(
                          label: file.format.toUpperCase(),
                          color: scheme.primaryContainer,
                          textColor: scheme.onPrimaryContainer,
                        ),
                        _Badge(
                          label: _sizeLabel(file.sizeBytes),
                          color: scheme.onSurface.withValues(alpha: 0.06),
                          textColor: scheme.onSurfaceVariant,
                        ),
                        if (widget.notebookTitle != null)
                          _Badge(
                            icon: Icons.menu_book_outlined,
                            label: widget.notebookTitle!,
                            color: scheme.tertiaryContainer.withValues(
                              alpha: 0.6,
                            ),
                            textColor: scheme.onTertiaryContainer,
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _formatDate(context, file.createdAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    FutureBuilder<ExportVerification>(
                      future: _verifyFuture,
                      builder: (context, snapshot) {
                        final result = snapshot.data;
                        if (result == null) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: _Badge(
                            icon: result.verified
                                ? Icons.verified_outlined
                                : Icons.report_gmailerrorred_outlined,
                            label: result.verified
                                ? l10n.exportVerifiedBadge
                                : l10n.missingFileBadge,
                            color: result.verified
                                ? scheme.primaryContainer.withValues(alpha: 0.6)
                                : scheme.errorContainer,
                            textColor: result.verified
                                ? scheme.onPrimaryContainer
                                : scheme.onErrorContainer,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'open') _open();
                  if (value == 'preview') _preview();
                  if (value == 'share') _share();
                  if (value == 'copy') _copyPath();
                  if (value == 'reveal') _reveal();
                  if (value == 'delete') _delete();
                },
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'open', child: Text(l10n.openAction)),
                  if (_canPreview)
                    PopupMenuItem(
                      value: 'preview',
                      child: Text(l10n.openInAppPreview),
                    ),
                  PopupMenuItem(value: 'share', child: Text(l10n.shareAction)),
                  PopupMenuItem(value: 'copy', child: Text(l10n.copyPath)),
                  PopupMenuItem(value: 'reveal', child: Text(l10n.revealFolder)),
                  PopupMenuItem(value: 'delete', child: Text(l10n.actionDelete)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.color,
    required this.textColor,
    this.icon,
  });

  final String label;
  final Color color;
  final Color textColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(6, 2, 7, 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: textColor),
            const SizedBox(width: 3),
          ],
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
