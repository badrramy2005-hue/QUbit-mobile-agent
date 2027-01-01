import 'dart:convert';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/di/providers.dart';
import '../../../core/export/external_export_manager.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/glass_scaffold.dart';
import '../../../shared/widgets/glass_side_bar.dart';
import '../../notebooks/application/backup_service.dart';
import '../application/settings_controller.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final TextEditingController _searchEndpoint = TextEditingController();
  final TextEditingController _searchKey = TextEditingController();
  String? _exportDirectoryUri;
  String? _rootLabel;
  String? _storageStatus;
  ExportVerification? _lastVerification;
  bool _hasSearchKey = false;
  bool _loaded = false;
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _loadAsync();
  }

  Future<void> _loadAsync() async {
    final manager = ref.read(externalExportManagerProvider);
    final exportUri = await manager.getExportDirectoryUri();
    final root = await manager.effectiveExportRootLabel();
    final status = await manager.storageAccessStatus();
    final verification = await manager.getLastVerification();
    final search = ref.read(webSearchServiceProvider);
    final endpoint = await search.getEndpoint();
    final hasKey = await search.hasApiKey();
    if (!mounted) return;
    setState(() {
      _exportDirectoryUri = exportUri;
      _rootLabel = root;
      _storageStatus = status;
      _lastVerification = verification;
      _searchEndpoint.text = endpoint;
      _hasSearchKey = hasKey;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _searchEndpoint.dispose();
    _searchKey.dispose();
    super.dispose();
  }

  Future<void> _chooseFolder() async {
    final l10n = AppLocalizations.of(context);
    try {
      final uri = await ref
          .read(externalExportManagerProvider)
          .pickExportDirectory();
      if (!mounted) return;
      if (uri != null) setState(() => _exportDirectoryUri = uri);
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
    setState(() => _exportDirectoryUri = null);
    await _loadAsync();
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
      await _loadAsync();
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

  Future<void> _saveSearch() async {
    final l10n = AppLocalizations.of(context);
    final search = ref.read(webSearchServiceProvider);
    await search.setEndpoint(_searchEndpoint.text.trim());
    final key = _searchKey.text.trim();
    if (key.isNotEmpty) {
      await search.saveApiKey(key);
      _searchKey.clear();
      _hasSearchKey = true;
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.save)));
  }

  Future<void> _clearSearchKey() async {
    await ref.read(webSearchServiceProvider).clearApiKey();
    if (!mounted) return;
    setState(() => _hasSearchKey = false);
  }

  Future<void> _exportBackup() async {
    final l10n = AppLocalizations.of(context);
    try {
      final json = await ref.read(backupServiceProvider).exportJson();
      await FilePicker.saveFile(
        fileName: 'qubit_agent_backup.json',
        bytes: Uint8List.fromList(utf8.encode(json)),
        mimeType: 'application/json',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.backupExportSuccess)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.errorUnknown)));
    }
  }

  Future<void> _importBackup() async {
    final l10n = AppLocalizations.of(context);
    final PlatformFile? file;
    try {
      file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.backupImportFailed)));
      return;
    }
    final selected = file;
    if (selected == null) return;
    String raw;
    try {
      final bytes = await selected.readAsBytes();
      raw = utf8.decode(bytes);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.backupImportFailed)));
      return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.backupImportTitle),
        content: Text(l10n.backupImportMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.backupImport),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(backupServiceProvider).importJson(raw);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.backupImportSuccess)));
    } on BackupException {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.backupImportFailed)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.backupImportFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings =
        ref.watch(settingsControllerProvider).asData?.value ??
        const AppSettings.system();
    final controller = ref.read(settingsControllerProvider.notifier);
    final hasDirectory =
        _exportDirectoryUri != null && _exportDirectoryUri!.isNotEmpty;

    return GlassScaffold(
      title: l10n.settingsTitle,
      drawer: const GlassSideBar(),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 14, 32),
        children: [
          _SettingsCard(
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.vpn_key_outlined),
                  title: Text(l10n.byokSettingsTitle),
                  subtitle: Text(
                    l10n.byokDescription,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Icon(
                    Directionality.of(context) == ui.TextDirection.rtl
                        ? Icons.chevron_left
                        : Icons.chevron_right,
                  ),
                  onTap: () => context.push('/settings/byok'),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.hub_outlined),
                  title: Text(l10n.mcpServersTitle),
                  subtitle: Text(
                    l10n.mcpDescription,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Icon(
                    Directionality.of(context) == ui.TextDirection.rtl
                        ? Icons.chevron_left
                        : Icons.chevron_right,
                  ),
                  onTap: () => context.push('/mcp'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _SettingsCard(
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
                    if (_storageStatus != null)
                      Text(
                        _storageStatus!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _rootLabel ??
                      (hasDirectory
                          ? Uri.decodeComponent(_exportDirectoryUri!)
                          : (_loaded
                                ? l10n.exportDirectoryNotSet
                                : l10n.exporting)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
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
                      TextButton(
                        onPressed: _resetFolder,
                        child: Text(l10n.resetFolder),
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
                  ],
                ),
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: scheme.onSurface.withValues(alpha: 0.08),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.exportDiagnosticsTitle,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.storageAccessLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  _storageStatus ?? '—',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.lastVerificationLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (_lastVerification == null)
                  Text(
                    l10n.neverExported,
                    style: theme.textTheme.bodySmall,
                  )
                else
                  Row(
                    children: [
                      Icon(
                        _lastVerification!.verified
                            ? Icons.verified_outlined
                            : Icons.error_outline,
                        size: 15,
                        color: _lastVerification!.verified
                            ? scheme.primary
                            : scheme.error,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '${_lastVerification!.verified ? l10n.verifiedStatus : l10n.failedStatus}'
                          ' · ${_sizeLabelBytes(_lastVerification!.sizeBytes)}'
                          ' · ${DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(_lastVerification!.timestamp))}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                if (_lastVerification != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      _lastVerification!.path,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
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
          ),
          const SizedBox(height: 12),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.toolWebSearch,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchEndpoint,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: l10n.webSearchEndpointLabel,
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchKey,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: l10n.webSearchKeyLabel,
                    hintText: _hasSearchKey ? l10n.webSearchKeyStoredHint : null,
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _saveSearch,
                      child: Text(l10n.save),
                    ),
                    if (_hasSearchKey)
                      TextButton(
                        onPressed: _clearSearchKey,
                        child: Text(l10n.webSearchClearKey),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.settingsTheme, style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                Text(
                  l10n.settingsContrast,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in AppContrastPreset.values)
                      ChoiceChip(
                        label: Text(switch (preset) {
                          AppContrastPreset.obsidian => l10n.contrastObsidian,
                          AppContrastPreset.charcoal => l10n.contrastCharcoal,
                          AppContrastPreset.white => l10n.contrastWhite,
                        }),
                        selected: settings.contrastPreset == preset,
                        onSelected: (_) => controller.setContrastPreset(preset),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.data_object_outlined),
                  title: Text(l10n.showToolJson),
                  subtitle: Text(
                    l10n.showToolJsonHint,
                    style: theme.textTheme.bodySmall,
                  ),
                  value: settings.showToolJson,
                  onChanged: (value) => controller.setShowToolJson(value),
                ),
                RadioGroup<ThemeMode>(
                  groupValue: settings.themeMode,
                  onChanged: (value) {
                    if (value != null) controller.setThemeMode(value);
                  },
                  child: Column(
                    children: [
                      for (final mode in ThemeMode.values)
                        RadioListTile<ThemeMode>(
                          contentPadding: EdgeInsets.zero,
                          value: mode,
                          title: Text(switch (mode) {
                            ThemeMode.system => l10n.themeSystem,
                            ThemeMode.light => l10n.themeLight,
                            ThemeMode.dark => l10n.themeDark,
                          }),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                const SizedBox(height: 8),
                Text(l10n.settingsLanguage, style: theme.textTheme.titleSmall),
                RadioGroup<AppLocaleMode>(
                  groupValue: settings.localeMode,
                  onChanged: (value) {
                    if (value != null) controller.setLocaleMode(value);
                  },
                  child: Column(
                    children: [
                      for (final mode in AppLocaleMode.values)
                        RadioListTile<AppLocaleMode>(
                          contentPadding: EdgeInsets.zero,
                          value: mode,
                          title: Text(switch (mode) {
                            AppLocaleMode.system => l10n.languageSystem,
                            AppLocaleMode.en => l10n.languageEnglish,
                            AppLocaleMode.ar => l10n.languageArabic,
                          }),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.backupExport,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _exportBackup,
                      icon: const Icon(Icons.upload_file_outlined, size: 18),
                      label: Text(l10n.backupExport),
                    ),
                    OutlinedButton.icon(
                      onPressed: _importBackup,
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: Text(l10n.backupImport),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _sizeLabelBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: scheme.onSurface.withValues(alpha: 0.09),
          width: 1,
        ),
      ),
      child: child,
    );
  }
}
