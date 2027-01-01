import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../../../core/capabilities/capability_gate.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/utils/ids.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/l10n/error_messages.dart';
import '../../../shared/widgets/glass_scaffold.dart';
import '../../../shared/widgets/glass_side_bar.dart';
import '../../byok/domain/byok_profile.dart';

class ByokSettingsPage extends ConsumerStatefulWidget {
  const ByokSettingsPage({super.key});

  @override
  ConsumerState<ByokSettingsPage> createState() => _ByokSettingsPageState();
}

class _ByokSettingsPageState extends ConsumerState<ByokSettingsPage> {
  String? _activeId;
  ByokProfile? _activeProfile;
  bool _activeHasKey = false;
  bool _testing = false;
  int? _latencyMs;
  String? _testError;
  bool _loadedActive = false;
  bool _fallbackEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadActive();
  }

  Future<void> _loadActive() async {
    final repo = ref.read(byokRepositoryProvider);
    final id = await repo.getActiveProfileId();
    final fallback = await repo.getFallbackRoutingEnabled();
    final profile = await repo.getActiveProfile();
    final hasKey = profile == null ? false : await repo.hasApiKey(profile.id);
    if (!mounted) return;
    setState(() {
      _activeId = id;
      _activeProfile = profile;
      _activeHasKey = hasKey;
      _fallbackEnabled = fallback;
      _loadedActive = true;
    });
  }

  Future<void> _testActive() async {
    final profile = _activeProfile;
    if (profile == null || _testing) return;
    setState(() {
      _testing = true;
      _latencyMs = null;
      _testError = null;
    });
    final stopwatch = Stopwatch()..start();
    try {
      final key = await ref.read(byokRepositoryProvider).readApiKey(
        profile.id,
      );
      await ref
          .read(byokApiClientProvider)
          .validateKey(profile: profile, apiKey: key);
      stopwatch.stop();
      if (!mounted) return;
      setState(() => _latencyMs = stopwatch.elapsedMilliseconds);
    } catch (e) {
      stopwatch.stop();
      if (!mounted) return;
      setState(() => _testError = e is AppFailure ? e.code : 'network');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _editProfile([ByokProfile? existing]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsetsDirectional.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _ByokProfileForm(existing: existing),
      ),
    );
    if (saved == true && mounted) {
      await _loadActive();
    }
  }

  Future<void> _setActive(ByokProfile profile) async {
    await ref.read(byokRepositoryProvider).setActiveProfile(profile.id);
    if (mounted) setState(() => _activeId = profile.id);
  }

  Future<void> _delete(ByokProfile profile) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteProfileTitle),
        content: Text(l10n.deleteProfileMessage(profile.displayName)),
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
    await ref.read(byokRepositoryProvider).delete(profile.id);
    if (mounted) await _loadActive();
  }

  String _capabilityLabel(AppLocalizations l10n, Capability cap) {
    return switch (cap) {
      Capability.text => l10n.capabilityText,
      Capability.vision => l10n.capabilityVision,
      Capability.pdfNative => l10n.capabilityPdfNative,
      Capability.audioTts => l10n.capabilityAudioTts,
      Capability.audioStt => l10n.capabilityAudioStt,
      Capability.imageGen => l10n.capabilityImageGen,
      Capability.structuredJson => l10n.capabilityStructuredJson,
      Capability.streaming => l10n.capabilityStreaming,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final profilesAsync = ref.watch(byokProfilesProvider);

    return GlassScaffold(
      title: l10n.byokSettingsTitle,
      showMenu: true,
      showBack: true,
      drawer: const GlassSideBar(),
      floatingBottom: FloatingActionButton.extended(
        onPressed: () => _editProfile(),
        icon: const Icon(Icons.add),
        label: Text(l10n.addProfile),
      ),
      body: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 8),
            child: Row(
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.byokDescription,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 10, 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.55,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.09),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _activeProfile == null
                        ? Icons.key_off_outlined
                        : Icons.verified_user_outlined,
                    size: 20,
                    color: _activeProfile == null
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _activeProfile == null
                              ? l10n.noProfiles
                              : '${_activeProfile!.displayName} · ${_activeProfile!.providerId}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _StatusChip(
                              label: _activeHasKey
                                  ? l10n.apiKeyHealthy
                                  : l10n.noApiKeySet,
                              ok: _activeHasKey,
                            ),
                            if (_activeProfile?.defaultTextModel != null)
                              _StatusChip(
                                label:
                                    '${l10n.modelLabel}: ${_activeProfile!.defaultTextModel}',
                                ok: true,
                                neutral: true,
                              ),
                            if (_latencyMs != null)
                              _StatusChip(
                                label: '${l10n.latencyLabel}: $_latencyMs ms',
                                ok: true,
                              ),
                            if (_testError != null)
                              _StatusChip(
                                label: localizedError(l10n, _testError!),
                                ok: false,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  TextButton.icon(
                    onPressed: _activeProfile == null || _testing
                        ? null
                        : _testActive,
                    icon: _testing
                        ? const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.speed_outlined, size: 16),
                    label: Text(l10n.testConnection),
                  ),
                ],
              ),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.alt_route),
            title: Text(l10n.fallbackRoutingLabel),
            subtitle: Text(l10n.fallbackRoutingDescription),
            value: _fallbackEnabled,
            onChanged: (value) async {
              setState(() => _fallbackEnabled = value);
              await ref
                  .read(byokRepositoryProvider)
                  .setFallbackRoutingEnabled(value);
            },
          ),
          const Divider(height: 1),
          Expanded(
            child: profilesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => Center(
                child: Text(localizedError(l10n, 'unknown')),
              ),
              data: (profiles) {
                if (profiles.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.noProfiles,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    for (final profile in profiles)
                      _ProfileCard(
                        profile: profile,
                        isActive: _loadedActive && profile.id == _activeId,
                        capabilityLabel: (c) => _capabilityLabel(l10n, c),
                        onEdit: () => _editProfile(profile),
                        onDelete: () => _delete(profile),
                        onSetActive: () => _setActive(profile),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.ok,
    this.neutral = false,
  });

  final String label;
  final bool ok;
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = neutral
        ? scheme.onSurface.withValues(alpha: 0.06)
        : ok
        ? scheme.primaryContainer.withValues(alpha: 0.75)
        : scheme.errorContainer;
    final textColor = neutral
        ? scheme.onSurfaceVariant
        : ok
        ? scheme.onPrimaryContainer
        : scheme.onErrorContainer;
    return Container(
      constraints: const BoxConstraints(maxWidth: 210),
      padding: const EdgeInsetsDirectional.fromSTEB(7, 2, 7, 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: textColor),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.isActive,
    required this.capabilityLabel,
    required this.onEdit,
    required this.onDelete,
    required this.onSetActive,
  });

  final ByokProfile profile;
  final bool isActive;
  final String Function(Capability) capabilityLabel;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onSetActive;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 6),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              profile.displayName,
                              style: theme.textTheme.titleMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isActive) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                l10n.activeProfileBadge,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${profile.providerId} · ${profile.defaultTextModel ?? ''}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: l10n.edit,
                  onPressed: onEdit,
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.delete,
                  onPressed: onDelete,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final cap in profile.capabilities)
                  Chip(
                    label: Text(capabilityLabel(cap)),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
              ],
            ),
            if (!isActive && profile.isEnabled)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 4),
                child: TextButton.icon(
                  onPressed: onSetActive,
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(l10n.setActiveProfile),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ByokProfileForm extends ConsumerStatefulWidget {
  const _ByokProfileForm({this.existing});

  final ByokProfile? existing;

  @override
  ConsumerState<_ByokProfileForm> createState() => _ByokProfileFormState();
}

class _ByokProfileFormState extends ConsumerState<_ByokProfileForm> {
  late final String _applicationId;
  late ProviderPreset _preset = providerPresets.firstWhere(
    (p) => p.id == (widget.existing?.providerId ?? 'openai'),
    orElse: () => providerPresets.last,
  );
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.displayName ?? _preset.label,
  );
  late final TextEditingController _baseUrl = TextEditingController(
    text: widget.existing?.baseUrl ?? _preset.baseUrl,
  );
  late final TextEditingController _textModel = TextEditingController(
    text: widget.existing?.defaultTextModel ?? '',
  );
  late final TextEditingController _visionModel = TextEditingController(
    text: widget.existing?.defaultVisionModel ?? '',
  );
  late final TextEditingController _imageModel = TextEditingController(
    text: widget.existing?.defaultImageModel ?? '',
  );
  late final TextEditingController _audioModel = TextEditingController(
    text: widget.existing?.defaultAudioModel ?? '',
  );
  final TextEditingController _apiKey = TextEditingController();
  late Set<Capability> _capabilities = {
    ...(widget.existing?.capabilities ?? _preset.defaultCapabilities),
  };
  late bool _enabled = widget.existing?.isEnabled ?? true;
  bool _clearKey = false;
  bool _hasStoredKey = false;
  bool _validating = false;
  bool _fetchingModels = false;
  String? _fetchMessage;
  String? _validationMessage;
  bool _validationOk = false;

  @override
  void initState() {
    super.initState();
    _applicationId = widget.existing?.id ?? newId();
    _loadKeyPresence();
  }

  Future<void> _loadKeyPresence() async {
    final exists = await ref
        .read(byokRepositoryProvider)
        .hasApiKey(_applicationId);
    if (!mounted) return;
    setState(() => _hasStoredKey = exists);
  }

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _textModel.dispose();
    _visionModel.dispose();
    _imageModel.dispose();
    _audioModel.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  ByokProfile _buildProfile() {
    String? textOrNull(TextEditingController c) {
      final v = c.text.trim();
      return v.isEmpty ? null : v;
    }

    return ByokProfile(
      id: _applicationId,
      providerId: _preset.id,
      displayName: _name.text.trim().isEmpty
          ? _preset.label
          : _name.text.trim(),
      baseUrl: textOrNull(_baseUrl),
      defaultTextModel: textOrNull(_textModel),
      defaultVisionModel: textOrNull(_visionModel),
      defaultImageModel: textOrNull(_imageModel),
      defaultAudioModel: textOrNull(_audioModel),
      capabilities: _capabilities,
      isEnabled: _enabled,
    );
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final profile = _buildProfile();
    final key = _apiKey.text.trim();
    try {
      await ref
          .read(byokRepositoryProvider)
          .save(
            profile,
            apiKey: key.isEmpty ? null : key,
            clearKey: _clearKey,
          );
    } catch (e) {
      if (!mounted) return;
      final code = e is AppFailure ? e.code : 'unknown';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(localizedError(l10n, code))));
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _fetchModels() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _fetchingModels = true;
      _fetchMessage = null;
    });
    try {
      final profile = _buildProfile();
      final repo = ref.read(byokRepositoryProvider);
      final key = _apiKey.text.trim().isNotEmpty
          ? _apiKey.text.trim()
          : (await repo.readApiKey(profile.id));
      final models = await ref
          .read(byokApiClientProvider)
          .fetchModels(profile: profile, apiKey: key);
      if (!mounted) return;
      if (models.isEmpty) {
        setState(() => _fetchMessage = l10n.noModelsReturned);
        return;
      }
      final selected = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.selectModelTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.selectModelHint,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: models.length,
                    itemBuilder: (context, index) {
                      final model = models[index];
                      return ListTile(
                        title: Text(model),
                        selected: _textModel.text.trim() == model,
                        onTap: () => Navigator.of(context).pop(model),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (selected != null && mounted) {
        setState(() => _textModel.text = selected);
      }
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() => _fetchMessage = localizedError(l10n, e.code));
    } catch (_) {
      if (!mounted) return;
      setState(() => _fetchMessage = l10n.fetchModelsFailed);
    } finally {
      if (mounted) setState(() => _fetchingModels = false);
    }
  }

  Future<void> _validate() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _validating = true;
      _validationMessage = null;
    });
    try {
      final profile = _buildProfile();
      final repo = ref.read(byokRepositoryProvider);
      final key = _apiKey.text.trim().isNotEmpty
          ? _apiKey.text.trim()
          : (await repo.readApiKey(profile.id));
      final ok = await ref
          .read(byokApiClientProvider)
          .validateKey(profile: profile, apiKey: key);
      if (!mounted) return;
      setState(() {
        _validationOk = ok;
        _validationMessage = ok ? l10n.keyValid : l10n.keyInvalid;
      });
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _validationOk = false;
        _validationMessage = localizedError(l10n, e.code);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _validationOk = false;
        _validationMessage = l10n.keyInvalid;
      });
    } finally {
      if (mounted) setState(() => _validating = false);
    }
  }

  String _capabilityLabel(AppLocalizations l10n, Capability cap) {
    return switch (cap) {
      Capability.text => l10n.capabilityText,
      Capability.vision => l10n.capabilityVision,
      Capability.pdfNative => l10n.capabilityPdfNative,
      Capability.audioTts => l10n.capabilityAudioTts,
      Capability.audioStt => l10n.capabilityAudioStt,
      Capability.imageGen => l10n.capabilityImageGen,
      Capability.structuredJson => l10n.capabilityStructuredJson,
      Capability.streaming => l10n.capabilityStreaming,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isEdit = widget.existing != null;
    final nameValid =
        _name.text.trim().isNotEmpty &&
        ((_baseUrl.text.trim().isNotEmpty));
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.86,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isEdit ? l10n.editProfile : l10n.addProfile,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: l10n.close,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
                children: [
                  DropdownButtonFormField<ProviderPreset>(
                    initialValue: _preset,
                    decoration: InputDecoration(
                      labelText: l10n.providerLabel,
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      for (final preset in providerPresets)
                        DropdownMenuItem(
                          value: preset,
                          child: Text(preset.label),
                        ),
                    ],
                    onChanged: (preset) {
                      if (preset == null) return;
                      setState(() {
                        _preset = preset;
                        if (_baseUrl.text.trim().isEmpty ||
                            providerPresets.any(
                              (p) => p.baseUrl == _baseUrl.text.trim(),
                            )) {
                          _baseUrl.text = preset.baseUrl;
                        }
                        if (_name.text.trim().isEmpty ||
                            providerPresets.any(
                              (p) => p.label == _name.text.trim(),
                            )) {
                          _name.text = preset.label;
                        }
                        _capabilities = {...preset.defaultCapabilities};
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _name,
                    decoration: InputDecoration(
                      labelText: l10n.displayNameLabel,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _baseUrl,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: l10n.baseUrlLabel,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _fetchingModels ? null : _fetchModels,
                    icon: _fetchingModels
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh),
                    label: Text(
                      _fetchingModels ? l10n.fetchingModels : l10n.fetchModels,
                    ),
                  ),
                  if (_fetchMessage != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: 6),
                      child: Text(
                        _fetchMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _textModel,
                    decoration: InputDecoration(
                      labelText: l10n.textModelLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _visionModel,
                    decoration: InputDecoration(
                      labelText: l10n.visionModelLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _imageModel,
                    decoration: InputDecoration(
                      labelText: l10n.imageModelLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _audioModel,
                    decoration: InputDecoration(
                      labelText: l10n.audioModelLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _apiKey,
                    obscureText: true,
                    enabled: !_clearKey,
                    decoration: InputDecoration(
                      labelText: l10n.apiKeyLabel,
                      helperText: _hasStoredKey && !_clearKey
                          ? l10n.apiKeyStoredHint
                          : null,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  if (_hasStoredKey)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _clearKey,
                      onChanged: (v) =>
                          setState(() => _clearKey = v ?? false),
                      title: Text(l10n.clearApiKey),
                    ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _enabled,
                    onChanged: (v) => setState(() => _enabled = v),
                    title: Text(l10n.enabledLabel),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.capabilitiesLabel,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final cap in Capability.values)
                        FilterChip(
                          label: Text(_capabilityLabel(l10n, cap)),
                          selected: _capabilities.contains(cap),
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _capabilities.add(cap);
                              } else {
                                _capabilities.remove(cap);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _validating ? null : _validate,
                    icon: _validating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_user_outlined),
                    label: Text(l10n.validateKey),
                  ),
                  if (_validationMessage != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: 8),
                      child: Text(
                        _validationMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _validationOk
                              ? theme.colorScheme.primary
                              : theme.colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: nameValid ? _save : null,
                    child: Text(l10n.save),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
