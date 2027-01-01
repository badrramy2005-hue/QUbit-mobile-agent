import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/security/secure_vault.dart';
import '../domain/byok_profile.dart' as domain;

class ByokRepository {
  ByokRepository(this._db, this._vault);

  final db.AppDatabase _db;
  final SecureVault _vault;

  static const String activeProfileKey = 'byok_profile_id';
  static const String fallbackRoutingKey = 'byok_fallback_routing';

  Stream<List<domain.ByokProfile>> watchProfiles() {
    return _db.select(_db.byokProfiles).watch().map(
      (rows) => rows.map(_map).toList(),
    );
  }

  Future<List<domain.ByokProfile>> getProfiles() async {
    final rows = await _db.select(_db.byokProfiles).get();
    return rows.map(_map).toList();
  }

  domain.ByokProfile _map(db.ByokProfile row) {
    return domain.ByokProfile(
      id: row.id,
      providerId: row.providerId,
      displayName: row.displayName,
      baseUrl: row.baseUrl,
      defaultTextModel: row.defaultTextModel,
      defaultVisionModel: row.defaultVisionModel,
      defaultImageModel: row.defaultImageModel,
      defaultAudioModel: row.defaultAudioModel,
      capabilities: domain.ByokProfile.decodeCapabilities(
        row.capabilitiesJson,
      ),
      isEnabled: row.isEnabled != 0,
    );
  }

  Future<void> save(
    domain.ByokProfile profile, {
    String? apiKey,
    bool clearKey = false,
  }) async {
    await _db
        .into(_db.byokProfiles)
        .insertOnConflictUpdate(
          db.ByokProfilesCompanion(
            id: Value(profile.id),
            providerId: Value(profile.providerId),
            displayName: Value(profile.displayName),
            baseUrl: Value(profile.baseUrl),
            defaultTextModel: Value(profile.defaultTextModel),
            defaultVisionModel: Value(profile.defaultVisionModel),
            defaultImageModel: Value(profile.defaultImageModel),
            defaultAudioModel: Value(profile.defaultAudioModel),
            capabilitiesJson: Value(
              domain.ByokProfile.encodeCapabilities(profile.capabilities),
            ),
            isEnabled: Value(profile.isEnabled ? 1 : 0),
          ),
        );
    if (clearKey) {
      await _vault.deleteApiKey(profile.id);
    } else if (apiKey != null && apiKey.trim().isNotEmpty) {
      await _vault.saveApiKey(profile.id, apiKey.trim());
    }
  }

  Future<void> delete(String profileId) async {
    await _vault.deleteApiKey(profileId);
    await (_db.delete(_db.byokProfiles)..where((t) => t.id.equals(profileId)))
        .go();
    final active = await getActiveProfileId();
    if (active == profileId) {
      await _db.customStatement(
        'DELETE FROM app_preferences WHERE key = ?',
        [activeProfileKey],
      );
    }
  }

  Future<String?> readApiKey(String profileId) {
    return _vault.readApiKey(profileId);
  }

  Future<bool> hasApiKey(String profileId) async {
    final key = await _vault.readApiKey(profileId);
    return key != null && key.trim().isNotEmpty;
  }

  Future<void> setActiveProfile(String profileId) async {
    await _db
        .into(_db.appPreferences)
        .insertOnConflictUpdate(
          db.AppPreferencesCompanion(
            key: const Value(activeProfileKey),
            value: Value(profileId),
          ),
        );
  }

  Future<String?> getActiveProfileId() async {
    final row = await (_db.select(_db.appPreferences)
          ..where((t) => t.key.equals(activeProfileKey)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> setFallbackRoutingEnabled(bool enabled) async {
    await _db
        .into(_db.appPreferences)
        .insertOnConflictUpdate(
          db.AppPreferencesCompanion(
            key: const Value(fallbackRoutingKey),
            value: Value(enabled ? '1' : '0'),
          ),
        );
  }

  Future<bool> getFallbackRoutingEnabled() async {
    final row = await (_db.select(_db.appPreferences)
          ..where((t) => t.key.equals(fallbackRoutingKey)))
        .getSingleOrNull();
    return row?.value == '1';
  }

  Future<domain.ByokProfile?> getActiveProfile() async {
    final profiles = await getProfiles();
    final id = await getActiveProfileId();
    if (id != null) {
      for (final p in profiles) {
        if (p.id == id && p.isEnabled) return p;
      }
    }
    for (final p in profiles) {
      if (p.isEnabled) return p;
    }
    return null;
  }
}
