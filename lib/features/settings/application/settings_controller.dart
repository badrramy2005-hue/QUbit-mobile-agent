import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/providers.dart';
import '../data/preferences_repository.dart';

enum AppLocaleMode { system, en, ar }

enum AppContrastPreset { obsidian, charcoal, white }

class AppSettings {
  const AppSettings({
    required this.themeMode,
    required this.localeMode,
    this.contrastPreset = AppContrastPreset.obsidian,
    this.showToolJson = false,
  });

  const AppSettings.system()
    : themeMode = ThemeMode.system,
      localeMode = AppLocaleMode.system,
      contrastPreset = AppContrastPreset.obsidian,
      showToolJson = false;

  final ThemeMode themeMode;
  final AppLocaleMode localeMode;
  final AppContrastPreset contrastPreset;
  final bool showToolJson;

  Locale? get locale => switch (localeMode) {
    AppLocaleMode.system => null,
    AppLocaleMode.en => const Locale('en'),
    AppLocaleMode.ar => const Locale('ar'),
  };

  bool get isLightContrast => contrastPreset == AppContrastPreset.white;

  AppSettings copyWith({
    ThemeMode? themeMode,
    AppLocaleMode? localeMode,
    AppContrastPreset? contrastPreset,
    bool? showToolJson,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      localeMode: localeMode ?? this.localeMode,
      contrastPreset: contrastPreset ?? this.contrastPreset,
      showToolJson: showToolJson ?? this.showToolJson,
    );
  }
}

class SettingsController extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() async {
    final repo = ref.watch(preferencesRepositoryProvider);
    final theme = await repo.get(PreferencesRepository.themeModeKey);
    final locale = await repo.get(PreferencesRepository.localeModeKey);
    final contrast = await repo.get(PreferencesRepository.contrastPresetKey);
    final showJson = await repo.get(PreferencesRepository.showToolJsonKey);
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
      contrastPreset: switch (contrast) {
        'charcoal' => AppContrastPreset.charcoal,
        'white' => AppContrastPreset.white,
        _ => AppContrastPreset.obsidian,
      },
      showToolJson: showJson == 'true',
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
    final preset = switch (mode) {
      ThemeMode.light => AppContrastPreset.white,
      ThemeMode.dark =>
        _current.contrastPreset == AppContrastPreset.white
            ? AppContrastPreset.obsidian
            : _current.contrastPreset,
      ThemeMode.system =>
        _current.contrastPreset == AppContrastPreset.white
            ? AppContrastPreset.obsidian
            : _current.contrastPreset,
    };
    await repo.set(
      PreferencesRepository.contrastPresetKey,
      switch (preset) {
        AppContrastPreset.obsidian => 'obsidian',
        AppContrastPreset.charcoal => 'charcoal',
        AppContrastPreset.white => 'white',
      },
    );
    state = AsyncData(_current.copyWith(themeMode: mode, contrastPreset: preset));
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

  Future<void> setContrastPreset(AppContrastPreset preset) async {
    final repo = ref.read(preferencesRepositoryProvider);
    await repo.set(
      PreferencesRepository.contrastPresetKey,
      switch (preset) {
        AppContrastPreset.obsidian => 'obsidian',
        AppContrastPreset.charcoal => 'charcoal',
        AppContrastPreset.white => 'white',
      },
    );
    final mode = preset == AppContrastPreset.white
        ? ThemeMode.light
        : ThemeMode.dark;
    await repo.set(
      PreferencesRepository.themeModeKey,
      mode == ThemeMode.light ? 'light' : 'dark',
    );
    state = AsyncData(
      _current.copyWith(contrastPreset: preset, themeMode: mode),
    );
  }

  Future<void> setShowToolJson(bool value) async {
    final repo = ref.read(preferencesRepositoryProvider);
    await repo.set(PreferencesRepository.showToolJsonKey, value ? 'true' : 'false');
    state = AsyncData(_current.copyWith(showToolJson: value));
  }
}

final settingsControllerProvider =
    AsyncNotifierProvider<SettingsController, AppSettings>(
      SettingsController.new,
    );
