import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/di/providers.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/mcp/mcp_models.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/l10n/error_messages.dart';
import '../../../shared/widgets/floating_glass_button.dart';
import '../../../shared/widgets/glass_scaffold.dart';
import '../../../shared/widgets/glass_side_bar.dart';

class McpSettingsPage extends ConsumerStatefulWidget {
  const McpSettingsPage({super.key});

  @override
  ConsumerState<McpSettingsPage> createState() => _McpSettingsPageState();
}

class _McpSettingsPageState extends ConsumerState<McpSettingsPage> {
  final Map<String, List<McpTool>> _tools = {};
  final Set<String> _syncing = {};
  final Set<String> _testing = {};
  final Map<String, int> _latencyMs = {};
  final Map<String, String> _errors = {};

  Future<void> _testConnection(McpServerEntity server) async {
    if (_testing.contains(server.id)) return;
    setState(() {
      _testing.add(server.id);
      _latencyMs.remove(server.id);
    });
    final stopwatch = Stopwatch()..start();
    try {
      final tools = await ref.read(mcpServiceProvider).syncTools(server);
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        _tools[server.id] = tools;
        _latencyMs[server.id] = stopwatch.elapsedMilliseconds;
        _errors.remove(server.id);
      });
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() => _errors[server.id] = e.code);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errors[server.id] = 'mcp_unreachable');
    } finally {
      if (mounted) setState(() => _testing.remove(server.id));
    }
  }

  Future<void> _addServer([McpServerEntity? existing]) async {
    final l10n = AppLocalizations.of(context);
    final service = ref.read(mcpServiceProvider);
    var hasToken = false;
    if (existing != null) {
      hasToken = await service.hasToken(existing.id);
    }
    if (!mounted) return;
    final result = await showModalBottomSheet<_McpFormResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsetsDirectional.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: _McpServerForm(existing: existing, hasStoredToken: hasToken),
      ),
    );
    if (result == null || !mounted) return;
    try {
      final saved = await service.saveServer(
        id: existing?.id,
        name: result.name,
        endpointUrl: result.endpointUrl,
        transport: result.transport,
        isEnabled: result.isEnabled,
        token: result.token,
        clearToken: result.clearToken,
      );
      if (result.isEnabled && mounted) {
        await _sync(saved);
      }
    } catch (e) {
      if (!mounted) return;
      final code = e is AppFailure ? e.code : 'mcp_unreachable';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizedError(l10n, code))),
      );
    }
  }

  Future<void> _sync(McpServerEntity server) async {
    if (_syncing.contains(server.id)) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _syncing.add(server.id);
      _errors.remove(server.id);
    });
    try {
      final tools = await ref
          .read(mcpServiceProvider)
          .syncTools(server);
      if (!mounted) return;
      setState(() => _tools[server.id] = tools);
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() => _errors[server.id] = e.code);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizedError(l10n, e.code))),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _errors[server.id] = 'mcp_unreachable');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.errorMcpUnreachable)));
    } finally {
      if (mounted) setState(() => _syncing.remove(server.id));
    }
  }

  Future<void> _delete(McpServerEntity server) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteServerTitle),
        content: Text(l10n.deleteServerMessage(server.name)),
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
    await ref.read(mcpServiceProvider).deleteServer(server.id);
    if (mounted) setState(() => _tools.remove(server.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final serversAsync = ref.watch(mcpServersProvider);
    final service = ref.read(mcpServiceProvider);

    return GlassScaffold(
      title: l10n.mcpServersTitle,
      drawer: const GlassSideBar(),
      actions: [
        FloatingGlassButton(
          icon: Icons.add,
          tooltip: l10n.addMcpServer,
          onPressed: () => _addServer(),
        ),
      ],
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 14, 32),
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 12),
            child: Text(
              l10n.mcpDescription,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          serversAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, st) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.errorUnknown),
            ),
            data: (servers) {
              if (servers.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.hub_outlined,
                          size: 44,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.mcpServersEmpty,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => _addServer(),
                          icon: const Icon(Icons.add, size: 18),
                          label: Text(l10n.addMcpServer),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (final server in servers)
                    _ServerCard(
                      server: server,
                      tools:
                          _tools[server.id] ?? service.cachedTools(server.id),
                      syncing: _syncing.contains(server.id),
                      testing: _testing.contains(server.id),
                      latencyMs: _latencyMs[server.id],
                      errorCode: _errors[server.id],
                      onToggleEnabled: (value) async {
                        await ref
                            .read(mcpRepositoryProvider)
                            .setEnabled(server.id, value);
                      },
                      onSync: () => _sync(server),
                      onTest: () => _testConnection(server),
                      onEdit: () => _addServer(server),
                      onDelete: () => _delete(server),
                      onToggleTool: (tool, enabled) => service.toggleTool(
                        server.id,
                        tool,
                        enabled,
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

class _ServerCard extends ConsumerWidget {
  const _ServerCard({
    required this.server,
    required this.tools,
    required this.syncing,
    required this.testing,
    required this.latencyMs,
    required this.errorCode,
    required this.onToggleEnabled,
    required this.onSync,
    required this.onTest,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleTool,
  });

  final McpServerEntity server;
  final List<McpTool>? tools;
  final bool syncing;
  final bool testing;
  final int? latencyMs;
  final String? errorCode;
  final ValueChanged<bool> onToggleEnabled;
  final VoidCallback onSync;
  final VoidCallback onTest;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Future<void> Function(String tool, bool enabled) onToggleTool;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final synced = server.lastSyncedAt == null
        ? null
        : DateFormat.yMMMd(locale)
              .add_Hm()
              .format(DateTime.fromMillisecondsSinceEpoch(server.lastSyncedAt!));
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 12),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.09),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      server.name,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      server.endpointUrl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: server.isEnabled,
                onChanged: onToggleEnabled,
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text(l10n.editMcpServer),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(l10n.deleteMcpServer),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  server.transport == McpTransport.sse
                      ? l10n.mcpTransportSse
                      : l10n.mcpTransportHttp,
                ),
              ),
              if (synced != null)
                Text(
                  synced,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              OutlinedButton.icon(
                onPressed: syncing ? null : onSync,
                icon: syncing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync, size: 16),
                label: Text(syncing ? l10n.mcpSyncing : l10n.mcpSyncTools),
              ),
              if (tools != null)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(l10n.mcpToolCount(tools!.length)),
                ),
              OutlinedButton.icon(
                onPressed: testing ? null : onTest,
                icon: testing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.network_ping, size: 16),
                label: Text(
                  errorCode != null
                      ? l10n.mcpConnectionFailed
                      : latencyMs != null
                      ? l10n.mcpConnectionOk
                      : l10n.testConnection,
                ),
              ),
              if (latencyMs != null)
                Text(
                  '${l10n.latencyLabel}: $latencyMs ms',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
            ],
          ),
          if (errorCode != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                localizedError(l10n, errorCode),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (tools == null)
            Text(
              l10n.mcpNeedSync,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else if (tools!.isEmpty)
            Text(
              l10n.mcpNoTools,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else ...[
            Text(
              l10n.mcpToolsLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            for (final tool in tools!)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsetsDirectional.fromSTEB(10, 2, 4, 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tool.name,
                            style: theme.textTheme.labelLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (tool.description.trim().isNotEmpty)
                            Text(
                              tool.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Switch(
                      value: server.isToolAllowed(tool.name),
                      onChanged: (value) => onToggleTool(tool.name, value),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _McpFormResult {
  const _McpFormResult({
    required this.name,
    required this.endpointUrl,
    required this.transport,
    required this.isEnabled,
    this.token,
    this.clearToken = false,
  });

  final String name;
  final String endpointUrl;
  final McpTransport transport;
  final bool isEnabled;
  final String? token;
  final bool clearToken;
}

class _McpServerForm extends StatefulWidget {
  const _McpServerForm({this.existing, required this.hasStoredToken});

  final McpServerEntity? existing;
  final bool hasStoredToken;

  @override
  State<_McpServerForm> createState() => _McpServerFormState();
}

class _McpServerFormState extends State<_McpServerForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _endpoint = TextEditingController(
    text: widget.existing?.endpointUrl ?? '',
  );
  late final TextEditingController _token = TextEditingController();
  late McpTransport _transport = widget.existing?.transport ?? McpTransport.http;
  late bool _enabled = widget.existing?.isEnabled ?? true;
  bool _clearToken = false;

  @override
  void dispose() {
    _name.dispose();
    _endpoint.dispose();
    _token.dispose();
    super.dispose();
  }

  bool get _valid {
    final name = _name.text.trim();
    final endpoint = _endpoint.text.trim();
    final uri = Uri.tryParse(endpoint);
    return name.isNotEmpty &&
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.existing == null
                  ? l10n.addMcpServer
                  : l10n.editMcpServer,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: l10n.mcpNameLabel),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _endpoint,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: l10n.mcpEndpointLabel,
                hintText: 'https://example.com/mcp',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.mcpTransportLabel,
              style: theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(l10n.mcpTransportHttp),
                  selected: _transport == McpTransport.http,
                  onSelected: (_) =>
                      setState(() => _transport = McpTransport.http),
                ),
                ChoiceChip(
                  label: Text(l10n.mcpTransportSse),
                  selected: _transport == McpTransport.sse,
                  onSelected: (_) =>
                      setState(() => _transport = McpTransport.sse),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _token,
              obscureText: true,
              enabled: !_clearToken,
              decoration: InputDecoration(
                labelText: l10n.mcpTokenLabel,
                hintText: widget.hasStoredToken
                    ? l10n.mcpTokenStoredHint
                    : null,
              ),
            ),
            if (widget.hasStoredToken)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _clearToken,
                onChanged: (value) =>
                    setState(() => _clearToken = value ?? false),
                title: Text(l10n.mcpClearToken),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.enabledLabel),
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.cancel),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _valid
                      ? () {
                          final token = _token.text.trim();
                          Navigator.of(context).pop(
                            _McpFormResult(
                              name: _name.text.trim(),
                              endpointUrl: _endpoint.text.trim(),
                              transport: _transport,
                              isEnabled: _enabled,
                              token: token.isEmpty ? null : token,
                              clearToken: _clearToken,
                            ),
                          );
                        }
                      : null,
                  child: Text(l10n.save),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
