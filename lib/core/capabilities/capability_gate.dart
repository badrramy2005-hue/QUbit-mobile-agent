enum Capability {
  text,
  vision,
  pdfNative,
  audioTts,
  audioStt,
  imageGen,
  structuredJson,
  streaming,
}

enum PayloadKind { plainText, image, pdfBinary, audio }

sealed class GateResult {
  const GateResult();
}

final class GateAllowed extends GateResult {
  const GateAllowed();
}

final class GateBlocked extends GateResult {
  const GateBlocked(this.missing);

  final Set<Capability> missing;
}

Set<Capability> requiredCapabilitiesFor(PayloadKind kind) {
  return switch (kind) {
    PayloadKind.plainText => const {Capability.text},
    PayloadKind.image => const {Capability.vision},
    PayloadKind.pdfBinary => const {Capability.pdfNative},
    PayloadKind.audio => const {Capability.audioStt},
  };
}

GateResult checkPayload({
  required PayloadKind payload,
  required Set<Capability> profileCapabilities,
}) {
  final missing = requiredCapabilitiesFor(payload)
      .difference(profileCapabilities);
  if (missing.isEmpty) {
    return const GateAllowed();
  }
  return GateBlocked(missing);
}

final class RateLimitCooldown {
  final Map<String, DateTime> _until = {};

  void markRateLimited(String profileId, Duration retryAfter, DateTime now) {
    _until[profileId] = now.add(retryAfter);
  }

  bool isCoolingDown(String profileId, DateTime now) {
    final until = _until[profileId];
    if (until == null) return false;
    if (now.isBefore(until)) return true;
    _until.remove(profileId);
    return false;
  }
}
