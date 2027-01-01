import '../data/byok_repository.dart';
import '../domain/byok_profile.dart';

/// Selects the profile order for a request. Without opt-in fallback only the
/// active profile is ever returned so capability gating stays explicit.
class ModelRouter {
  ModelRouter(this._byok);

  final ByokRepository _byok;

  Future<List<ByokProfile>> routeCandidates({
    required bool allowFallback,
  }) async {
    final profiles = (await _byok.getProfiles())
        .where((p) => p.isEnabled)
        .toList();
    if (profiles.isEmpty) return const [];
    final activeId = await _byok.getActiveProfileId();
    final active =
        profiles.where((p) => p.id == activeId).firstOrNull ?? profiles.first;
    if (!allowFallback) return [active];
    return [active, ...profiles.where((p) => p.id != active.id)];
  }
}
