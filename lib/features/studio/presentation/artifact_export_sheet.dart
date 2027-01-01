import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../core/export/export_exceptions.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/l10n/error_messages.dart';
import '../domain/studio_models.dart';

/// Shows the format sheet for [artifact] and exports the chosen format through
/// [ArtifactExportService], so every export lands in `QubitAgent/`.
Future<void> showArtifactExportSheet(
  BuildContext context,
  WidgetRef ref, {
  required StudioArtifact artifact,
}) async {
  final l10n = AppLocalizations.of(context);
  final service = ref.read(artifactExportServiceProvider);
  final formats = service.formatsFor(artifact);
  final format = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.exportSheetTitle,
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              l10n.exportFormatLabel,
              style: Theme.of(sheetContext).textTheme.labelMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final format in formats)
                  ActionChip(
                    label: Text(format.toUpperCase()),
                    onPressed: () => Navigator.of(sheetContext).pop(format),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (format == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final languageCode = Localizations.localeOf(context).languageCode;
  try {
    final notebook = await ref
        .read(notebookRepositoryProvider)
        .getSummary(artifact.notebookId);
    if (!context.mounted) return;
    final result = await service.export(
      artifact: artifact,
      notebookTitle: notebook?.title ?? artifact.notebookId,
      format: format,
      languageCode: languageCode,
    );
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.exportedToast(result.relativePath))),
    );
  } catch (e) {
    if (!context.mounted) return;
    final code = switch (e) {
      ExportDirectoryException() => e.code,
      _ => 'unknown',
    };
    messenger.showSnackBar(
      SnackBar(content: Text(localizedError(l10n, code))),
    );
  }
}
