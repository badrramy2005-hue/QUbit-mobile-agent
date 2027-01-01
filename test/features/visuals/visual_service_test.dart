import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/capabilities/capability_gate.dart';
import 'package:qubit_agent/core/database/app_database.dart' hide ByokProfile;
import 'package:qubit_agent/core/network/api_client.dart';
import 'package:qubit_agent/core/security/secure_vault.dart';
import 'package:qubit_agent/features/byok/application/model_router.dart';
import 'package:qubit_agent/features/byok/data/byok_repository.dart';
import 'package:qubit_agent/features/byok/domain/byok_profile.dart';
import 'package:qubit_agent/features/studio/application/studio_service.dart';
import 'package:qubit_agent/features/studio/data/studio_repository.dart';
import 'package:qubit_agent/features/visuals/application/visual_service.dart';
import 'package:qubit_agent/features/visuals/domain/visual_payload.dart';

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

class _FakeFileStore extends VisualFileStore {
  final List<Uint8List> saved = [];

  @override
  Future<String> savePng(String artifactId, Uint8List bytes) async {
    saved.add(bytes);
    return '/virtual/$artifactId.png';
  }
}

ResponseBody _json(Map<String, dynamic> body, [int status = 200]) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

ResponseBody _chatContent(String content) {
  return _json({
    'choices': [
      {
        'message': {'content': content},
      },
    ],
  });
}

