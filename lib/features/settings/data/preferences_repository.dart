import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart' as db;

class PreferencesRepository {
  PreferencesRepository(this._db);

  final db.AppDatabase _db;

  static const String themeModeKey = 'theme_mode';
  static const String localeModeKey = 'locale_mode';
  static const String contrastPresetKey = 'contrast_preset';
  static const String showToolJsonKey = 'show_tool_json';

  Future<String?> get(String key) async {
    final row = await (_db.select(_db.appPreferences)
          ..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> set(String key, String value) async {
    await _db
        .into(_db.appPreferences)
        .insertOnConflictUpdate(
          db.AppPreferencesCompanion(
            key: Value(key),
            value: Value(value),
          ),
        );
  }
}
