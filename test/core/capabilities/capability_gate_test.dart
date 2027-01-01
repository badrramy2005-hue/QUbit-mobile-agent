import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/capabilities/capability_gate.dart';

void main() {
  test('blocks image payloads for text-only profiles', () {
    final result = checkPayload(
      payload: PayloadKind.image,
      profileCapabilities: const {Capability.text, Capability.streaming},
    );

    expect(result, isA<GateBlocked>());
    expect((result as GateBlocked).missing, {Capability.vision});
  });

  test('allows text payloads for text profiles', () {
    final result = checkPayload(
      payload: PayloadKind.plainText,
      profileCapabilities: const {Capability.text},
    );
    expect(result, isA<GateAllowed>());
  });

  test('rate-limit cooldown expires after retryAfter', () {
    final cooldown = RateLimitCooldown();
    final now = DateTime(2027, 1, 1, 12);
    cooldown.markRateLimited('p1', const Duration(seconds: 30), now);

    expect(cooldown.isCoolingDown('p1', now.add(const Duration(seconds: 10))), isTrue);
    expect(cooldown.isCoolingDown('p1', now.add(const Duration(seconds: 31))), isFalse);
  });
}
