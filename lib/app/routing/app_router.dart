import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/assistant/presentation/assistant_page.dart';
import '../../features/exports_vault/presentation/exports_vault_page.dart';
import '../../features/notebooks/presentation/home_page.dart';
import '../../features/notebooks/presentation/notebook_workspace_page.dart';
import '../../features/settings/presentation/byok_settings_page.dart';
import '../../features/settings/presentation/mcp_settings_page.dart';
import '../../features/settings/presentation/settings_page.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const AssistantPage()),
      GoRoute(path: '/notebooks', builder: (context, state) => const HomePage()),
      GoRoute(
        path: '/notebooks/:id',
        builder: (context, state) =>
            NotebookWorkspacePage(notebookId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/exports',
        builder: (context, state) => const ExportsVaultPage(),
      ),
      GoRoute(
        path: '/mcp',
        builder: (context, state) => const McpSettingsPage(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
        routes: [
          GoRoute(
            path: 'byok',
            builder: (context, state) => const ByokSettingsPage(),
          ),
        ],
      ),
    ],
  );
});
