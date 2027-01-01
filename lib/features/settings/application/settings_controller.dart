import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../data/preferences_repository.dart';

enum AppLocaleMode { system, en, ar }

class AppSettings {
  const AppSettings({required this.themeMode, required this.localeMode});

  const AppSettings.system()
    : themeMode = ThemeMode.system,
      localeMode = AppLocaleMode.system;

  final ThemeMode themeMode;
  final AppLocaleMode localeMode;

  Locale? get locale => switch (localeMode) {
    AppLocaleMode.system => null,
    AppLocaleMode.en => const Locale('en'),
    AppLocaleMode.ar => const Locale('ar'),
  };

  AppSettings copyWith({ThemeMode? themeMode, AppLocaleMode? localeMode}) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      localeMode: localeMode ?? this.localeMode,
    );
  }
}

class SettingsController extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() async {
    final repo = ref.watch(preferencesRepositoryProvider);
    final theme = await repo.get(PreferencesRepository.themeModeKey);
    final locale = await repo.get(PreferencesRepository.localeModeKey);
    return AppSettings(
      themeMode: switch (theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      localeMode: switch (locale) {
        'en' => AppLocaleMode.en,
        'ar' => AppLocaleMode.ar,
        _ => AppLocaleMode.system,
      },
    );
  }

  AppSettings get _current => state.asData?.value ?? const AppSettings.system();

  Future<void> setThemeMode(ThemeMode mode) async {
    final repo = ref.read(preferencesRepositoryProvider);
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await repo.set(PreferencesRepository.themeModeKey, value);
    state = AsyncData(_current.copyWith(themeMode: mode));
  }

  Future<void> setLocaleMode(AppLocaleMode mode) async {
    final repo = ref.read(preferencesRepositoryProvider);
    final value = switch (mode) {
      AppLocaleMode.system => 'system',
      AppLocaleMode.en => 'en',
      AppLocaleMode.ar => 'ar',
    };
    await repo.set(PreferencesRepository.localeModeKey, value);
    state = AsyncData(_current.copyWith(localeMode: mode));
  }
}

final settingsControllerProvider =
    AsyncNotifierProvider<SettingsController, AppSettings>(
      SettingsController.new,
    );
