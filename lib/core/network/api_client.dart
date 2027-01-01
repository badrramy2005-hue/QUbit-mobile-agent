import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../capabilities/capability_gate.dart';
import '../error/app_failure.dart';
import '../../features/byok/domain/byok_profile.dart';

const Duration connectTimeout = Duration(seconds: 30);
const Duration receiveTimeout = Duration(seconds: 120);

class RedactingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Never log headers, keys or bodies.
    developer.log('-> ${options.method} ${options.uri.path}', name: 'network');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    developer.log(
      '<- ${response.statusCode} ${response.requestOptions.uri.path}',
      name: 'network',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    developer.log(
      'x ${err.response?.statusCode ?? err.type.name} ${err.requestOptions.uri.path}',
      name: 'network',
    );
    handler.next(err);
  }
}

Dio createDio() {
  return Dio(
    BaseOptions(
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      sendTimeout: connectTimeout,
    ),
  )..interceptors.add(RedactingInterceptor());
}

String normalizeBaseUrl(String baseUrl) {
  var url = baseUrl.trim();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  return url;
}

Map<String, String> authHeaders(String? apiKey) {
  final key = apiKey?.trim() ?? '';
  if (key.isEmpty) return const {};
  return {'Authorization': 'Bearer $key'};
}

Duration parseRetryAfter(Duration? fallback, Map<String, dynamic> headers) {
  final rawValue = headers['retry-after'];
  final raw = rawValue is List && rawValue.isNotEmpty
      ? rawValue.first?.toString()
      : rawValue?.toString();
  final seconds = int.tryParse(raw ?? '');
  if (seconds != null && seconds > 0) return Duration(seconds: seconds);
  return fallback ?? const Duration(seconds: 30);
}

class ByokApiClient {
  ByokApiClient({Dio? dio}) : _dio = dio ?? createDio();

  final Dio _dio;
  final RateLimitCooldown _cooldown = RateLimitCooldown();

  bool isCoolingDown(String profileId) {
    return _cooldown.isCoolingDown(profileId, DateTime.now());
  }

  Never _mapDioError(DioException e, String profileId) {
    if (CancelToken.isCancel(e)) {
      throw const CancelledFailure();
    }
    final status = e.response?.statusCode;
    if (status == 429) {
      final retryAfter = parseRetryAfter(
        null,
        e.response?.headers.map.map((k, v) => MapEntry(k.toLowerCase(), v))
            ?? const {},
      );
      _cooldown.markRateLimited(profileId, retryAfter, DateTime.now());
      throw RateLimitFailure(retryAfter);
    }
    if (status == 401 || status == 403) {
      throw const InvalidKeyFailure();
    }
    throw NetworkFailure(status == null ? 'network' : 'http_$status');
  }

  String _endpoint(ByokProfile profile, String path) {
    final base = normalizeBaseUrl(profile.baseUrl ?? '');
    if (base.isEmpty) throw const NetworkFailure('missing_base_url');
    return '$base/$path';
  }

