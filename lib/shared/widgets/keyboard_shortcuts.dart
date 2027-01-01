import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routing/app_router.dart';
import '../../features/chat/application/chat_controller.dart';
import '../../l10n/generated/app_localizations.dart';

/// Desktop/web keyboard shortcuts: Ctrl+K command palette, Ctrl+N new chat,
/// Ctrl+/ shortcut help. No-ops on touch-only devices without a keyboard.
class AppShortcutScope extends ConsumerStatefulWidget {
  const AppShortcutScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppShortcutScope> createState() => _AppShortcutScopeState();
}

class _AppShortcutScopeState extends ConsumerState<AppShortcutScope> {
  Future<void> _newChat() async {
    HapticFeedback.lightImpact();
    await ref.read(chatControllerProvider.notifier).newGeneralSession();
    ref.read(routerProvider).go('/');
  }

  Future<void> _showCommandPalette() async {
    final navContext = rootNavigatorKey.currentContext;
    if (navContext == null) return;
    final l10n = AppLocalizations.of(navContext);
    await showModalBottomSheet<void>(
      context: navContext,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => _CommandPalette(
        l10n: l10n,
        onSelect: (location) {
          Navigator.of(sheetContext).pop();
          if (location == 'new_chat') {
            _newChat();
          } else {
            ref.read(routerProvider).go(location);
          }
        },
      ),
    );
  }

  Future<void> _showShortcutsHelp() async {
    final navContext = rootNavigatorKey.currentContext;
    if (navContext == null) return;
    final l10n = AppLocalizations.of(navContext);
    await showDialog<void>(
      context: navContext,
      builder: (context) => AlertDialog(
        title: Text(l10n.shortcutsTitle),
        content: Text(l10n.shortcutsHint),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true):
            _newChat,
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true): _newChat,
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _showCommandPalette,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            _showCommandPalette,
        const SingleActivator(LogicalKeyboardKey.slash, control: true):
            _showShortcutsHelp,
        const SingleActivator(LogicalKeyboardKey.slash, meta: true):
            _showShortcutsHelp,
      },
      child: Focus(autofocus: true, child: widget.child),
    );
  }
}

class _CommandPalette extends StatefulWidget {
  const _CommandPalette({required this.l10n, required this.onSelect});

  final AppLocalizations l10n;
  final ValueChanged<String> onSelect;

  @override
  State<_CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<_CommandPalette> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final commands = <(String, String, IconData)>[
      ('new_chat', l10n.newChat, Icons.add_comment_outlined),
      ('/', l10n.agentChat, Icons.chat_bubble_outline),
      ('/notebooks', l10n.notebooksStudyHub, Icons.library_books_outlined),
      ('/exports', l10n.exportedFiles, Icons.folder_open_outlined),
      ('/mcp', l10n.mcpServers, Icons.hub_outlined),
      ('/settings/byok', l10n.byokAndModels, Icons.vpn_key_outlined),
      ('/settings', l10n.settingsTitle, Icons.settings_outlined),
    ];
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? commands
        : commands.where((c) => c.$2.toLowerCase().contains(q)).toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
                child: TextField(
                  autofocus: true,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: l10n.searchChats,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    isDense: true,
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final command in filtered)
                      ListTile(
                        leading: Icon(command.$3),
                        title: Text(
                          command.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => widget.onSelect(command.$1),
                      ),
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(child: Text(l10n.noMatches)),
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
