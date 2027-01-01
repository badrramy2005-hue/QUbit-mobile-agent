import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/di/providers.dart';
import '../../../core/error/app_failure.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/l10n/error_messages.dart';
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

  Future<void> _generate(Future<StudioArtifact> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final artifact = await action();
      if (!mounted) return;
      await showArtifactViewer(context, ref, artifact);
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        final code = e is AppFailure ? e.code : 'unknown';
        ScaffoldMessenger.of(context).showSnackBar(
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final artifactsAsync = ref.watch(studioArtifactsProvider(widget.notebookId));
    final service = ref.read(studioServiceProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.studioTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              PopupMenuButton<String>(
                enabled: !_busy,
                icon: const Icon(Icons.auto_awesome_outlined),
                tooltip: l10n.studioTitle,
                onSelected: (value) {
                  switch (value) {
                    case 'note':
                      _createNote();
                    case 'summary':
                      _generate(
                        () => service.generateSummary(
                          notebookId: widget.notebookId,
                        ),
                      );
                    case 'guide':
                      _generate(
                        () => service.generateSummary(
                          notebookId: widget.notebookId,
                          kind: SummaryArtifact.kindStudyGuide,
                        ),
                      );
                    case 'outline':
                      _generate(
                        () => service.generateSummary(
                          notebookId: widget.notebookId,
                          kind: SummaryArtifact.kindOutline,
                        ),
                      );
                    case 'flashcards':
                      _generate(
                        () => service.generateFlashcards(
                          notebookId: widget.notebookId,
                        ),
                      );
                    case 'quiz_mcq':
                      _generate(
                        () => service.generateQuiz(
                          notebookId: widget.notebookId,
                        ),
                      );
                    case 'quiz_tf':
                      _generate(
                        () => service.generateQuiz(
                          notebookId: widget.notebookId,
                          type: QuizQuestionType.trueFalse,
                        ),
                      );
                    case 'audio_mono':
                      _generate(
                        () => ref
                            .read(audioOverviewServiceProvider)
                            .generateScript(
                              notebookId: widget.notebookId,
                              mode: AudioOverviewMode.monologue,
                            ),
                      );
                    case 'audio_dialog':
                      _generate(
                        () => ref
                            .read(audioOverviewServiceProvider)
                            .generateScript(
                              notebookId: widget.notebookId,
                              mode: AudioOverviewMode.dialogue,
                            ),
                      );
                    case 'whiteboard':
                      _generate(
                        () => ref
                            .read(whiteboardServiceProvider)
                            .generateTimeline(notebookId: widget.notebookId),
                      );
                    case 'visual':
                      _generate(
                        () => ref
                            .read(visualServiceProvider)
                            .generate(notebookId: widget.notebookId),
                      );
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'note', child: Text(l10n.createNote)),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'summary',
                    child: Text(l10n.generateSummary),
                  ),
                  PopupMenuItem(
                    value: 'guide',
                    child: Text(l10n.generateStudyGuide),
                  ),
                  PopupMenuItem(
                    value: 'outline',
                    child: Text(l10n.generateOutline),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'flashcards',
                    child: Text(l10n.generateFlashcards),
                  ),
                  PopupMenuItem(
                    value: 'quiz_mcq',
                    child: Text(l10n.generateQuizMcq),
                  ),
                  PopupMenuItem(
                    value: 'quiz_tf',
                    child: Text(l10n.generateQuizTrueFalse),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'audio_mono',
                    child: Text(l10n.generateAudioMonologue),
                  ),
                  PopupMenuItem(
                    value: 'audio_dialog',
                    child: Text(l10n.generateAudioDialogue),
                  ),
                  PopupMenuItem(
                    value: 'whiteboard',
                    child: Text(l10n.generateWhiteboard),
                  ),
                  PopupMenuItem(
                    value: 'visual',
                    child: Text(l10n.generateVisual),
                  ),
                ],
              ),
            ],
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
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.studioEmpty,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: artifacts.length,
                itemBuilder: (context, index) {
                  final artifact = artifacts[index];
                  return StaggerEntrance(
                    index: index,
                    child: Hero(
                      tag: artifactHeroTag(artifact.id),
                      child: Material(
                        color: Colors.transparent,
                        child: _ArtifactTile(
                          artifact: artifact,
                          onOpen: () =>
                              showArtifactViewer(context, ref, artifact),
                          onExport: () => _showExportSheet(artifact),
                          onDelete: () => _deleteArtifact(artifact),
                          onTogglePin: () => _togglePin(artifact),
                        ),
                      ),
                    ),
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

class _ArtifactTile extends ConsumerWidget {
  const _ArtifactTile({
    required this.artifact,
    required this.onOpen,
    required this.onExport,
    required this.onDelete,
    required this.onTogglePin,
  });

  final StudioArtifact artifact;
  final VoidCallback onOpen;
  final VoidCallback onExport;
  final VoidCallback onDelete;
  final VoidCallback onTogglePin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateFormat.yMMMd(
      locale,
    ).format(DateTime.fromMillisecondsSinceEpoch(artifact.createdAt));
    final note = artifact.type == 'note'
        ? NoteArtifact.fromJson(artifact.payload ?? const {})
        : null;
    final pinned = note?.pinned ?? false;
    return ListTile(
      leading: Icon(artifactTypeIcon(artifact)),
      title: Text(
        artifact.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${artifactTypeLabel(l10n, artifact)} · $date',
        style: theme.textTheme.labelSmall,
      ),
      onTap: onOpen,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (artifact.type == 'note')
            IconButton(
              icon: Icon(pinned ? Icons.push_pin : Icons.push_pin_outlined),
              tooltip: pinned ? l10n.unpinNote : l10n.pinNote,
              onPressed: onTogglePin,
            ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'export') {
                onExport();
              } else if (value == 'delete') {
                onDelete();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(value: 'export', child: Text(l10n.exportSheetTitle)),
              PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
            ],
          ),
        ],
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
      barrierColor: Colors.black.withValues(alpha: 0.38),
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
      body = SelectableText(
        note.content,
        style: theme.textTheme.bodyMedium,
      );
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
                          Expanded(child: Text(bullet)),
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
          : Column(
              children: [
                for (var i = 0; i < deck.cards.length; i++)
                  Card(
                    child: ExpansionTile(
                      leading: CircleAvatar(child: Text('${i + 1}')),
                      title: Text(deck.cards[i].front),
                      childrenPadding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        0,
                        16,
                        16,
                      ),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(deck.cards[i].back)],
                    ),
                  ),
              ],
            );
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
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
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
                Text(artifact.title, style: theme.textTheme.titleLarge),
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final questions = widget.quiz.questions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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

  bool _isCorrect(QuizQuestion question, int index) {
    if (question.type == QuizQuestionType.mcq) {
      return _mcqSelections[index] == question.correctIndex;
    }
    return _tfSelections[index] == question.correctBool;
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
