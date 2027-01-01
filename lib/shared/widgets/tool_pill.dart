import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/di/providers.dart';
import '../../features/chat/domain/tool_trace.dart';
import '../../l10n/generated/app_localizations.dart';

/// Inline expandable Tool Activity Pill rendered inside assistant chat bubbles.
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final entry = widget.entry;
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
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: scheme.onSurface.withValues(alpha: 0.09),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              setState(() => _expanded = !_expanded);
              if (_expanded && widget.onFetchDetail != null &&
                  (entry.detail == null || entry.detail!.isEmpty)) {
                setState(() {
                  _detailFuture = widget.onFetchDetail!();
                });
              }
            },
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 10, 8),
              child: Row(
                children: [
                  if (entry.status == ToolTraceStatus.running)
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    )
                  else
                    Icon(icon, size: 16, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      summary == null || summary.isEmpty
                          ? '${entry.name} · $label'
                          : '${entry.name} · $label · $summary',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: color,
                      ),
                    ),
                  ),
                  if (entry.status == ToolTraceStatus.completed &&
                      entry.actionKind == 'openFile' &&
                      entry.actionUri != null)
                    TextButton(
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
                      child: Text(l10n.toolOpenFile),
                    ),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 10),
              child: FutureBuilder<String?>(
                future: _detailFuture,
                builder: (context, snapshot) {
                  final detail =
                      snapshot.data ?? entry.detail ?? entry.summary ?? '';
                  return SizedBox(
                    width: double.infinity,
                    child: Text(
                      detail.isEmpty ? l10n.toolNoDetails : detail,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
