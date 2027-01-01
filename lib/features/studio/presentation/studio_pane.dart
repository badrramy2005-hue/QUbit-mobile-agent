import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../app/di/providers.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/export/export_exceptions.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/l10n/error_messages.dart';
import '../../../shared/widgets/glass_markdown.dart';
import '../../../shared/widgets/stagger_entrance.dart';
import '../../audio_overview/domain/audio_script.dart';
import '../../audio_overview/presentation/audio_overview_player.dart';
import '../../visuals/presentation/visual_viewer.dart';
import '../../whiteboard/presentation/whiteboard_player.dart';
import '../domain/studio_models.dart';
import 'artifact_export_sheet.dart';

class StudioPane extends ConsumerStatefulWidget {
  const StudioPane({super.key, required this.notebookId});

  final String notebookId;

  @override
  ConsumerState<StudioPane> createState() => _StudioPaneState();
}

class _StudioPaneState extends ConsumerState<StudioPane> {
  bool _busy = false;
  String _filter = 'all';

  Future<String> _notebookTitle() async {
    try {
      final summary = await ref
          .read(notebookRepositoryProvider)
          .getSummary(widget.notebookId);
      return summary?.title ?? 'Notebook';
    } catch (_) {
      return 'Notebook';
    }
  }

  Future<void> _exportVerified(StudioArtifact artifact, {bool announce = true}) async {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final title = await _notebookTitle();
    final result = await ref
        .read(artifactExportServiceProvider)
        .exportDefault(
          artifact: artifact,
          notebookTitle: title,
          languageCode: locale,
        );
    if (!mounted) return;
    if (announce) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.exportedTo(result.relativePath)),
            action: SnackBarAction(
              label: l10n.openAction,
              onPressed: () => ref
                  .read(externalExportManagerProvider)
                  .openFile(result.record.externalUri),
            ),
          ),
        );
    }
  }

  Future<void> _generate(Future<StudioArtifact> Function() action) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final artifact = await action();
      if (!mounted) return;
      // Hard guarantee: every Studio action writes a verified external file
      // before the viewer opens. Never silently skip disk export.
      var exported = true;
      try {
        await _exportVerified(artifact, announce: true);
      } catch (e) {
        exported = false;
        if (mounted) {
          final code = e is ExportDirectoryException
              ? e.code
              : (e is AppFailure ? e.code : 'unknown');
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  '${l10n.autoExportFailed} ${localizedError(l10n, code)}',
                ),
                action: SnackBarAction(
                  label: l10n.retryExport,
                  onPressed: () => _retryExport(artifact),
                ),
              ),
            );
        }
      }
      if (!mounted) return;
      ref.invalidate(studioArtifactsProvider(widget.notebookId));
      await showArtifactViewer(context, ref, artifact);
      if (!exported && mounted) {
        // Keep the failure visible; the retry action is the recovery path.
      }
    } catch (e) {
      if (mounted) {
        final code = e is AppFailure ? e.code : 'unknown';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(localizedError(l10n, code)),
              action: SnackBarAction(
                label: l10n.errorTurnRetry,
                onPressed: () {
                  if (mounted) _generate(action);
                },
              ),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retryExport(StudioArtifact artifact) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _exportVerified(artifact, announce: true);
    } catch (e) {
      if (!mounted) return;
      final code = e is ExportDirectoryException
          ? e.code
          : (e is AppFailure ? e.code : 'unknown');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizedError(l10n, code))),
      );
    }
  }

  Future<void> _createNote() async {
    final l10n = AppLocalizations.of(context);
    final titleController = TextEditingController();
    final contentController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final valid =
              titleController.text.trim().isNotEmpty &&
              contentController.text.trim().isNotEmpty;
          return AlertDialog(
            title: Text(l10n.createNote),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  autofocus: true,
                  decoration: InputDecoration(labelText: l10n.noteTitleLabel),
                  onChanged: (_) => setDialogState(() {}),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: contentController,
                  decoration: InputDecoration(labelText: l10n.noteContentLabel),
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
                onPressed: valid ? () => Navigator.of(context).pop(true) : null,
                child: Text(l10n.create),
              ),
            ],
          );
        },
      ),
    );
    final title = titleController.text.trim();
    final content = contentController.text.trim();
    titleController.dispose();
    contentController.dispose();
    if (confirmed != true) return;
    await _generate(
      () => ref
          .read(studioServiceProvider)
          .createNote(
            notebookId: widget.notebookId,
            title: title,
            content: content,
          ),
    );
  }

  Future<void> _showExportSheet(StudioArtifact artifact) {
    return showArtifactExportSheet(context, ref, artifact: artifact);
  }

  Future<void> _deleteArtifact(StudioArtifact artifact) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteArtifactTitle),
        content: Text(l10n.deleteArtifactMessage(artifact.title)),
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
    await ref.read(studioRepositoryProvider).deleteArtifact(artifact.id);
  }

  Future<void> _togglePin(StudioArtifact artifact) async {
    if (artifact.type != 'note') return;
    final note = NoteArtifact.fromJson(artifact.payload ?? const {});
    await ref
        .read(studioRepositoryProvider)
        .setNotePinned(artifact, !note.pinned);
  }

  Future<void> _openArtifact(StudioArtifact artifact) {
    return showArtifactViewer(context, ref, artifact);
  }

  Future<void> _showActionMenu() async {
    final l10n = AppLocalizations.of(context);
    final service = ref.read(studioServiceProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = scheme.brightness == Brightness.dark;

    final actions = <_StudioAction>[
      _StudioAction('note', l10n.createNote, Icons.note_add_outlined, null),
      _StudioAction(
        'summary',
        l10n.generateSummary,
        Icons.summarize_outlined,
        l10n.studioFilterSummaries,
      ),
      _StudioAction(
        'guide',
        l10n.generateStudyGuide,
        Icons.menu_book_outlined,
        l10n.studioFilterSummaries,
      ),
      _StudioAction(
        'outline',
        l10n.generateOutline,
        Icons.account_tree_outlined,
        l10n.studioFilterSummaries,
      ),
      _StudioAction(
        'flashcards',
        l10n.generateFlashcards,
        Icons.style_outlined,
        l10n.studioFilterFlashcards,
      ),
      _StudioAction(
        'quiz_mcq',
        l10n.generateQuizMcq,
        Icons.quiz_outlined,
        l10n.studioFilterQuiz,
      ),
      _StudioAction(
        'quiz_tf',
        l10n.generateQuizTrueFalse,
        Icons.fact_check_outlined,
        l10n.studioFilterQuiz,
      ),
      _StudioAction(
        'audio_mono',
        l10n.generateAudioMonologue,
        Icons.headphones_outlined,
        l10n.studioFilterAudio,
      ),
      _StudioAction(
        'audio_dialog',
        l10n.generateAudioDialogue,
        Icons.support_agent_outlined,
        l10n.studioFilterAudio,
      ),
      _StudioAction(
        'whiteboard',
        l10n.generateWhiteboard,
        Icons.draw_outlined,
        l10n.studioFilterVisuals,
      ),
      _StudioAction(
        'visual',
        l10n.generateVisual,
        Icons.image_outlined,
        l10n.studioFilterVisuals,
      ),
    ];

    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.52),
      elevation: 0,
      builder: (sheetContext) {
        final media = MediaQuery.of(sheetContext);
        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              10,
              0,
              10,
              10 + media.viewInsets.bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: media.size.height * 0.78,
                maxWidth: 640,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                  child: Container(
                    decoration: BoxDecoration(
                      color:
                          (dark
                                  ? const Color(0xFF0C0C0F)
                                  : Colors.white)
                              .withValues(alpha: 0.93),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: scheme.onSurface.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            18,
                            12,
                            10,
                            4,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.studioMenuTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.close,
                                onPressed: () =>
                                    Navigator.of(sheetContext).pop(),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                        Divider(
                          height: 1,
                          color: scheme.onSurface.withValues(alpha: 0.08),
                        ),
                        Flexible(
                          child: SingleChildScrollView(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              8,
                              6,
                              8,
                              12,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final action in actions)
                                  _StudioMenuTile(
                                    action: action,
                                    onTap: () =>
                                        Navigator.of(sheetContext).pop(
                                          action.id,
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
      },
    );
    if (!mounted || selected == null) return;
    switch (selected) {
      case 'note':
        await _createNote();
      case 'summary':
        await _generate(
          () => service.generateSummary(notebookId: widget.notebookId),
        );
      case 'guide':
        await _generate(
          () => service.generateSummary(
            notebookId: widget.notebookId,
            kind: SummaryArtifact.kindStudyGuide,
          ),
        );
      case 'outline':
        await _generate(
          () => service.generateSummary(
            notebookId: widget.notebookId,
            kind: SummaryArtifact.kindOutline,
          ),
        );
      case 'flashcards':
        await _generate(
          () => service.generateFlashcards(notebookId: widget.notebookId),
        );
      case 'quiz_mcq':
        await _generate(
          () => service.generateQuiz(notebookId: widget.notebookId),
        );
      case 'quiz_tf':
        await _generate(
          () => service.generateQuiz(
            notebookId: widget.notebookId,
            type: QuizQuestionType.trueFalse,
          ),
        );
      case 'audio_mono':
        await _generate(
          () => ref
              .read(audioOverviewServiceProvider)
              .generateScript(
                notebookId: widget.notebookId,
                mode: AudioOverviewMode.monologue,
              ),
        );
      case 'audio_dialog':
        await _generate(
          () => ref
              .read(audioOverviewServiceProvider)
              .generateScript(
                notebookId: widget.notebookId,
                mode: AudioOverviewMode.dialogue,
              ),
        );
      case 'whiteboard':
        await _generate(
          () => ref
              .read(whiteboardServiceProvider)
              .generateTimeline(notebookId: widget.notebookId),
        );
      case 'visual':
        await _generate(
          () => ref
              .read(visualServiceProvider)
              .generate(notebookId: widget.notebookId),
        );
    }
  }

  String _categoryOf(StudioArtifact artifact) {
    if (artifact.type == 'summary') return 'summary';
    if (artifact.type == 'note') return 'note';
    if (artifact.type == 'flashcards') return 'flashcard';
    if (artifact.type == 'quiz') return 'quiz';
    if (artifact.type == 'audio') return 'audio';
    return 'visual';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final artifactsAsync = ref.watch(studioArtifactsProvider(widget.notebookId));
    final media = MediaQuery.of(context);
    final topClearance = media.padding.top + 66;

    return Column(
      children: [
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(12, topClearance, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.studioTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _busy ? null : _showActionMenu,
                icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                label: Text(
                  l10n.studioMenuTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              l10n.notebookSlugHint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        if (_busy) ...[
          const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(l10n.generating, style: theme.textTheme.labelSmall),
          ),
        ],
        Expanded(
          child: artifactsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, st) => Center(child: Text(l10n.errorUnknown)),
            data: (artifacts) {
              if (artifacts.isEmpty) {
                return _StudioEmpty(onCreateNote: _createNote);
              }
              final filtered = _filter == 'all'
                  ? artifacts
                  : artifacts
                        .where((a) => _categoryOf(a) == _filter)
                        .toList();
              final filters = <(String, String)>[
                ('all', l10n.studioFilterAll),
                ('note', l10n.studioFilterNotes),
                ('summary', l10n.studioFilterSummaries),
                ('flashcard', l10n.studioFilterFlashcards),
                ('quiz', l10n.studioFilterQuiz),
                ('audio', l10n.studioFilterAudio),
                ('visual', l10n.studioFilterVisuals),
              ];
              return Column(
                children: [
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        12,
                        4,
                        12,
                        4,
                      ),
                      itemCount: filters.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (context, index) {
                        final option = filters[index];
                        return ChoiceChip(
                          label: Text(
                            option.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          selected: _filter == option.$1,
                          onSelected: (_) =>
                              setState(() => _filter = option.$1),
                        );
                      },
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
                        : ListView(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              12,
                              4,
                              12,
                              24,
                            ),
                            children: _buildGrouped(
                              context,
                              ref,
                              filtered,
                              l10n,
                            ),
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

  List<Widget> _buildGrouped(
    BuildContext context,
    WidgetRef ref,
    List<StudioArtifact> artifacts,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    final order = ['note', 'summary', 'flashcard', 'quiz', 'audio', 'visual'];
    final labels = {
      'note': l10n.studioFilterNotes,
      'summary': l10n.studioFilterSummaries,
      'flashcard': l10n.studioFilterFlashcards,
      'quiz': l10n.studioFilterQuiz,
      'audio': l10n.studioFilterAudio,
      'visual': l10n.studioFilterVisuals,
    };
    final children = <Widget>[];
    var index = 0;
    for (final category in order) {
      final group = artifacts
          .where((a) => _categoryOf(a) == category)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (group.isEmpty) continue;
      if (_filter == 'all') {
        children.add(
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(2, 8, 2, 6),
            child: Text(
              labels[category]!,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        );
      }
      for (final artifact in group) {
        children.add(
          StaggerEntrance(
            index: index++,
            child: Hero(
              tag: artifactHeroTag(artifact.id),
              child: Material(
                color: Colors.transparent,
                child: _ArtifactCard(
                  artifact: artifact,
                  onOpen: () => _openArtifact(artifact),
                  onExport: () => _showExportSheet(artifact),
                  onRetryExport: () => _retryExport(artifact),
                  onDelete: () => _deleteArtifact(artifact),
                  onTogglePin: () => _togglePin(artifact),
                ),
              ),
            ),
          ),
        );
      }
    }
    return children;
  }
}

class _StudioAction {
  const _StudioAction(this.id, this.label, this.icon, this.group);
  final String id;
  final String label;
  final IconData icon;
  final String? group;
}

class _StudioMenuTile extends StatelessWidget {
  const _StudioMenuTile({required this.action, required this.onTap});

  final _StudioAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 12, 11),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.onSurface.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(action.icon, size: 18, color: scheme.onSurface),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    action.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                if (action.group != null)
                  Text(
                    action.group!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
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

class _StudioEmpty extends StatelessWidget {
  const _StudioEmpty({required this.onCreateNote});

  final VoidCallback onCreateNote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome_outlined,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.studioEmpty,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onCreateNote,
                  icon: const Icon(Icons.note_add_outlined, size: 18),
                  label: Text(l10n.createNote),
                ),
                OutlinedButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.info_outline, size: 16),
                  label: Text(l10n.studioMenuTitle),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String artifactTypeLabel(AppLocalizations l10n, StudioArtifact artifact) {
  if (artifact.type == 'summary') {
    final payload = artifact.payload;
    final kind = payload?['kind'];
    if (kind == SummaryArtifact.kindStudyGuide) return l10n.generateStudyGuide;
    if (kind == SummaryArtifact.kindOutline) return l10n.generateOutline;
    return l10n.artifactTypeSummary;
  }
  return switch (artifact.type) {
    'note' => l10n.artifactTypeNote,
    'flashcards' => l10n.artifactTypeFlashcards,
    'quiz' => l10n.artifactTypeQuiz,
    'image' => l10n.artifactTypeImage,
    'audio' => l10n.artifactTypeAudio,
    'whiteboard' => l10n.artifactTypeWhiteboard,
    _ => l10n.artifactTypeSummary,
  };
}

IconData artifactTypeIcon(StudioArtifact artifact) {
  if (artifact.type == 'summary') {
    final kind = artifact.payload?['kind'];
    if (kind == SummaryArtifact.kindOutline) return Icons.account_tree_outlined;
    if (kind == SummaryArtifact.kindStudyGuide) {
      return Icons.menu_book_outlined;
    }
    return Icons.summarize_outlined;
  }
  return switch (artifact.type) {
    'note' => Icons.sticky_note_2_outlined,
    'flashcards' => Icons.style_outlined,
    'quiz' => Icons.quiz_outlined,
    'image' => Icons.image_outlined,
    'audio' => Icons.headphones_outlined,
    'whiteboard' => Icons.draw_outlined,
    _ => Icons.auto_awesome_outlined,
  };
}

class _ArtifactCard extends ConsumerWidget {
  const _ArtifactCard({
    required this.artifact,
    required this.onOpen,
    required this.onExport,
    required this.onRetryExport,
    required this.onDelete,
    required this.onTogglePin,
  });

  final StudioArtifact artifact;
  final VoidCallback onOpen;
  final VoidCallback onExport;
  final VoidCallback onRetryExport;
  final VoidCallback onDelete;
  final VoidCallback onTogglePin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateFormat.yMMMd(
      locale,
    ).format(DateTime.fromMillisecondsSinceEpoch(artifact.createdAt));
    final note = artifact.type == 'note'
        ? NoteArtifact.fromJson(artifact.payload ?? const {})
        : null;
    final pinned = note?.pinned ?? false;
    final exports = ref.watch(exportedFilesProvider).asData?.value ?? const [];
    final exported = exports
        .where((f) => f.artifactId == artifact.id)
        .firstOrNull;

    Future<void> openExported() async {
      if (exported == null) {
        onExport();
        return;
      }
      final ok = await ref
          .read(externalExportManagerProvider)
          .openFile(exported.externalUri);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.openFailed)));
      }
    }

    Future<void> share() async {
      if (exported == null) {
        onExport();
        return;
      }
      final ok = await ref
          .read(externalExportManagerProvider)
          .shareFile(exported.externalUri);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.openFailed)));
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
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
              padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 6, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: scheme.onSurface.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      artifactTypeIcon(artifact),
                      size: 21,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          artifact.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${artifactTypeLabel(l10n, artifact)} · $date',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            if (exported != null)
                              _Badge(
                                icon: Icons.verified_outlined,
                                label: l10n.exportVerifiedBadge,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            _QuickAction(
                              icon: Icons.open_in_new,
                              tooltip: l10n.toolOpenAction,
                              onTap: openExported,
                            ),
                            _QuickAction(
                              icon: Icons.ios_share,
                              tooltip: l10n.shareFile,
                              onTap: share,
                            ),
                            _QuickAction(
                              icon: Icons.download_outlined,
                              tooltip: l10n.exportSheetTitle,
                              onTap: onExport,
                            ),
                            if (exported == null)
                              _QuickAction(
                                icon: Icons.refresh,
                                tooltip: l10n.retryExport,
                                onTap: onRetryExport,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (artifact.type == 'note')
                        IconButton(
                          tooltip: pinned ? l10n.unpinNote : l10n.pinNote,
                          icon: Icon(
                            pinned ? Icons.push_pin : Icons.push_pin_outlined,
                            size: 19,
                          ),
                          onPressed: onTogglePin,
                        ),
                      PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        tooltip: l10n.notebookActions,
                        onSelected: (value) {
                          if (value == 'open') onOpen();
                          if (value == 'export') onExport();
                          if (value == 'share') share();
                          if (value == 'reveal') {
                            ref
                                .read(externalExportManagerProvider)
                                .revealExportFolder(
                                  externalUri: exported?.externalUri,
                                );
                          }
                          if (value == 'delete') onDelete();
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'open',
                            child: Text(l10n.openAction),
                          ),
                          PopupMenuItem(
                            value: 'export',
                            child: Text(l10n.exportSheetTitle),
                          ),
                          PopupMenuItem(
                            value: 'share',
                            child: Text(l10n.shareAction),
                          ),
                          PopupMenuItem(
                            value: 'reveal',
                            child: Text(l10n.revealFolder),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(l10n.delete),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(6, 2, 7, 2),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.onSurface.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: scheme.onSurfaceVariant),
          const SizedBox(width: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(999),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(icon, size: 16, color: scheme.onSurface),
          ),
        ),
      ),
    );
  }
}

String artifactHeroTag(String artifactId) => 'studio_artifact_$artifactId';

Future<void> showArtifactViewer(
  BuildContext context,
  WidgetRef ref,
  StudioArtifact artifact,
) {
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      barrierDismissible: true,
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (routeContext, animation, secondaryAnimation) =>
          _ArtifactSheet(artifact: artifact),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

class _ArtifactSheet extends StatelessWidget {
  const _ArtifactSheet({required this.artifact});

  final StudioArtifact artifact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Widget viewer;
    if (artifact.type == 'audio') {
      viewer = AudioOverviewViewer(artifact: artifact);
    } else if (artifact.type == 'whiteboard') {
      viewer = WhiteboardViewer(artifact: artifact);
    } else if (artifact.type == 'image') {
      viewer = VisualViewer(artifact: artifact);
    } else {
      viewer = _ArtifactViewer(artifact: artifact);
    }
    return Align(
      alignment: Alignment.bottomCenter,
      child: Hero(
        tag: artifactHeroTag(artifact.id),
        child: Material(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Flexible(child: viewer),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArtifactViewer extends StatelessWidget {
  const _ArtifactViewer({required this.artifact});

  final StudioArtifact artifact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final payload = artifact.payload;
    final Widget body;
    if (artifact.type == 'note') {
      final note = NoteArtifact.fromJson({
        'title': artifact.title,
        ...?payload,
      });
      body = GlassMarkdown(text: note.content, selectable: true);
    } else if (artifact.type == 'summary') {
      SummaryArtifact? summary;
      if (payload != null) {
        try {
          summary = SummaryArtifact.fromJson(
            payload,
            defaultKind: SummaryArtifact.kindSummary,
          );
        } on FormatException {
          summary = null;
        }
      }
      body = summary == null
          ? SelectableText(artifact.payloadJson ?? '')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final section in summary.sections) ...[
                  Text(section.heading, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  for (final bullet in section.bullets)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('•  '),
                          Expanded(
                            child: GlassMarkdown(text: bullet, baseStyle: theme.textTheme.bodyMedium),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                ],
              ],
            );
    } else if (artifact.type == 'flashcards') {
      FlashcardDeck? deck;
      if (payload != null) {
        try {
          deck = FlashcardDeck.fromJson(payload);
        } on FormatException {
          deck = null;
        }
      }
      body = deck == null
          ? SelectableText(artifact.payloadJson ?? '')
          : FlashcardRunner(deck: deck);
    } else if (artifact.type == 'quiz') {
      QuizArtifact? quiz;
      if (payload != null) {
        try {
          quiz = QuizArtifact.fromJson(payload);
        } on FormatException {
          quiz = null;
        }
      }
      body = quiz == null
          ? SelectableText(artifact.payloadJson ?? '')
          : _QuizRunner(quiz: quiz);
    } else {
      body = SelectableText(artifact.payloadJson ?? '');
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.82,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  artifactTypeLabel(l10n, artifact),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  artifact.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                body,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Inline interactive flashcard runner (no ExpansionTile static list).
class FlashcardRunner extends StatefulWidget {
  const FlashcardRunner({super.key, required this.deck});

  final FlashcardDeck deck;

  @override
  State<FlashcardRunner> createState() => _FlashcardRunnerState();
}

class _FlashcardRunnerState extends State<FlashcardRunner> {
  int _index = 0;
  bool _revealed = false;
  final Set<int> _known = {};
  final Set<int> _review = {};

  void _next() {
    if (widget.deck.cards.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _index = (_index + 1) % widget.deck.cards.length;
      _revealed = false;
    });
  }

  void _prev() {
    if (widget.deck.cards.isEmpty) return;
    setState(() {
      _index =
          (_index - 1 + widget.deck.cards.length) % widget.deck.cards.length;
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cards = widget.deck.cards;
    if (cards.isEmpty) {
      return Text(l10n.exportedFilesEmpty, style: theme.textTheme.bodySmall);
    }
    final card = cards[_index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.flashcardProgress(_index + 1, cards.length),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Text(
              '${l10n.flashcardKnow}: ${_known.length} · ${l10n.flashcardReview}: ${_review.length}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _revealed = !_revealed);
          },
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 150),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: scheme.onSurface.withValues(alpha: 0.10),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  card.front,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                if (_revealed) ...[
                  const SizedBox(height: 14),
                  Divider(color: scheme.onSurface.withValues(alpha: 0.10)),
                  const SizedBox(height: 10),
                  Text(
                    card.back,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ] else ...[
                  const SizedBox(height: 14),
                  Text(
                    l10n.flashcardShowAnswer,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _review.add(_index);
                _known.remove(_index);
                _next();
              }),
              icon: const Icon(Icons.replay, size: 16),
              label: Text(l10n.flashcardReview),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: () => setState(() {
                _known.add(_index);
                _review.remove(_index);
                _next();
              }),
              icon: const Icon(Icons.check, size: 16),
              label: Text(l10n.flashcardKnow),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton(
              onPressed: _prev,
              tooltip: l10n.backAction,
              icon: Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.arrow_forward
                    : Icons.arrow_back,
              ),
            ),
            Expanded(
              child: LinearProgressIndicator(
                value: (_index + 1) / cards.length,
                minHeight: 4,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            IconButton(
              onPressed: _next,
              tooltip: l10n.audioNext,
              icon: Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.arrow_back
                    : Icons.arrow_forward,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuizRunner extends StatefulWidget {
  const _QuizRunner({required this.quiz});

  final QuizArtifact quiz;

  @override
  State<_QuizRunner> createState() => _QuizRunnerState();
}

class _QuizRunnerState extends State<_QuizRunner> {
  final Map<int, int> _mcqSelections = {};
  final Map<int, bool> _tfSelections = {};
  final Set<int> _checked = {};

  bool _isCorrect(QuizQuestion question, int index) {
    if (question.type == QuizQuestionType.mcq) {
      return _mcqSelections[index] == question.correctIndex;
    }
    return _tfSelections[index] == question.correctBool;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final questions = widget.quiz.questions;
    final score = _checked
        .where((i) => _isCorrect(questions[i], i))
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_checked.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 10),
            child: Text(
              l10n.quizScore(score, questions.length),
              style: theme.textTheme.titleSmall,
            ),
          ),
        for (var i = 0; i < questions.length; i++) ...[
          Text(
            '${i + 1}. ${questions[i].question}',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          if (questions[i].type == QuizQuestionType.mcq)
            for (var j = 0; j < questions[i].options.length; j++)
              _ChoiceTile(
                label: questions[i].options[j],
                selected: _mcqSelections[i] == j,
                enabled: !_checked.contains(i),
                onTap: () => setState(() => _mcqSelections[i] = j),
              )
          else
            for (final value in const [true, false])
              _ChoiceTile(
                label: value ? l10n.quizTrue : l10n.quizFalse,
                selected: _tfSelections[i] == value,
                enabled: !_checked.contains(i),
                onTap: () => setState(() => _tfSelections[i] = value),
              ),
          const SizedBox(height: 6),
          Row(
            children: [
              OutlinedButton(
                onPressed: _checked.contains(i)
                    ? null
                    : () {
                        final hasSelection =
                            questions[i].type == QuizQuestionType.mcq
                            ? _mcqSelections.containsKey(i)
                            : _tfSelections.containsKey(i);
                        if (!hasSelection) return;
                        HapticFeedback.lightImpact();
                        setState(() => _checked.add(i));
                      },
                child: Text(l10n.quizCheckAnswer),
              ),
            ],
          ),
          if (_checked.contains(i))
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isCorrect(questions[i], i)
                        ? l10n.quizCorrect
                        : l10n.quizIncorrect,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: _isCorrect(questions[i], i)
                          ? theme.colorScheme.primary
                          : theme.colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    questions[i].rationale,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          const Divider(height: 24),
        ],
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      selected: selected,
      enabled: enabled,
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
      ),
      title: Text(label),
      onTap: enabled ? onTap : null,
    );
  }
}
