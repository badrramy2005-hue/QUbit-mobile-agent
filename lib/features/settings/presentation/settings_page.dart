import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di/providers.dart';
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
  bool _hasSearchKey = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadAsync();
  }

  Future<void> _loadAsync() async {
    final exportUri = await ref
        .read(externalExportManagerProvider)
        .getExportDirectoryUri();
    final search = ref.read(webSearchServiceProvider);
    final endpoint = await search.getEndpoint();
    final hasKey = await search.hasApiKey();
    if (!mounted) return;
    setState(() {
      _exportDirectoryUri = exportUri;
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
        padding: const EdgeInsetsDirectional.fromSTEB(14, 76, 14, 32),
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
                    Directionality.of(context) == TextDirection.rtl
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
                    Directionality.of(context) == TextDirection.rtl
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
                Text(
                  l10n.exportDirectoryLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hasDirectory
                      ? Uri.decodeComponent(_exportDirectoryUri!)
                      : (_loaded
                            ? l10n.exportDirectoryNotSet
                            : l10n.exporting),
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
