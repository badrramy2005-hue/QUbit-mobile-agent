import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/di/providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/glass_scaffold.dart';
import '../../../shared/widgets/glass_side_bar.dart';
import '../../../shared/widgets/stagger_entrance.dart';
import '../data/exported_files_repository.dart';

class ExportsVaultPage extends ConsumerStatefulWidget {
  const ExportsVaultPage({super.key});

  @override
  ConsumerState<ExportsVaultPage> createState() => _ExportsVaultPageState();
}

class _ExportsVaultPageState extends ConsumerState<ExportsVaultPage> {
  String? _directoryUri;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadDirectory();
  }

  Future<void> _loadDirectory() async {
    final uri = await ref
        .read(externalExportManagerProvider)
        .getExportDirectoryUri();
    if (!mounted) return;
    setState(() {
      _directoryUri = uri;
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
      if (uri != null) setState(() => _directoryUri = uri);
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
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final filesAsync = ref.watch(exportedFilesProvider);
    final hasDirectory = _directoryUri != null && _directoryUri!.isNotEmpty;

    return GlassScaffold(
      title: l10n.exportedFiles,
      drawer: const GlassSideBar(),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 76, 14, 24),
        children: [
          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.55,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.09),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.exportDirectoryLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hasDirectory
                      ? Uri.decodeComponent(_directoryUri!)
                      : (_loaded
                            ? l10n.exportDirectoryNotSet
                            : l10n.exporting),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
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
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          filesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, st) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.errorUnknown),
            ),
            data: (files) {
              if (files.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 48,
                  ),
                  child: Center(
                    child: Text(
                      l10n.exportedFilesEmpty,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < files.length; i++)
                    StaggerEntrance(
                      index: i,
                      child: _ExportedFileCard(file: files[i]),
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

class _ExportedFileCard extends ConsumerWidget {
  const _ExportedFileCard({required this.file});

  final ExportedFileEntity file;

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

  String _sizeLabel() {
    final bytes = file.sizeBytes;
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await ref
        .read(externalExportManagerProvider)
        .openFile(file.externalUri);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.openFailed)));
    }
  }

  Future<void> _share(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await ref
        .read(externalExportManagerProvider)
        .shareFile(file.externalUri);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.openFailed)));
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateFormat.yMMMd(
      locale,
    ).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(file.createdAt));
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(_icon),
          title: Text(
            file.fileName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
          subtitle: Text(
            '${file.format.toUpperCase()} · ${_sizeLabel()} · $date',
            style: theme.textTheme.labelSmall,
          ),
          onTap: () => _open(context, ref),
          trailing: PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'open') _open(context, ref);
              if (value == 'share') _share(context, ref);
              if (value == 'delete') _delete(context, ref);
            },
            itemBuilder: (context) => [
              PopupMenuItem(value: 'open', child: Text(l10n.openAction)),
              PopupMenuItem(value: 'share', child: Text(l10n.shareAction)),
              PopupMenuItem(value: 'delete', child: Text(l10n.actionDelete)),
            ],
          ),
        ),
      ),
    );
  }
}
