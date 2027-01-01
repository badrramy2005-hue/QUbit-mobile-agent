import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/database/app_database.dart';
import 'package:qubit_agent/core/security/secure_vault.dart';
import 'package:qubit_agent/features/byok/application/model_router.dart';
import 'package:qubit_agent/features/byok/data/byok_repository.dart';

void main() {
  late AppDatabase db;
  late ByokRepository repo;
  late ModelRouter router;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = ByokRepository(db, SecureVault());
    router = ModelRouter(repo);
    await db.customStatement(
      "INSERT INTO byok_profiles (id, provider_id, display_name, base_url, "
      "default_text_model, capabilities_json, is_enabled) VALUES "
      "('p1', 'openai', 'One', 'https://one.test/v1', 'm1', '[\"text\"]', 1), "
      "('p2', 'groq', 'Two', 'https://two.test/v1', 'm2', '[\"text\"]', 1), "
      "('p3', 'local', 'Disabled', 'https://three.test/v1', 'm3', '[\"text\"]', 0)",
    );
    await repo.setActiveProfile('p2');
  });

  tearDown(() async {
    await db.close();
  });

  test('only returns the active profile without opt-in fallback', () async {
    final candidates = await router.routeCandidates(allowFallback: false);
    expect(candidates.map((p) => p.id), ['p2']);
  });

  test('orders active profile first then other enabled profiles', () async {
    final candidates = await router.routeCandidates(allowFallback: true);
    expect(candidates.map((p) => p.id), ['p2', 'p1']);
  });

  test('returns empty when no enabled profile exists', () async {
    await db.customStatement(
      "UPDATE byok_profiles SET is_enabled = 0 WHERE id = 'p2'",
    );
    final candidates = await router.routeCandidates(allowFallback: true);
    expect(candidates.map((p) => p.id), ['p1']);
    await db.customStatement(
      "UPDATE byok_profiles SET is_enabled = 0 WHERE id = 'p1'",
    );
    expect(await router.routeCandidates(allowFallback: true), isEmpty);
  });

  test('fallback routing preference persists in app_preferences', () async {
    expect(await repo.getFallbackRoutingEnabled(), isFalse);
    await repo.setFallbackRoutingEnabled(true);
    expect(await repo.getFallbackRoutingEnabled(), isTrue);
    final rows = await db
        .customSelect(
          "SELECT value FROM app_preferences WHERE key = 'byok_fallback_routing'",
        )
        .get();
    expect(rows.single.read<String>('value'), '1');
  });

  test('active profile preference uses byok_profile_id key', () async {
    expect(await repo.getActiveProfileId(), 'p2');
    final active = await repo.getActiveProfile();
    expect(active?.id, 'p2');
    final rows = await db
        .customSelect(
          "SELECT value FROM app_preferences WHERE key = 'byok_profile_id'",
        )
        .get();
    expect(rows.single.read<String>('value'), 'p2');
  });
}
