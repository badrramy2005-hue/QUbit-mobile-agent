import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/capabilities/capability_gate.dart';
import 'package:qubit_agent/core/database/app_database.dart' hide ByokProfile;
import 'package:qubit_agent/core/network/api_client.dart';
import 'package:qubit_agent/core/security/secure_vault.dart';
import 'package:qubit_agent/features/audio_overview/application/audio_export_service.dart';
import 'package:qubit_agent/features/audio_overview/domain/audio_script.dart';
import 'package:qubit_agent/features/byok/data/byok_repository.dart';
import 'package:qubit_agent/features/byok/domain/byok_profile.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

class _MemoryVault extends SecureVault {
  final Map<String, String> _keys = {};

  @override
  Future<void> saveApiKey(String profileId, String apiKey) async {
    _keys[profileId] = apiKey;
  }

  @override
  Future<String?> readApiKey(String profileId) async => _keys[profileId];

  @override
  Future<void> deleteApiKey(String profileId) async {
    _keys.remove(profileId);
  }
}

const _script = AudioScript(
  title: 'Overview',
  mode: AudioOverviewMode.dialogue,
  segments: [
    AudioScriptSegment(speaker: 'Host 1', text: 'First'),
    AudioScriptSegment(speaker: 'Host 2', text: 'Second'),
  ],
);

void main() {
  late AppDatabase db;
  late ByokRepository byok;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    byok = ByokRepository(db, _MemoryVault());
  });

  tearDown(() => db.close());

  Future<void> activate({required bool tts}) async {
    const profile = ByokProfile(
      id: 'p1',
      providerId: 'openai',
      displayName: 'TTS',
      baseUrl: 'https://api.example.test/v1',
      defaultTextModel: 'text',
      defaultAudioModel: 'tts-1',
      capabilities: {Capability.audioTts},
      isEnabled: true,
    );
    await byok.save(
      tts
          ? profile
          : const ByokProfile(
              id: 'p1',
              providerId: 'openai',
              displayName: 'Text only',
              baseUrl: 'https://api.example.test/v1',
              defaultTextModel: 'text',
              capabilities: {Capability.text},
              isEnabled: true,
            ),
      apiKey: 'sk-test',
    );
    await byok.setActiveProfile('p1');
  }

  test('synthesizes segments and strips per-segment ID3 and TAG blocks', () async {
    await activate(tts: true);
    final bodies = <Map<String, dynamic>>[];
    final dio = Dio()
      ..httpClientAdapter = _FakeAdapter((options) async {
        bodies.add(Map<String, dynamic>.from(options.data as Map));
        final input = (options.data as Map)['input'] as String;
        final payload = utf8.encode('MP3-$input');
        final tagged = <int>[
          0x49, 0x44, 0x33, 4, 0, 0, 0, 0, 0, 0, // ID3 header, empty size
          ...payload,
          ...utf8.encode('TAG'),
          ...List<int>.filled(125, 0),
        ];
        return ResponseBody.fromBytes(tagged, 200);
      });
    final service = AudioExportService(
      byok: byok,
      api: ByokApiClient(dio: dio),
    );

    final bytes = await service.synthesizeMp3(_script);

    expect(utf8.decode(bytes!), 'MP3-FirstMP3-Second');
    expect(bodies, hasLength(2));
    expect(bodies.every((b) => b['response_format'] == 'mp3'), isTrue);
    expect(bodies.map((b) => b['input']), ['First', 'Second']);
  });

  test('returns null without a TTS-capable profile or stored key', () async {
    await activate(tts: false);
    final service = AudioExportService(
      byok: byok,
      api: ByokApiClient(dio: Dio()),
    );
    expect(await service.synthesizeMp3(_script), isNull);

    await activate(tts: true);
    final noKey = ByokRepository(db, _MemoryVault());
    await noKey.save(
      const ByokProfile(
        id: 'p2',
        providerId: 'openai',
        displayName: 'No key',
        baseUrl: 'https://api.example.test/v1',
        defaultTextModel: 'text',
        defaultAudioModel: 'tts-1',
        capabilities: {Capability.audioTts},
        isEnabled: true,
      ),
    );
    await noKey.setActiveProfile('p2');
    final service2 = AudioExportService(
      byok: noKey,
      api: ByokApiClient(dio: Dio()),
    );
    expect(await service2.synthesizeMp3(_script), isNull);
  });
}
