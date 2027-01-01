import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/capabilities/capability_gate.dart';
import 'package:qubit_agent/core/error/app_failure.dart';
import 'package:qubit_agent/core/network/api_client.dart';
import 'package:qubit_agent/features/byok/domain/byok_profile.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

const _profile = ByokProfile(
  id: 'p1',
  providerId: 'openai',
  displayName: 'OpenAI',
  baseUrl: 'https://api.example.test/v1',
  defaultTextModel: 'test-model',
  capabilities: {Capability.text, Capability.streaming},
  isEnabled: true,
);

Dio _dioWith(_FakeAdapter adapter) {
  final dio = createDio();
  dio.httpClientAdapter = adapter;
  return dio;
}

ResponseBody _sse(List<String> chunks) {
  final data = chunks.join();
  return ResponseBody(
    Stream.value(Uint8List.fromList(utf8.encode(data))),
    200,
    headers: {
      Headers.contentTypeHeader: ['text/event-stream'],
    },
  );
}

void main() {
  test('parses SSE deltas until [DONE]', () async {
    final dio = _dioWith(
      _FakeAdapter(
        (_) async => _sse([
          'data: {"choices":[{"delta":{"content":"Hello"}}]}\n\n',
          'data: {"choices":[{"delta":{"content":" world"}}]}\n\n',
          'data: [DONE]\n\n',
          'data: {"choices":[{"delta":{"content":"ignored"}}]}\n\n',
        ]),
      ),
    );
    final client = ByokApiClient(dio: dio);
    final tokens = await client
        .streamChat(
          profile: _profile,
          apiKey: 'sk-test',
          system: 'sys',
          user: 'hi',
        )
        .toList();
    expect(tokens.join(), 'Hello world');
  });

  test('non-streaming capability falls back to complete', () async {
    final dio = _dioWith(
      _FakeAdapter((options) async {
        final body = options.data as Map<String, dynamic>;
        expect(body['stream'], isFalse);
        return ResponseBody.fromString(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'Fallback answer'},
              },
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }),
    );
    final client = ByokApiClient(dio: dio);
    const profile = ByokProfile(
      id: 'p2',
      providerId: 'custom',
      displayName: 'Custom',
      baseUrl: 'https://api.example.test/v1',
      defaultTextModel: 'm',
      capabilities: {Capability.text},
      isEnabled: true,
    );
    final tokens = await client
        .streamChat(profile: profile, apiKey: null, system: 's', user: 'u')
        .toList();
    expect(tokens.join(), 'Fallback answer');
  });

  test('401 maps to InvalidKeyFailure', () async {
    final dio = _dioWith(
      _FakeAdapter(
        (_) async => ResponseBody.fromString('', 401),
      ),
    );
    final client = ByokApiClient(dio: dio);
    await expectLater(
      client.validateKey(profile: _profile, apiKey: 'bad'),
      throwsA(isA<InvalidKeyFailure>()),
    );
  });

  test('429 maps to RateLimitFailure and starts cooldown', () async {
    final dio = _dioWith(
      _FakeAdapter(
        (_) async => ResponseBody.fromString(
          '',
          429,
          headers: {
            'retry-after': ['12'],
          },
        ),
      ),
    );
    final client = ByokApiClient(dio: dio);
    await expectLater(
      client.validateKey(profile: _profile, apiKey: 'key'),
      throwsA(
        isA<RateLimitFailure>().having(
          (e) => e.retryAfter,
          'retryAfter',
          const Duration(seconds: 12),
        ),
      ),
    );
    expect(client.isCoolingDown('p1'), isTrue);
  });

  test('missing base URL is reported as typed failure', () async {
    const profile = ByokProfile(
      id: 'p3',
      providerId: 'custom',
      displayName: 'Custom',
      baseUrl: '',
      defaultTextModel: 'm',
      capabilities: {Capability.text},
      isEnabled: true,
    );
    final client = ByokApiClient(dio: createDio());
    await expectLater(
      client.complete(profile: profile, apiKey: 'k', system: 's', user: 'u'),
      throwsA(
        isA<NetworkFailure>().having((e) => e.code, 'code', 'missing_base_url'),
      ),
    );
  });

  test('streamChat rejects profiles without text capability', () async {
    final client = ByokApiClient(dio: createDio());
    const profile = ByokProfile(
      id: 'p4',
      providerId: 'x',
      displayName: 'x',
      baseUrl: 'https://api.example.test/v1',
      defaultTextModel: 'm',
      capabilities: {Capability.vision},
      isEnabled: true,
    );
    await expectLater(
      client.streamChat(profile: profile, apiKey: 'k', system: 's', user: 'u'),
      emitsError(isA<CapabilityFailure>()),
    );
  });

  test('fetches and sorts model ids from the provider', () async {
    final dio = _dioWith(
      _FakeAdapter((options) async {
        expect(options.uri.path, '/v1/models');
        expect(options.headers['Authorization'], 'Bearer sk-test');
        return ResponseBody.fromString(
          jsonEncode({
            'data': [
              {'id': 'gpt-z'},
              {'id': 'gpt-a'},
              {'id': 'gpt-a'},
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }),
    );
    final client = ByokApiClient(dio: dio);
    final models = await client.fetchModels(
      profile: _profile,
      apiKey: 'sk-test',
    );
    expect(models, ['gpt-a', 'gpt-z']);
  });

  test('fetchModels supports bare list and string entries', () async {
    final dio = _dioWith(
      _FakeAdapter(
        (_) async => ResponseBody.fromString(
          jsonEncode([
            'model-b',
            {'name': 'model-a'},
          ]),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      ),
    );
    final client = ByokApiClient(dio: dio);
    final models = await client.fetchModels(profile: _profile, apiKey: 'k');
    expect(models, ['model-a', 'model-b']);
  });

  test('generateImage decodes b64_json image responses', () async {
    const profile = ByokProfile(
      id: 'img1',
      providerId: 'openai',
      displayName: 'Image',
      baseUrl: 'https://api.example.test/v1',
      defaultTextModel: 'm',
      defaultImageModel: 'img-model',
      capabilities: {Capability.imageGen},
      isEnabled: true,
    );
    final dio = _dioWith(
      _FakeAdapter((options) async {
        expect(options.uri.path, '/v1/images/generations');
        expect(options.data['model'], 'img-model');
        return ResponseBody.fromString(
          jsonEncode({
            'data': [
              {'b64_json': base64Encode([1, 2, 3, 4])},
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }),
    );
    final client = ByokApiClient(dio: dio);
    final bytes = await client.generateImage(
      profile: profile,
      apiKey: 'sk-test',
      prompt: 'Cells',
    );
    expect(bytes, [1, 2, 3, 4]);
  });

  test('generateImage downloads url image responses', () async {
    const profile = ByokProfile(
      id: 'img2',
      providerId: 'openai',
      displayName: 'Image',
      baseUrl: 'https://api.example.test/v1',
      defaultTextModel: 'm',
      defaultImageModel: 'img-model',
      capabilities: {Capability.imageGen},
      isEnabled: true,
    );
    final dio = _dioWith(
      _FakeAdapter((options) async {
        if (options.uri.path.endsWith('/images/generations')) {
          return ResponseBody.fromString(
            jsonEncode({
              'data': [
                {'url': 'https://cdn.example.test/render.png'},
              ],
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        expect(options.uri.toString(), 'https://cdn.example.test/render.png');
        return ResponseBody.fromBytes(
          [9, 8, 7],
          200,
          headers: {
            Headers.contentTypeHeader: ['image/png'],
          },
        );
      }),
    );
    final client = ByokApiClient(dio: dio);
    final bytes = await client.generateImage(
      profile: profile,
      apiKey: 'k',
      prompt: 'Cells',
    );
    expect(bytes, [9, 8, 7]);
  });

  test('generateImage rejects profiles without imageGen capability', () async {
    final client = ByokApiClient(dio: createDio());
    await expectLater(
      client.generateImage(
        profile: _profile,
        apiKey: 'k',
        prompt: 'Cells',
      ),
      throwsA(isA<CapabilityFailure>()),
    );
  });

  test('retry-after parsing falls back when header missing', () {
    expect(
      parseRetryAfter(null, const {}),
      const Duration(seconds: 30),
    );
    expect(
      parseRetryAfter(const Duration(seconds: 5), const {'retry-after': '7'}),
      const Duration(seconds: 7),
    );
  });
}
