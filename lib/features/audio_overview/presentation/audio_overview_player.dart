import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../byok/domain/byok_profile.dart';
import '../../studio/domain/studio_models.dart';
import '../../studio/presentation/artifact_export_sheet.dart';
import '../application/audio_playback_controller.dart';
import '../domain/audio_script.dart';

String _formatDuration(Duration d) {
  final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

class AudioOverviewViewer extends ConsumerStatefulWidget {
  const AudioOverviewViewer({super.key, required this.artifact});

  final StudioArtifact artifact;

  @override
  ConsumerState<AudioOverviewViewer> createState() =>
      _AudioOverviewViewerState();
}

class _AudioOverviewViewerState extends ConsumerState<AudioOverviewViewer> {
  AudioScript? _script;
  AudioPlaybackController? _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _script = AudioScript.tryDecode(widget.artifact.payloadJson);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_script != null) {
      unawaited(_setupController(_script!));
    }
  }

  Future<void> _setupController(AudioScript script) async {
    final l10nTag = Localizations.localeOf(context).toLanguageTag();
    ByokProfile? profile;
    String? key;
    try {
      final byok = ref.read(byokRepositoryProvider);
      profile = await byok.getActiveProfile();
      if (profile != null) {
        key = await byok.readApiKey(profile.id);
      }
    } catch (_) {
      profile = null;
      key = null;
    }
    if (!mounted) return;
    final controller = AudioPlaybackController(
      artifactId: widget.artifact.id,
      script: script,
      languageTag: l10nTag == 'ar' ? 'ar-SA' : 'en-US',
      profile: profile,
      apiKey: key,
      apiClient: profile == null ? null : ref.read(byokApiClientProvider),
    );
    setState(() => _controller = controller);
  }

  Future<void> _export() {
    return showArtifactExportSheet(context, ref, artifact: widget.artifact);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final script = _script;
    if (script == null) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SelectableText(widget.artifact.payloadJson ?? ''),
        ),
      );
    }
    final controller = _controller;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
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
                      script.title,
                      style: theme.textTheme.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Chip(
                    label: Text(
                      script.mode == AudioOverviewMode.dialogue
                          ? l10n.audioModeDialogue
                          : l10n.audioModeMonologue,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.ios_share),
                    tooltip: l10n.exportSheetTitle,
                    onPressed: _export,
                  ),
                ],
              ),
              if (controller == null)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                Expanded(
                  child: AnimatedBuilder(
                    animation: controller,
                    builder: (context, _) {
                      final segments = script.segments;
                      final current = controller.currentIndex.clamp(
                        0,
                        segments.length - 1,
                      );
                      final duration = controller.duration;
                      final showPosition =
                          controller.engine == AudioPlaybackEngine.byok &&
                          duration != null &&
                          duration > Duration.zero;
                      return Column(
                        children: [
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              IconButton.filled(
                                tooltip: controller.isPlaying
                                    ? l10n.audioPause
                                    : l10n.audioPlay,
                                onPressed: controller.isLoading
                                    ? null
                                    : controller.toggle,
                                icon: controller.isLoading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Icon(
                                        controller.isPlaying
                                            ? Icons.pause
                                            : Icons.play_arrow,
                                      ),
                              ),
                              IconButton(
                                tooltip: l10n.audioPrevious,
                                onPressed: current > 0
                                    ? () => controller.seekToSegment(current - 1)
                                    : null,
                                icon: const Icon(Icons.skip_previous),
                              ),
                              IconButton(
                                tooltip: l10n.audioNext,
                                onPressed: current < segments.length - 1
                                    ? () => controller.seekToSegment(current + 1)
                                    : null,
                                icon: const Icon(Icons.skip_next),
                              ),
                              const Spacer(),
                              Chip(
                                label: Text(
                                  controller.engine ==
                                          AudioPlaybackEngine.byok
                                      ? l10n.audioByokEngine
                                      : l10n.audioLocalEngine,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              const SizedBox(width: 6),
                              PopupMenuButton<double>(
                                tooltip: l10n.audioSpeedLabel,
                                onSelected: controller.setSpeed,
                                itemBuilder: (context) => [
                                  for (final speed in const [
                                    0.75,
                                    1.0,
                                    1.25,
                                    1.5,
                                    2.0,
                                  ])
                                    PopupMenuItem(
                                      value: speed,
                                      child: Text('${speed}x'),
                                    ),
                                ],
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    '${controller.speed}x',
                                    style: theme.textTheme.labelLarge,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (controller.fellBackToLocal)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                l10n.audioFallbackNotice,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.tertiary,
                                ),
                              ),
                            ),
                          if (showPosition) ...[
                            Slider(
                              value: controller.position.inMilliseconds
                                  .clamp(
                                    0,
                                    duration.inMilliseconds == 0
                                        ? 1
                                        : duration.inMilliseconds,
                                  )
                                  .toDouble(),
                              max: duration.inMilliseconds.toDouble(),
                              onChanged: (value) => controller.seekPosition(
                                Duration(milliseconds: value.round()),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _formatDuration(controller.position),
                                    style: theme.textTheme.labelSmall,
                                  ),
                                  Text(
                                    _formatDuration(duration),
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                          Slider(
                            value: current.toDouble(),
                            min: 0,
                            max: segments.length <= 1
                                ? 1
                                : (segments.length - 1).toDouble(),
                            divisions: segments.length <= 1
                                ? null
                                : segments.length - 1,
                            label: '${current + 1}/${segments.length}',
                            onChanged: (value) =>
                                controller.seekToSegment(value.round()),
                          ),
                          if (controller.errorCode != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                l10n.audioPlaybackFailed,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
                          Expanded(
                            child: ListView.builder(
                              itemCount: segments.length,
                              itemBuilder: (context, index) {
                                final segment = segments[index];
                                final active = index == current;
                                return Container(
                                  margin: const EdgeInsetsDirectional.only(
                                    bottom: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? theme
                                              .colorScheme
                                              .primaryContainer
                                        : theme
                                              .colorScheme
                                              .surfaceContainerHighest
                                              .withValues(alpha: 0.4),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: ListTile(
                                    dense: true,
                                    onTap: () =>
                                        controller.seekToSegment(index),
                                    title: Text(
                                      segment.speaker,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: active
                                                ? theme
                                                      .colorScheme
                                                      .onPrimaryContainer
                                                : theme
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                          ),
                                    ),
                                    subtitle: Text(
                                      segment.text,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: active
                                                ? theme
                                                      .colorScheme
                                                      .onPrimaryContainer
                                                : null,
                                          ),
                                    ),
                                  ),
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
          ),
        ),
      ),
    );
  }
}
