import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/settings/application/settings_controller.dart';
import '../l10n/generated/app_localizations.dart';
import '../shared/theme/app_theme.dart';
import '../shared/widgets/keyboard_shortcuts.dart';
import 'routing/app_router.dart';

class QubitApp extends ConsumerWidget {
  const QubitApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(settingsControllerProvider).asData?.value ??
        const AppSettings.system();
    final router = ref.watch(routerProvider);

    final activeTheme = switch (settings.contrastPreset) {
      AppContrastPreset.white => AppTheme.light(),
      AppContrastPreset.charcoal => AppTheme.charcoalDark(),
      AppContrastPreset.obsidian => AppTheme.dark(),
    };
    final effectiveThemeMode = settings.contrastPreset == AppContrastPreset.white
        ? ThemeMode.light
        : (settings.themeMode == ThemeMode.light
              ? ThemeMode.light
              : ThemeMode.dark);

    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: activeTheme,
      darkTheme: activeTheme,
      themeMode: effectiveThemeMode,
      locale: settings.locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => AppShortcutScope(
        child: child ?? const SizedBox.shrink(),
      ),
      routerConfig: router,
    );
  }
}
