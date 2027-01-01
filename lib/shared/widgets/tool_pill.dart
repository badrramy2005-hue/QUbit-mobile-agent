import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/di/providers.dart';
import '../../features/chat/domain/tool_trace.dart';
import '../../features/settings/application/settings_controller.dart';
import '../../l10n/generated/app_localizations.dart';

/// Collapsible glass Tool Card rendered inside assistant chat bubbles.
/// Shows Running/Completed/Failed state, elapsed duration, result summary,
/// detail, open/share actions and an optional hidden-by-default raw JSON
/// inspector.
class ToolPill extends ConsumerStatefulWidget {
  const ToolPill({
    super.key,
    required this.entry,
    this.onFetchDetail,
  });

  final ToolTraceEntry entry;
  final Future<String?> Function()? onFetchDetail;

  @override
  ConsumerState<ToolPill> createState() => _ToolPillState();
}

class _ToolPillState extends ConsumerState<ToolPill> {
  bool _expanded = false;
  late Future<String?> _detailFuture = Future<String?>.value(
    widget.entry.detail,
  );

  @override
  void didUpdateWidget(covariant ToolPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.detail != widget.entry.detail) {
      _detailFuture = Future<String?>.value(widget.entry.detail);
    }
  }

  String _durationLabel() {
    final ms = widget.entry.durationMs;
    if (ms == null) return '';
    if (ms < 1000) return '${ms}ms';
    return '${(ms / 1000).toStringAsFixed(1)}s';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final entry = widget.entry;
    final showJson =
        ref.watch(settingsControllerProvider).asData?.value.showToolJson ??
        false;
    final (icon, color, label) = switch (entry.status) {
      ToolTraceStatus.running => (
        Icons.autorenew,
        scheme.onSurfaceVariant,
        l10n.toolRunning,
      ),
      ToolTraceStatus.completed => (
        Icons.check_circle_outline,
        scheme.onSurface,
        l10n.toolCompleted,
      ),
      ToolTraceStatus.failed => (
        Icons.error_outline,
        scheme.error,
        l10n.toolFailed,
      ),
    };
    final summary = entry.summary?.trim();
    final hasFileAction =
        entry.status == ToolTraceStatus.completed &&
        entry.actionKind == 'openFile' &&
        entry.actionUri != null;
    final duration = _durationLabel();
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: scheme.onSurface.withValues(alpha: 0.10),
          width: 1,
        ),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            (dark ? Colors.white : Colors.black).withValues(alpha: 0.05),
            (dark ? Colors.white : Colors.black).withValues(alpha: 0.01),
          ],
        ),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  setState(() => _expanded = !_expanded);
                  if (_expanded &&
                      widget.onFetchDetail != null &&
                      (entry.detail == null || entry.detail!.isEmpty)) {
                    setState(() {
                      _detailFuture = widget.onFetchDetail!();
                    });
                  }
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 8, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: scheme.onSurface.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: entry.status == ToolTraceStatus.running
                            ? Padding(
                                padding: const EdgeInsets.all(8),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: color,
                                ),
                              )
                            : Icon(icon, size: 16, color: color),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    entry.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsetsDirectional.fromSTEB(
                                    6,
                                    1,
                                    6,
                                    1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.onSurface.withValues(
                                      alpha: 0.06,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    duration.isEmpty
                                        ? label
                                        : '$label · $duration',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                      color: color,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (summary != null && summary.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  summary,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (entry.status == ToolTraceStatus.running)
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 1.5),
                        ),
                      const SizedBox(width: 4),
                      Icon(
                        _expanded ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (entry.status == ToolTraceStatus.running)
              const LinearProgressIndicator(minHeight: 1.5),
            if (_expanded) ...[
              Divider(
                height: 1,
                color: scheme.onSurface.withValues(alpha: 0.08),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FutureBuilder<String?>(
                      future: _detailFuture,
                      builder: (context, snapshot) {
                        final detail =
                            snapshot.data ??
                            entry.detail ??
                            entry.summary ??
                            '';
                        return SizedBox(
                          width: double.infinity,
                          child: SelectableText(
                            detail.isEmpty ? l10n.toolNoDetails : detail,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                        );
                      },
                    ),
                    if (showJson &&
                        entry.argumentsJson != null &&
                        entry.argumentsJson!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: scheme.onSurface.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: scheme.onSurface.withValues(alpha: 0.08),
                          ),
                        ),
                        child: SelectableText(
                          entry.argumentsJson!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                    if (hasFileAction) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              final ok = await ref
                                  .read(externalExportManagerProvider)
                                  .openFile(entry.actionUri!);
                              if (!context.mounted) return;
                              if (!ok) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(l10n.openFailed)),
                                );
                              }
                            },
                            icon: const Icon(Icons.open_in_new, size: 15),
                            label: Text(l10n.toolOpenAction),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final ok = await ref
                                  .read(externalExportManagerProvider)
                                  .shareFile(entry.actionUri!);
                              if (!context.mounted) return;
                              if (!ok) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(l10n.openFailed)),
                                );
                              }
                            },
                            icon: const Icon(Icons.ios_share, size: 15),
                            label: Text(l10n.toolExportAction),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final path =
                                  entry.detail ?? entry.actionUri ?? '';
                              await Clipboard.setData(
                                ClipboardData(text: path),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.pathCopied)),
                              );
                            },
                            icon: const Icon(Icons.copy_outlined, size: 15),
                            label: Text(l10n.copyPath),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
