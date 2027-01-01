import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/capabilities/capability_gate.dart';
import 'package:qubit_agent/features/byok/domain/byok_profile.dart';

void main() {
  test('capabilities round-trip through JSON encoding', () {
    final encoded = ByokProfile.encodeCapabilities({
      Capability.text,
      Capability.vision,
      Capability.streaming,
    });
    expect(
      ByokProfile.decodeCapabilities(encoded),
      {Capability.text, Capability.vision, Capability.streaming},
    );
    expect(ByokProfile.decodeCapabilities('not json'), isEmpty);
    expect(ByokProfile.decodeCapabilities(null), isEmpty);
  });

  test('profile JSON never contains an api key field', () {
    const profile = ByokProfile(
      id: 'p1',
      providerId: 'openai',
      displayName: 'OpenAI',
      baseUrl: 'https://api.openai.com/v1',
      defaultTextModel: 'gpt',
      capabilities: {Capability.text},
      isEnabled: true,
    );
    final json = profile.toJson();
    expect(json.containsKey('apiKey'), isFalse);
    expect(json['capabilities'], ['text']);

    final parsed = ByokProfile.fromJson({
      ...json,
      'apiKey': 'should-be-ignored',
    });
    expect(parsed.id, 'p1');
    expect(parsed.capabilities, {Capability.text});
    expect(parsed.baseUrl, 'https://api.openai.com/v1');
  });

  test('known presets have OpenAI-compatible base URLs', () {
    expect(providerPresets.map((p) => p.id), contains('openai'));
    expect(providerPresets.map((p) => p.id), contains('custom'));
    final openai = providerPresets.firstWhere((p) => p.id == 'openai');
    expect(openai.baseUrl, endsWith('/v1'));
    expect(openai.defaultCapabilities, contains(Capability.streaming));
  });
}