  Future<bool> validateKey({
    required ByokProfile profile,
    required String? apiKey,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        _endpoint(profile, 'models'),
        options: Options(headers: authHeaders(apiKey)),
        cancelToken: cancelToken,
      );
      return response.statusCode == 200;
    } on DioException catch (e) {
      _mapDioError(e, profile.id);
    }
  }

  Future<List<String>> fetchModels({
    required ByokProfile profile,
    required String? apiKey,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        _endpoint(profile, 'models'),
        options: Options(headers: authHeaders(apiKey)),
        cancelToken: cancelToken,
      );
      final dynamic body = response.data;
      final dynamic rawList = switch (body) {
        List() => body,
        Map() when body['data'] is List => body['data'],
        Map() when body['models'] is List => body['models'],
        _ => const <dynamic>[],
      };
      final ids = <String>{};
      for (final item in rawList as List) {
        if (item is Map) {
          final id = item['id'] ?? item['name'] ?? item['model'];
          if (id is String && id.trim().isNotEmpty) ids.add(id.trim());
        } else if (item is String && item.trim().isNotEmpty) {
          ids.add(item.trim());
        }
      }
      final sorted = ids.toList()..sort();
      return sorted;
    } on DioException catch (e) {
      _mapDioError(e, profile.id);
    }
  }

  Future<String> complete({
    required ByokProfile profile,
    required String? apiKey,
    required String system,
    required String user,
    bool structuredJson = false,
    CancelToken? cancelToken,
  }) async {
    if (!profile.capabilities.contains(Capability.text)) {
      throw const CapabilityFailure({'text'});
    }
    final useJsonMode =
        structuredJson && profile.capabilities.contains(Capability.structuredJson);
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _endpoint(profile, 'chat/completions'),
        options: Options(headers: authHeaders(apiKey)),
        cancelToken: cancelToken,
        data: {
          'model': profile.defaultTextModel,
          'stream': false,
          if (useJsonMode) 'response_format': {'type': 'json_object'},
          'messages': [
            {'role': 'system', 'content': system},
            {'role': 'user', 'content': user},
          ],
        },
      );
      final content =
          response.data?['choices']?[0]?['message']?['content'] as String?;
      return content ?? '';
    } on DioException catch (e) {
      _mapDioError(e, profile.id);
    }
  }

  Future<String> visionExtract({
    required ByokProfile profile,
    required String? apiKey,
    required Uint8List imageBytes,
    required String mimeType,
    required String prompt,
    CancelToken? cancelToken,
  }) async {
    if (!profile.capabilities.contains(Capability.vision)) {
      throw const CapabilityFailure({'vision'});
    }
    if ((profile.defaultVisionModel ?? '').trim().isEmpty) {
      throw const CapabilityFailure({'vision_model'});
    }
    final dataUri = 'data:$mimeType;base64,${base64Encode(imageBytes)}';
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _endpoint(profile, 'chat/completions'),
        options: Options(headers: authHeaders(apiKey)),
        cancelToken: cancelToken,
        data: {
          'model': profile.defaultVisionModel,
          'stream': false,
          'messages': [
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': prompt},
                {
                  'type': 'image_url',
                  'image_url': {'url': dataUri},
                },
              ],
            },
          ],
        },
      );
      return response.data?['choices']?[0]?['message']?['content']
              as String? ??
          '';
    } on DioException catch (e) {
      _mapDioError(e, profile.id);
    }
  }

  Future<String> transcribeAudio({
    required ByokProfile profile,
    required String? apiKey,
    required Uint8List audioBytes,
    required String filename,
    CancelToken? cancelToken,
  }) async {
    if (!profile.capabilities.contains(Capability.audioStt)) {
      throw const CapabilityFailure({'audioStt'});
    }
    if ((profile.defaultAudioModel ?? '').trim().isEmpty) {
      throw const CapabilityFailure({'audio_model'});
    }
    try {
      final form = FormData.fromMap({
        'model': profile.defaultAudioModel,
        'file': MultipartFile.fromBytes(audioBytes, filename: filename),
      });
      final response = await _dio.post<Map<String, dynamic>>(
        _endpoint(profile, 'audio/transcriptions'),
        options: Options(headers: authHeaders(apiKey)),
        cancelToken: cancelToken,
        data: form,
      );
      return response.data?['text'] as String? ?? '';
    } on DioException catch (e) {
      _mapDioError(e, profile.id);
    }
  }

  Future<Uint8List> synthesizeSpeech({
    required ByokProfile profile,
    required String? apiKey,
    required String text,
    String voice = 'alloy',
    String responseFormat = 'mp3',
    CancelToken? cancelToken,
  }) async {
    if (!profile.capabilities.contains(Capability.audioTts)) {
      throw const CapabilityFailure({'audioTts'});
    }
    if ((profile.defaultAudioModel ?? '').trim().isEmpty) {
      throw const CapabilityFailure({'audio_model'});
    }
    try {
      final response = await _dio.post<List<int>>(
        _endpoint(profile, 'audio/speech'),
        options: Options(
          headers: authHeaders(apiKey),
          responseType: ResponseType.bytes,
        ),
        cancelToken: cancelToken,
        data: {
          'model': profile.defaultAudioModel,
          'input': text,
          'voice': voice,
          'response_format': responseFormat,
        },
      );
      final bytes = response.data ?? const <int>[];
      return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    } on DioException catch (e) {
      _mapDioError(e, profile.id);
    }
  }

  Future<Uint8List> generateImage({
    required ByokProfile profile,
    required String? apiKey,
    required String prompt,
    String size = '1024x1024',
    CancelToken? cancelToken,
  }) async {
    if (!profile.capabilities.contains(Capability.imageGen)) {
      throw const CapabilityFailure({'imageGen'});
    }
    if ((profile.defaultImageModel ?? '').trim().isEmpty) {
      throw const CapabilityFailure({'image_model'});
    }
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _endpoint(profile, 'images/generations'),
        options: Options(headers: authHeaders(apiKey)),
        cancelToken: cancelToken,
        data: {
          'model': profile.defaultImageModel,
          'prompt': prompt,
          'n': 1,
          'size': size,
        },
      );
      final data = response.data?['data'];
      if (data is List && data.isNotEmpty && data.first is Map) {
        final first = Map<String, dynamic>.from(data.first as Map);
        final b64 = first['b64_json'];
        if (b64 is String && b64.trim().isNotEmpty) {
          try {
            return base64Decode(b64.trim());
          } on FormatException {
            throw const EmptyResponseFailure();
          }
        }
        final url = first['url'];
        if (url is String && url.trim().isNotEmpty) {
          final imageResponse = await _dio.get<List<int>>(
            url.trim(),
            options: Options(responseType: ResponseType.bytes),
            cancelToken: cancelToken,
          );
          final bytes = imageResponse.data ?? const <int>[];
          if (bytes.isEmpty) throw const EmptyResponseFailure();
          return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
        }
      }
      throw const EmptyResponseFailure();
    } on DioException catch (e) {
      _mapDioError(e, profile.id);
    }
  }

  Stream<String> streamChat({
    required ByokProfile profile,
    required String? apiKey,
    required String system,
    required String user,
    CancelToken? cancelToken,
  }) async* {
    if (!profile.capabilities.contains(Capability.text)) {
      throw const CapabilityFailure({'text'});
    }
    if (!profile.capabilities.contains(Capability.streaming)) {
      yield await complete(
        profile: profile,
        apiKey: apiKey,
        system: system,
        user: user,
        cancelToken: cancelToken,
      );
      return;
    }
    try {
      final response = await _dio.post<ResponseBody>(
        _endpoint(profile, 'chat/completions'),
        options: Options(
          headers: authHeaders(apiKey),
          responseType: ResponseType.stream,
        ),
        cancelToken: cancelToken,
        data: {
          'model': profile.defaultTextModel,
          'stream': true,
          'messages': [
            {'role': 'system', 'content': system},
            {'role': 'user', 'content': user},
          ],
        },
      );
      final body = response.data;
      if (body == null) return;
      final lines = utf8.decoder
          .bind(body.stream)
          .transform(const LineSplitter());
      await for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || !trimmed.startsWith('data:')) continue;
        final payload = trimmed.substring(5).trim();
        if (payload == '[DONE]') break;
        try {
          final json = jsonDecode(payload) as Map<String, dynamic>;
          final delta = json['choices']?[0]?['delta']?['content'] as String?;
          if (delta != null && delta.isNotEmpty) yield delta;
        } on FormatException {
          // Ignore malformed keep-alive fragments.
        }
      }
    } on DioException catch (e) {
      _mapDioError(e, profile.id);
    }
  }
}
