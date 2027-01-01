import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/security/secure_vault.dart';
import '../../settings/data/preferences_repository.dart';

class WebSearchResult {
  const WebSearchResult({
    required this.title,
    required this.url,
    required this.snippet,
  });

  final String title;
  final String url;
  final String snippet;
}

/// Queries the configured search provider API. When no custom endpoint is
/// configured it uses DuckDuckGo's keyless Instant Answer JSON API. Secrets
/// (optional API key) are read from the secure vault and only sent in headers.
class WebSearchService {
  WebSearchService({
    required this.preferences,
    required this.vault,
    required this.dio,
  });

  static const String endpointKey = 'web_search_endpoint';
  static const String apiKeySecret = 'web_search_api_key';
  static const String defaultEndpoint = 'https://api.duckduckgo.com/';

  final PreferencesRepository preferences;
  final SecureVault vault;
  final Dio dio;

  Future<String> getEndpoint() async {
    final raw = (await preferences.get(endpointKey))?.trim() ?? '';
    return raw.isEmpty ? defaultEndpoint : raw;
  }

  Future<void> setEndpoint(String endpoint) {
    return preferences.set(endpointKey, endpoint.trim());
  }

  Future<void> saveApiKey(String key) => vault.writeSecret(apiKeySecret, key);

  Future<String?> readApiKey() => vault.readSecret(apiKeySecret);

  Future<void> clearApiKey() => vault.deleteSecret(apiKeySecret);

  Future<bool> hasApiKey() async {
    final key = await readApiKey();
    return key != null && key.trim().isNotEmpty;
  }

  Future<List<WebSearchResult>> search(
    String query, {
    CancelToken? cancelToken,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final endpoint = await getEndpoint();
    final key = await readApiKey();
    try {
      if (endpoint.contains('duckduckgo.com')) {
        return await _searchDuckDuckGo(q, cancelToken: cancelToken);
      }
      return await _searchConfigured(
        endpoint: endpoint,
        query: q,
        key: key,
        cancelToken: cancelToken,
      );
    } on WebSearchFailure {
      rethrow;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw WebSearchFailure('web_search_failed');
    } catch (_) {
      throw const WebSearchFailure('web_search_failed');
    }
  }

  Future<List<WebSearchResult>> _searchDuckDuckGo(
    String query, {
    CancelToken? cancelToken,
  }) async {
    final response = await dio.get<dynamic>(
      defaultEndpoint,
      queryParameters: const {
        'format': 'json',
        'no_html': '1',
        'skip_disambig': '1',
      },
      options: Options(responseType: ResponseType.plain),
      cancelToken: cancelToken,
    );
    var data = response.data;
    if (data is String) {
      data = jsonDecode(data);
    }
    if (data is! Map) return const [];
    final map = Map<String, dynamic>.from(data);
    final results = <WebSearchResult>[];
    final abstractText = (map['AbstractText'] as String?)?.trim() ?? '';
    if (abstractText.isNotEmpty) {
      results.add(
        WebSearchResult(
          title: (map['Heading'] as String?)?.trim().isNotEmpty == true
              ? (map['Heading'] as String).trim()
              : query,
          url: (map['AbstractURL'] as String?)?.trim() ?? '',
          snippet: abstractText,
        ),
      );
    }
    final answer = (map['Answer'] as String?)?.trim() ?? '';
    if (answer.isNotEmpty && results.isEmpty) {
      results.add(
        WebSearchResult(
          title: query,
          url: (map['AbstractURL'] as String?)?.trim() ?? '',
          snippet: answer,
        ),
      );
    }
    final related = map['RelatedTopics'];
    if (related is List) {
      _collectDuckTopics(related, results);
    }
    return results.take(8).toList();
  }

  void _collectDuckTopics(List<dynamic> topics, List<WebSearchResult> out) {
    for (final item in topics) {
      if (out.length >= 8) return;
      if (item is! Map) continue;
      final text = item['Text'];
      if (text is String && text.trim().isNotEmpty) {
        final url = item['FirstURL'];
        out.add(
          WebSearchResult(
            title: text.trim().split(' - ').first,
            url: url is String ? url.trim() : '',
            snippet: text.trim(),
          ),
        );
      }
      final nested = item['Topics'];
      if (nested is List) _collectDuckTopics(nested, out);
    }
  }

  Future<List<WebSearchResult>> _searchConfigured({
    required String endpoint,
    required String query,
    required String? key,
    CancelToken? cancelToken,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final trimmedKey = key?.trim() ?? '';
    if (trimmedKey.isNotEmpty) {
      headers['Authorization'] = 'Bearer $trimmedKey';
    }
    final response = await dio.post<dynamic>(
      endpoint,
      options: Options(headers: headers, responseType: ResponseType.plain),
      data: {'query': query},
      cancelToken: cancelToken,
    );
    var data = response.data;
    if (data is String) {
      data = jsonDecode(data);
    }
    if (data is! Map) return const [];
    final map = Map<String, dynamic>.from(data);
    final raw = switch (map['results']) {
      final List l => l,
      _ => switch (map['items']) {
        final List l => l,
        _ => const <dynamic>[],
      },
    };
    final out = <WebSearchResult>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final m = Map<String, dynamic>.from(item);
      final title = (m['title'] ?? m['name'] ?? '').toString().trim();
      final url = (m['url'] ?? m['link'] ?? '').toString().trim();
      final snippet =
          (m['content'] ?? m['snippet'] ?? m['description'] ?? m['text'] ?? '')
              .toString()
              .trim();
      if (title.isEmpty && snippet.isEmpty) continue;
      out.add(
        WebSearchResult(
          title: title.isEmpty ? url : title,
          url: url,
          snippet: snippet,
        ),
      );
      if (out.length >= 8) break;
    }
    return out;
  }
}
