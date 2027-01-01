import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../studio/domain/studio_models.dart';
import '../../studio/presentation/artifact_export_sheet.dart';
import '../domain/whiteboard_timeline.dart';
import 'whiteboard_painter.dart';

class WhiteboardViewer extends ConsumerStatefulWidget {
  const WhiteboardViewer({super.key, required this.artifact});

  final StudioArtifact artifact;

  @override
  ConsumerState<WhiteboardViewer> createState() => _WhiteboardViewerState();
}

class _WhiteboardViewerState extends ConsumerState<WhiteboardViewer> {
  WhiteboardTimeline? _timeline;
  int _step = 0;
  bool _playing = false;
  bool _audioSync = false;
  Timer? _timer;
  FlutterTts? _tts;
  bool _ttsConfigured = false;
  Future<void>? _ttsReady;
  final TransformationController _transform = TransformationController();

  void _zoomTo(double target) {
    final clamped = target.clamp(0.6, 4.0);
    _transform.value = Matrix4.identity()
      ..scaleByDouble(clamped, clamped, clamped, 1);
  }

  Future<void> _showZoomSheet() async {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: theme.colorScheme.surface.withValues(alpha: 0.96),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 18),
          child: ValueListenableBuilder<Matrix4>(
            valueListenable: _transform,
            builder: (context, matrix, _) {
              final scale = matrix.getMaxScaleOnAxis();
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${(scale * 100).round()}%',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton.outlined(
                        tooltip: l10n.zoomOut,
                        onPressed: scale <= 0.61
                            ? null
                            : () => _zoomTo(scale / 1.25),
                        icon: const Icon(Icons.zoom_out),
                      ),
                      Expanded(
                        child: Slider(
                          value: scale.clamp(0.6, 4.0),
                          min: 0.6,
                          max: 4.0,
                          divisions: 17,
                          label: '${(scale * 100).round()}%',
                          onChanged: _zoomTo,
                        ),
                      ),
                      IconButton.outlined(
                        tooltip: l10n.zoomIn,
                        onPressed: scale >= 3.99
                            ? null
                            : () => _zoomTo(scale * 1.25),
                        icon: const Icon(Icons.zoom_in),
                      ),
                    ],
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () => _zoomTo(1),
                      icon: const Icon(Icons.restart_alt, size: 16),
                      label: Text(l10n.resetZoom),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _timeline = WhiteboardTimeline.tryDecode(widget.artifact.payloadJson);
    if (_timeline != null) {
      _tts = FlutterTts();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ttsConfigured || _tts == null) return;
    _ttsConfigured = true;
    _ttsReady = _configureTts();
  }

  Future<void> _configureTts() async {
    try {
      final locale = Localizations.localeOf(context).toLanguageTag();
      await _tts?.setLanguage(locale.startsWith('ar') ? 'ar-SA' : 'en-US');
      await _tts?.setSpeechRate(0.5);
      await _tts?.awaitSpeakCompletion(true);
    } catch (_) {
      // Device TTS may be unavailable; audio sync falls back to timers.
    }
  }

  void _cancelPlaybackTimers() {
    _timer?.cancel();
    _timer = null;
    unawaited(_tts?.stop());
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    final timeline = _timeline;
    if (!_playing || timeline == null) return;
    if (_audioSync && _tts != null) {
      unawaited(_speakStep(_step));
    } else {
      _timer = Timer(const Duration(milliseconds: 2400), () {
        if (!mounted || !_playing) return;
        _advance();
      });
    }
  }

  Future<void> _speakStep(int index) async {
    final timeline = _timeline;
    if (timeline == null) return;
    final text = timeline.steps[index].narration ?? '';
    try {
      await _ttsReady;
      if (!mounted || !_playing || !_audioSync || _step != index) return;
      if (text.trim().isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 1200));
      } else {
        await _tts?.speak(text);
      }
    } catch (_) {
      await Future<void>.delayed(const Duration(milliseconds: 1600));
    }
    if (!mounted || !_playing || !_audioSync || _step != index) return;
    _advance();
  }

  void _advance() {
    final timeline = _timeline;
    if (timeline == null) return;
    if (_step + 1 >= timeline.steps.length) {
      _timer?.cancel();
      setState(() => _playing = false);
      return;
    }
    setState(() => _step++);
    _schedule();
  }

  void _togglePlay() {
    final timeline = _timeline;
    if (timeline == null) return;
    if (_playing) {
      _cancelPlaybackTimers();
      setState(() => _playing = false);
      return;
    }
    setState(() {
      _playing = true;
      if (_step >= timeline.steps.length - 1) _step = 0;
    });
    _schedule();
  }

  void _goToStep(int index) {
    final timeline = _timeline;
    if (timeline == null) return;
    _cancelPlaybackTimers();
    setState(() => _step = index.clamp(0, timeline.steps.length - 1));
    if (_playing) _schedule();
  }

  void _toggleAudioSync(bool value) {
    _cancelPlaybackTimers();
    setState(() => _audioSync = value);
    if (_playing) _schedule();
  }

  Future<void> _export() {
    return showArtifactExportSheet(context, ref, artifact: widget.artifact);
  }

  @override
  void dispose() {
    _cancelPlaybackTimers();
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final timeline = _timeline;
    if (timeline == null) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SelectableText(widget.artifact.payloadJson ?? ''),
        ),
      );
    }
    final palette = WhiteboardPalette.fromTheme(theme);
    final currentStep = timeline.steps[_step.clamp(0, timeline.steps.length - 1)];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      timeline.title,
                      style: theme.textTheme.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Chip(
                    label: Text(
                      l10n.whiteboardStepLabel(
                        _step + 1,
                        timeline.steps.length,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              AspectRatio(
                aspectRatio: whiteboardWidth / whiteboardHeight,
                child: Container(
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InteractiveViewer(
                    transformationController: _transform,
                    minScale: 0.6,
                    maxScale: 4,
                    child: CustomPaint(
                      painter: TimelinePainter(
                        timeline: timeline,
                        visibleStep: _step,
                        palette: palette,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Slider(
                value: _step.toDouble(),
                min: 0,
                max: timeline.steps.length <= 1
                    ? 1
                    : (timeline.steps.length - 1).toDouble(),
                divisions: timeline.steps.length <= 1
                    ? null
                    : timeline.steps.length - 1,
                label: '${_step + 1}/${timeline.steps.length}',
                onChanged: (value) => _goToStep(value.round()),
              ),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    tooltip: l10n.whiteboardStepBack,
                    onPressed: _step > 0 ? () => _goToStep(_step - 1) : null,
                    icon: const Icon(Icons.skip_previous),
                  ),
                  IconButton.filled(
                    tooltip: _playing ? l10n.audioPause : l10n.audioPlay,
                    onPressed: _togglePlay,
                    icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                  ),
                  IconButton(
                    tooltip: l10n.whiteboardStepForward,
                    onPressed: _step < timeline.steps.length - 1
                        ? () => _goToStep(_step + 1)
                        : null,
                    icon: const Icon(Icons.skip_next),
                  ),
                  FilterChip(
                    label: Text(l10n.whiteboardAudioSync),
                    selected: _audioSync,
                    onSelected: _toggleAudioSync,
                  ),
                  IconButton(
                    icon: const Icon(Icons.zoom_in_map_outlined),
                    tooltip: l10n.zoomIn,
                    onPressed: _showZoomSheet,
                  ),
                  IconButton(
                    icon: const Icon(Icons.ios_share),
                    tooltip: l10n.whiteboardExport,
                    onPressed: _export,
                  ),
                ],
              ),
              if (currentStep.title != null || currentStep.narration != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (currentStep.title != null)
                        Text(
                          currentStep.title!,
                          style: theme.textTheme.titleSmall,
                        ),
                      if (currentStep.narration != null)
                        Text(
                          currentStep.narration!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
