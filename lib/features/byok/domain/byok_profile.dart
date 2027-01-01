import 'dart:convert';

import '../../../core/capabilities/capability_gate.dart';

class ByokProfile {
  const ByokProfile({
    required this.id,
    required this.providerId,
    required this.displayName,
    this.baseUrl,
    this.defaultTextModel,
    this.defaultVisionModel,
    this.defaultImageModel,
    this.defaultAudioModel,
    required this.capabilities,
    required this.isEnabled,
  });

  final String id;
  final String providerId;
  final String displayName;
  final String? baseUrl;
  final String? defaultTextModel;
  final String? defaultVisionModel;
  final String? defaultImageModel;
  final String? defaultAudioModel;
  final Set<Capability> capabilities;
  final bool isEnabled;

  /// Only non-secret configuration; API keys live in secure storage.
  Map<String, dynamic> toJson() => {
    'id': id,
    'providerId': providerId,
    'displayName': displayName,
    'baseUrl': baseUrl,
    'defaultTextModel': defaultTextModel,
    'defaultVisionModel': defaultVisionModel,
    'defaultImageModel': defaultImageModel,
    'defaultAudioModel': defaultAudioModel,
    'capabilities': capabilities.map((c) => c.name).toList(),
    'isEnabled': isEnabled,
  };

  factory ByokProfile.fromJson(Map<String, dynamic> json) {
    final caps = (json['capabilities'] as List<dynamic>? ?? const [])
        .map((name) => Capability.values.asNameMap()[name.toString()])
        .whereType<Capability>()
        .toSet();
    return ByokProfile(
      id: json['id'] as String,
      providerId: json['providerId'] as String? ?? 'custom',
      displayName: json['displayName'] as String? ?? '',
      baseUrl: json['baseUrl'] as String?,
      defaultTextModel: json['defaultTextModel'] as String?,
      defaultVisionModel: json['defaultVisionModel'] as String?,
      defaultImageModel: json['defaultImageModel'] as String?,
      defaultAudioModel: json['defaultAudioModel'] as String?,
      capabilities: caps,
      isEnabled: json['isEnabled'] as bool? ?? true,
    );
  }

  static String encodeCapabilities(Set<Capability> caps) {
    return jsonEncode(caps.map((c) => c.name).toList());
  }

  static Set<Capability> decodeCapabilities(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((name) => Capability.values.asNameMap()[name.toString()])
          .whereType<Capability>()
          .toSet();
    } on FormatException {
      return const {};
    }
  }
}

class ProviderPreset {
  const ProviderPreset({
    required this.id,
    required this.label,
    required this.baseUrl,
    this.defaultModels = const [],
    this.defaultCapabilities = const {
      Capability.text,
      Capability.streaming,
      Capability.structuredJson,
    },
  });

  final String id;
  final String label;
  final String baseUrl;
  final List<String> defaultModels;
  final Set<Capability> defaultCapabilities;
}

const List<ProviderPreset> providerPresets = [
  ProviderPreset(
    id: 'openai',
    label: 'OpenAI',
    baseUrl: 'https://api.openai.com/v1',
    defaultCapabilities: {
      Capability.text,
      Capability.streaming,
      Capability.structuredJson,
      Capability.vision,
    },
  ),
  ProviderPreset(
    id: 'openrouter',
    label: 'OpenRouter',
    baseUrl: 'https://openrouter.ai/api/v1',
  ),
  ProviderPreset(
    id: 'groq',
    label: 'Groq',
    baseUrl: 'https://api.groq.com/openai/v1',
  ),
  ProviderPreset(
    id: 'ollama',
    label: 'Ollama (Local)',
    baseUrl: 'http://localhost:11434/v1',
  ),
  ProviderPreset(
    id: 'custom',
    label: 'Custom OpenAI-compatible',
    baseUrl: '',
  ),
];