void main() {
  late AppDatabase db;
  late _MemoryVault vault;
  late ByokRepository byok;
  late ModelRouter router;
  late StudioRepository repository;
  late _FakeFileStore store;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    vault = _MemoryVault();
    byok = ByokRepository(db, vault);
    router = ModelRouter(byok);
    repository = StudioRepository(db);
    store = _FakeFileStore();
    await db.customStatement(
      "INSERT INTO notebooks (id, title, created_at, updated_at, is_archived) "
      "VALUES ('nb1', 'Bio', 0, 0, 0)",
    );
    await db.customStatement(
      "INSERT INTO sources (id, notebook_id, title, mime_type, origin_type, status, created_at) "
      "VALUES ('s1', 'nb1', 'Cells.pdf', 'application/pdf', 'file', 'indexed', 0)",
    );
    await db.customStatement(
      'INSERT INTO source_chunks (id, source_id, notebook_id, chunk_index, locator_label, '
      'raw_content, normalized_content, token_estimate) '
      "VALUES ('c1', 's1', 'nb1', 0, 'p. 1', 'Cells contain mitochondria.', 'cells contain mitochondria', 4)",
    );
  });

  tearDown(() async {
    await db.close();
  });

  VisualService buildService(
    Future<ResponseBody> Function(RequestOptions options) handler,
  ) {
    final dio = createDio()..httpClientAdapter = _FakeAdapter(handler);
    final api = ByokApiClient(dio: dio);
    final studio = StudioService(
      repository: repository,
      byok: byok,
      router: router,
      api: api,
    );
    return VisualService(
      repository: repository,
      studio: studio,
      byok: byok,
      router: router,
      api: api,
      fileStore: store,
    );
  }

  Future<void> activate(ByokProfile profile) async {
    await byok.save(profile, apiKey: 'test-key');
    await byok.setActiveProfile(profile.id);
  }

  test('uses BYOK image generation when configured', () async {
    await activate(
      const ByokProfile(
        id: 'p1',
        providerId: 'openai',
        displayName: 'Image',
        baseUrl: 'https://api.example.test/v1',
        defaultTextModel: 'text-model',
        defaultImageModel: 'image-model',
        capabilities: {Capability.text, Capability.imageGen},
        isEnabled: true,
      ),
    );
    final pngBytes = Uint8List.fromList([137, 80, 78, 71]);
    var imageCalls = 0;
    final service = buildService((options) async {
      if (options.uri.path.endsWith('/images/generations')) {
        imageCalls++;
        expect(options.data['model'], 'image-model');
        return _json({
          'data': [
            {'b64_json': base64Encode(pngBytes)},
          ],
        });
      }
      return _json({}, 500);
    });

    final artifact = await service.generate(notebookId: 'nb1');
    expect(imageCalls, 1);
    expect(artifact.type, 'image');
    expect(artifact.mediaPath, startsWith('/virtual/'));
    expect(store.saved.single, pngBytes);
    final payload = VisualPayload.tryDecode(artifact.payloadJson);
    expect(payload?.mode, VisualMode.image);
    expect(payload?.mimeType, 'image/png');
  });

  test('falls back to Mermaid when only text capability exists', () async {
    await activate(
      const ByokProfile(
        id: 'p1',
        providerId: 'custom',
        displayName: 'Text',
        baseUrl: 'https://api.example.test/v1',
        defaultTextModel: 'text-model',
        capabilities: {Capability.text},
        isEnabled: true,
      ),
    );
    final service = buildService((options) async {
      if (options.uri.path.endsWith('/chat/completions')) {
        return _chatContent(
          '```mermaid\nflowchart LR\n A[Cells] --> B[Mitochondria]\n```',
        );
      }
      return _json({}, 500);
    });
    final artifact = await service.generate(notebookId: 'nb1');
    expect(artifact.type, 'image');
    expect(artifact.mediaPath, isNull);
    final payload = VisualPayload.tryDecode(artifact.payloadJson);
    expect(payload?.mode, VisualMode.mermaid);
    expect(payload?.mermaid, contains('flowchart LR'));
    expect(store.saved, isEmpty);
  });

  test('stores grounded node details and citations from a JSON plan', () async {
    await activate(
      const ByokProfile(
        id: 'p1',
        providerId: 'custom',
        displayName: 'Text',
        baseUrl: 'https://api.example.test/v1',
        defaultTextModel: 'text-model',
        capabilities: {Capability.text},
        isEnabled: true,
      ),
    );
    final service = buildService((options) async {
      if (options.uri.path.endsWith('/chat/completions')) {
        return _chatContent(
          '```json\n'
          '{"mermaid":"flowchart TD\\n A[Cells] --> B[Mitochondria]",'
          '"nodes":{"A":{"definition":"Basic unit of life.",'
          '"examples":["Plant cells"],"citation":"Cells.pdf (p. 1)"},'
          '"B":{"definition":"Energy producer."}}}\n'
          '```',
        );
      }
      return _json({}, 500);
    });
    final artifact = await service.generate(notebookId: 'nb1');
    final payload = VisualPayload.tryDecode(artifact.payloadJson);
    expect(payload?.mode, VisualMode.mermaid);
    expect(payload?.nodeDetails['A']?.definition, 'Basic unit of life.');
    expect(payload?.nodeDetails['A']?.examples, ['Plant cells']);
    expect(payload?.nodeDetails['A']?.citation, 'Cells.pdf (p. 1)');
    expect(payload?.nodeDetails['B']?.definition, 'Energy producer.');
    expect(payload?.citations, isNotEmpty);
    expect(payload?.citations.first, contains('Cells.pdf'));
  });

  test('falls back to sanitized SVG when model returns svg', () async {
    await activate(
      const ByokProfile(
        id: 'p1',
        providerId: 'custom',
        displayName: 'Text',
        baseUrl: 'https://api.example.test/v1',
        defaultTextModel: 'text-model',
        capabilities: {Capability.text},
        isEnabled: true,
      ),
    );
    final service = buildService((options) async {
      if (options.uri.path.endsWith('/chat/completions')) {
        return _chatContent(
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10" '
          'onload="evil()"><script>bad()</script>'
          '<rect width="10" height="10"/></svg>',
        );
      }
      return _json({}, 500);
    });
    final artifact = await service.generate(notebookId: 'nb1');
    final payload = VisualPayload.tryDecode(artifact.payloadJson);
    expect(payload?.mode, VisualMode.svg);
    expect(payload?.svg, contains('<rect'));
    expect(payload?.svg, isNot(contains('script')));
    expect(payload?.svg, isNot(contains('onload')));
  });

  test('falls back to text diagram when image generation fails', () async {
    await activate(
      const ByokProfile(
        id: 'p1',
        providerId: 'custom',
        displayName: 'Both',
        baseUrl: 'https://api.example.test/v1',
        defaultTextModel: 'text-model',
        defaultImageModel: 'image-model',
        capabilities: {Capability.text, Capability.imageGen},
        isEnabled: true,
      ),
    );
    final service = buildService((options) async {
      if (options.uri.path.endsWith('/images/generations')) {
        return _json({'error': 'boom'}, 500);
      }
      if (options.uri.path.endsWith('/chat/completions')) {
        return _chatContent('flowchart TD\n A --> B');
      }
      return _json({}, 404);
    });
    final artifact = await service.generate(notebookId: 'nb1');
    final payload = VisualPayload.tryDecode(artifact.payloadJson);
    expect(payload?.mode, VisualMode.mermaid);
  });

  test('fails with no_sources when notebook has no indexed chunks', () async {
    await activate(
      const ByokProfile(
        id: 'p1',
        providerId: 'custom',
        displayName: 'Text',
        baseUrl: 'https://api.example.test/v1',
        defaultTextModel: 'text-model',
        capabilities: {Capability.text},
        isEnabled: true,
      ),
    );
    final service = buildService((_) async => _json({}, 500));
    await expectLater(
      service.generate(notebookId: 'missing'),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('no_sources'),
        ),
      ),
    );
  });
}
