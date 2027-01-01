import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/di/providers.dart';
import '../../features/chat/application/chat_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../features/chat/domain/chat_entities.dart';
import 'floating_glass_button.dart';

const String _pinnedChatsKey = 'pinned_chat_ids';

class GlassSideBar extends ConsumerStatefulWidget {
  const GlassSideBar({super.key});

  @override
  ConsumerState<GlassSideBar> createState() => _GlassSideBarState();
}

class _GlassSideBarState extends ConsumerState<GlassSideBar> {
  final TextEditingController _search = TextEditingController();
  final Set<String> _pinned = {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadPinned();
  }

  Future<void> _loadPinned() async {
    try {
      final raw = await ref
          .read(preferencesRepositoryProvider)
          .get(_pinnedChatsKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List && mounted) {
        setState(() {
          _pinned
            ..clear()
            ..addAll(decoded.map((e) => e.toString()));
        });
      }
    } catch (_) {
      // Ignore corrupt preference data; pins are a convenience only.
    }
  }

  Future<void> _togglePin(String sessionId) async {
    setState(() {
      if (!_pinned.remove(sessionId)) _pinned.add(sessionId);
    });
    await ref
        .read(preferencesRepositoryProvider)
        .set(_pinnedChatsKey, jsonEncode(_pinned.toList()));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final sessionsAsync = ref.watch(recentConversationsProvider);
    final path = GoRouterState.of(context).uri.path;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final drawerWidth = math.min(332.0, screenWidth * 0.88);

    void closeAndGo(String location) {
      Navigator.of(context).pop();
      context.go(location);
    }

    return Drawer(
      backgroundColor: Colors.transparent,
      elevation: 0,
      width: drawerWidth,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 8, 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: Container(
                decoration: BoxDecoration(
                  color: (isDark ? const Color(0xFF0A0A0C) : Colors.white)
                      .withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: scheme.onSurface.withValues(alpha: 0.10),
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 12, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.appTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          FloatingGlassButton(
                            icon: Icons.add,
                            label: l10n.newChat,
                            size: 38,
                            blur: false,
                            onPressed: () async {
                              await ref
                                  .read(chatControllerProvider.notifier)
                                  .newGeneralSession();
                              if (context.mounted) closeAndGo('/');
                            },
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: scheme.onSurface.withValues(alpha: 0.08)),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 10, 10),
                        children: [
                          _ModeTile(
                            icon: Icons.chat_bubble_outline,
                            label: l10n.agentChat,
                            selected: path == '/',
                            onTap: () => closeAndGo('/'),
                          ),
                          _ModeTile(
                            icon: Icons.library_books_outlined,
                            label: l10n.notebooksStudyHub,
                            selected: path.startsWith('/notebooks'),
                            onTap: () => closeAndGo('/notebooks'),
                          ),
                          _ModeTile(
                            icon: Icons.folder_open_outlined,
                            label: l10n.exportedFiles,
                            selected: path.startsWith('/exports'),
                            onTap: () => closeAndGo('/exports'),
                          ),
                          const SizedBox(height: 14),
                          Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(6, 4, 6, 6),
                            child: Text(
                              l10n.recentConversations,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(2, 0, 2, 8),
                            child: TextField(
                              controller: _search,
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search, size: 18),
                                suffixIcon: _query.isEmpty
                                    ? null
                                    : IconButton(
                                        tooltip: l10n.clearSearch,
                                        icon: const Icon(Icons.clear, size: 16),
                                        onPressed: () {
                                          _search.clear();
                                          setState(() => _query = '');
                                        },
                                      ),
                                hintText: l10n.searchChats,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                isDense: true,
                                contentPadding: const EdgeInsetsDirectional.fromSTEB(
                                  8,
                                  8,
                                  8,
                                  8,
                                ),
                              ),
                              onChanged: (value) =>
                                  setState(() => _query = value.trim().toLowerCase()),
                            ),
                          ),
                          sessionsAsync.when(
                            loading: () => const Padding(
                              padding: EdgeInsets.all(12),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                            error: (e, st) => Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(l10n.errorUnknown),
                            ),
                            data: (sessions) {
                              final filtered = _query.isEmpty
                                  ? sessions
                                  : sessions
                                        .where(
                                          (s) => s.title
                                              .toLowerCase()
                                              .contains(_query),
                                        )
                                        .toList();
                              if (filtered.isEmpty) {
                                return Padding(
                                  padding: const EdgeInsetsDirectional.fromSTEB(
                                    6,
                                    8,
                                    6,
                                    12,
                                  ),
                                  child: Text(
                                    sessions.isEmpty
                                        ? l10n.noRecentChats
                                        : l10n.noMatches,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                );
                              }
                              final sorted = [...filtered]..sort((a, b) {
                                final pa = _pinned.contains(a.id);
                                final pb = _pinned.contains(b.id);
                                if (pa != pb) return pa ? -1 : 1;
                                return b.updatedAt.compareTo(a.updatedAt);
                              });
                              return Column(
                                children: [
                                  for (final session in sorted)
                                    _RecentChatDismissible(
                                      key: ValueKey('chat_${session.id}'),
                                      session: session,
                                      pinned: _pinned.contains(session.id),
                                      onOpen: () async {
                                        await ref
                                            .read(chatControllerProvider.notifier)
                                            .openGeneral(sessionId: session.id);
                                        if (context.mounted) closeAndGo('/');
                                      },
                                      onTogglePin: () => _togglePin(session.id),
                                      onRestored: () {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text(l10n.undone)),
                                          );
                                        }
                                      },
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: scheme.onSurface.withValues(alpha: 0.08)),
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 6, 6),
                      child: Column(
                        children: [
                          _ModeTile(
                            icon: Icons.hub_outlined,
                            label: l10n.mcpServers,
                            selected: path.startsWith('/mcp'),
                            onTap: () => closeAndGo('/mcp'),
                          ),
                          _ModeTile(
                            icon: Icons.vpn_key_outlined,
                            label: l10n.byokAndModels,
                            selected: path.startsWith('/settings/byok'),
                            onTap: () => closeAndGo('/settings/byok'),
                          ),
                          _ModeTile(
                            icon: Icons.settings_outlined,
                            label: l10n.settingsTitle,
                            selected: path == '/settings',
                            onTap: () => closeAndGo('/settings'),
                          ),
                        ],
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
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final base = dark ? Colors.white : Colors.black;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 4),
      child: Material(
        color: selected
            ? base.withValues(alpha: dark ? 0.12 : 0.07)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
            child: Row(
              children: [
                Icon(icon, size: 20, color: scheme.onSurface),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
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

class _RecentChatDismissible extends ConsumerWidget {
  const _RecentChatDismissible({
    super.key,
    required this.session,
    required this.pinned,
    required this.onOpen,
    required this.onTogglePin,
    required this.onRestored,
  });

  final ChatSessionEntity session;
  final bool pinned;
  final VoidCallback onOpen;
  final VoidCallback onTogglePin;
  final VoidCallback onRestored;

  Future<void> _swipeDelete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(chatRepositoryProvider);
    final backup = await repo.backupSession(session.id);
    if (backup == null) return;
    await repo.deleteSession(session.id);
    final state = ref.read(chatControllerProvider).asData?.value;
    if (state?.sessionId == session.id) {
      await ref.read(chatControllerProvider.notifier).newGeneralSession();
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.deletedToast),
        action: SnackBarAction(
          label: l10n.undone,
          onPressed: () async {
            await repo.restoreSession(backup);
            onRestored();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey('chat_dismiss_${session.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsetsDirectional.only(bottom: 2),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: AlignmentDirectional.centerEnd,
        child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
      ),
      confirmDismiss: (_) async {
        await _swipeDelete(context, ref);
        return false;
      },
      child: _RecentChatTile(
        session: session,
        pinned: pinned,
        onOpen: onOpen,
        onTogglePin: onTogglePin,
        onDelete: () => _swipeDelete(context, ref),
      ),
    );
  }
}

class _RecentChatTile extends ConsumerWidget {
  const _RecentChatTile({
    required this.session,
    required this.pinned,
    required this.onOpen,
    required this.onTogglePin,
    required this.onDelete,
  });

  final ChatSessionEntity session;
  final bool pinned;
  final VoidCallback onOpen;
  final VoidCallback onTogglePin;
  final VoidCallback onDelete;

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: session.title);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.renameChat),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.chatTitleLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty) return;
    await ref.read(chatRepositoryProvider).renameSession(session.id, result);
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteChatTitle),
        content: Text(l10n.deleteChatMessage(session.title)),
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
    if (confirmed == true) onDelete();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        onLongPress: onTogglePin,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 2, 6),
          child: Row(
            children: [
              Icon(
                pinned ? Icons.push_pin : Icons.chat_bubble_outline,
                size: 16,
                color: pinned ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  session.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: l10n.notebookActions,
                padding: EdgeInsets.zero,
                iconSize: 18,
                onSelected: (value) {
                  if (value == 'pin') onTogglePin();
                  if (value == 'rename') _rename(context, ref);
                  if (value == 'delete') _confirmDelete(context, ref);
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'pin',
                    child: Text(pinned ? l10n.unpinChat : l10n.pinChat),
                  ),
                  PopupMenuItem(value: 'rename', child: Text(l10n.renameChat)),
                  PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
