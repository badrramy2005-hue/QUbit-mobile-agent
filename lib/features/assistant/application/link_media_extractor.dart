import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';

import '../../../core/capabilities/capability_gate.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/isolates/pdf_ingestion.dart';
import '../../../core/isolates/text_ingestion.dart';
import '../../byok/data/byok_repository.dart';
import '../../byok/domain/byok_profile.dart';
import '../../sources/application/source_ingestion_service.dart'
    show maxUrlBytes;
import '../../../core/network/api_client.dart';

class ExtractedContent {
  const ExtractedContent({
    required this.title,
    required this.text,
    required this.originType,
    required this.mimeType,
    this.remoteUrl,
  });

  final String title;
  final String text;

  /// One of spec §7 origin types: paste, web, youtube, drive, image, audio,
  /// file.
  final String originType;
  final String mimeType;
  final String? remoteUrl;
}

const Map<String, String> _mimeByExt = {
  'pdf': 'application/pdf',
  'docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'txt': 'text/plain',
  'md': 'text/markdown',
  'csv': 'text/csv',
  'json': 'application/json',
  'html': 'text/html',
  'htm': 'text/html',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'webp': 'image/webp',
  'mp3': 'audio/mpeg',
  'wav': 'audio/wav',
  'm4a': 'audio/mp4',
  'ogg': 'audio/ogg',
};

const Set<String> _imageExts = {'png', 'jpg', 'jpeg', 'webp'};
const Set<String> _audioExts = {'mp3', 'wav', 'm4a', 'ogg'};
const Set<String> _textExts = {'txt', 'md', 'csv', 'json'};

String? _extFromPath(String path) {
  final cleaned = path.split('?').first.split('#').first;
  final slash = cleaned.lastIndexOf('/');
  final name = slash >= 0 ? cleaned.substring(slash + 1) : cleaned;
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return null;
  return name.substring(dot + 1).toLowerCase();
}

String _fileNameFromUrl(Uri uri) {
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty) return uri.host;
  return Uri.decodeComponent(segments.last);
}

String? parseYouTubeId(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  final host = uri.host.toLowerCase();
  if (host.contains('youtu.be')) {
    final id = uri.pathSegments.where((s) => s.isNotEmpty).firstOrNull;
    return id;
  }
  if (!host.contains('youtube.com')) return null;
  final v = uri.queryParameters['v'];
  if (v != null && v.trim().isNotEmpty) return v.trim();
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length >= 2 &&
      (segments.first == 'shorts' ||
          segments.first == 'embed' ||
          segments.first == 'live')) {
    return segments[1];
  }
  return null;
}

String? parseDriveId(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  final host = uri.host.toLowerCase();
  if (!host.contains('drive.google.com') && !host.contains('docs.google.com')) {
    return null;
  }
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  for (var i = 0; i < segments.length - 1; i++) {
    if (segments[i] == 'd') return segments[i + 1];
  }
  return uri.queryParameters['id'];
}

class LinkMediaExtractor {
  LinkMediaExtractor({
    required this.dio,
    required this.byok,
    required this.api,
  });

  final Dio dio;
  final ByokRepository byok;
  final ByokApiClient api;

  ExtractedContent extractPasted(String text, {String title = 'Pasted text'}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const ExtractionFailure('empty_source');
    }
    return ExtractedContent(
      title: title,
      text: trimmed,
      originType: 'paste',
      mimeType: 'text/plain',
    );
  }

  Future<ExtractedContent> extractUrl(
    String rawUrl, {
    CancelToken? cancelToken,
  }) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const ExtractionFailure('invalid_url');
    }
    final url = uri.toString();
    final ytId = parseYouTubeId(url);
    if (ytId != null) {
      return _extractYouTube(url, ytId, cancelToken: cancelToken);
    }
    final driveId = parseDriveId(url);
    if (driveId != null) {
      return _extractDrive(url, uri, driveId, cancelToken: cancelToken);
    }
    return _extractWeb(url, uri, cancelToken: cancelToken);
  }

  Future<ExtractedContent> _extractYouTube(
    String url,
    String videoId, {
    CancelToken? cancelToken,
  }) async {
    var title = 'YouTube video';
    var author = '';
    var description = '';
    try {
      final oembed = await dio.get<dynamic>(
        'https://www.youtube.com/oembed',
        queryParameters: {'url': url, 'format': 'json'},
        options: Options(responseType: ResponseType.plain),
        cancelToken: cancelToken,
      );
      var data = oembed.data;
      if (data is String) data = jsonDecode(data);
      if (data is Map) {
        title = (data['title'] ?? title).toString().trim();
        author = (data['author_name'] ?? '').toString().trim();
      }
    } catch (_) {
      // oEmbed is best-effort; the transcript/page fallback still runs.
    }

    String? transcript;
    try {
      final page = await dio.get<String>(
        'https://www.youtube.com/watch',
        queryParameters: {'v': videoId},
        options: Options(
          responseType: ResponseType.plain,
          headers: const {'Accept-Language': 'en'},
        ),
        cancelToken: cancelToken,
      );
      final html = page.data ?? '';
      final titleMatch = RegExp(
        r'<meta name="title" content="([^"]+)"',
      ).firstMatch(html);
      if (titleMatch != null && title == 'YouTube video') {
        title = _decodeEntities(titleMatch.group(1)!);
      }
      final descMatch = RegExp(
        r'"shortDescription":"((?:\\.|[^"\\])*)"',
      ).firstMatch(html);
      if (descMatch != null) {
        try {
          description = jsonDecode('"${descMatch.group(1)}"') as String;
        } catch (_) {
          description = descMatch.group(1)!.replaceAll(r'\n', '\n');
        }
      }
      final captionMatch = RegExp(
        r'"captionTracks":(\[.*?\])',
      ).firstMatch(html);
      if (captionMatch != null) {
        try {
          final tracks = jsonDecode(captionMatch.group(1)!) as List;
          if (tracks.isNotEmpty && tracks.first is Map) {
            var best = Map<String, dynamic>.from(tracks.first as Map);
            for (final t in tracks) {
              if (t is Map && (t['languageCode'] == 'en' || t['vssId'] == '.en')) {
                best = Map<String, dynamic>.from(t);
                break;
              }
            }
            var baseUrl = (best['baseUrl'] ?? '').toString();
            baseUrl = baseUrl.replaceAll(r'\u0026', '&');
            if (baseUrl.isNotEmpty) {
              final cap = await dio.get<String>(
                baseUrl,
                options: Options(responseType: ResponseType.plain),
                cancelToken: cancelToken,
              );
              transcript = _parseTranscriptXml(cap.data ?? '');
            }
          }
        } catch (_) {
          // Transcript unavailable; description is still returned.
        }
      }
    } catch (_) {
      // Page fetch failed; oEmbed metadata is still returned.
    }

    final buffer = StringBuffer()..writeln(title);
    if (author.isNotEmpty) buffer.writeln('By $author');
    if (transcript != null && transcript.trim().isNotEmpty) {
      buffer.writeln();
      buffer.writeln('Transcript:');
      buffer.writeln(transcript.trim());
    } else if (description.trim().isNotEmpty) {
      buffer.writeln();
      buffer.writeln(description.trim());
    } else {
      buffer.writeln('Source: $url');
    }
    return ExtractedContent(
      title: title,
      text: buffer.toString().trim(),
      originType: 'youtube',
      mimeType: 'text/plain',
      remoteUrl: url,
    );
  }

  String _parseTranscriptXml(String xml) {
    final buffer = StringBuffer();
    final matches = RegExp(r'<text[^>]*>([\s\S]*?)</text>').allMatches(xml);
    for (final m in matches) {
      final text = _decodeEntities(m.group(1) ?? '').replaceAll('\n', ' ');
      if (text.trim().isNotEmpty) {
        if (buffer.isNotEmpty) buffer.write(' ');
        buffer.write(text.trim());
      }
    }
    return buffer.toString();
  }

  Future<ExtractedContent> _extractDrive(
    String url,
    Uri uri,
    String fileId, {
    CancelToken? cancelToken,
  }) async {
    final host = uri.host.toLowerCase();
    String downloadUrl;
    String extensionHint = '';
    if (host.contains('docs.google.com')) {
      final first = uri.pathSegments.where((s) => s.isNotEmpty).firstOrNull ?? '';
      if (first.contains('document')) {
        downloadUrl =
            'https://docs.google.com/document/d/$fileId/export?format=txt';
        extensionHint = 'txt';
      } else if (first.contains('spreadsheets')) {
        downloadUrl =
            'https://docs.google.com/spreadsheets/d/$fileId/export?format=csv';
        extensionHint = 'csv';
      } else if (first.contains('presentation')) {
        downloadUrl =
            'https://docs.google.com/presentation/d/$fileId/export/txt';
        extensionHint = 'txt';
      } else {
        downloadUrl = 'https://drive.google.com/uc?export=download&id=$fileId';
      }
    } else {
      downloadUrl = 'https://drive.google.com/uc?export=download&id=$fileId';
    }
    try {
      final response = await dio.get<List<int>>(
        downloadUrl,
        options: Options(responseType: ResponseType.bytes),
        cancelToken: cancelToken,
      );
      final bytes = response.data ?? const <int>[];
      if (bytes.isEmpty) {
        throw const ExtractionFailure('extraction_failed');
      }
      if (bytes.length > maxUrlBytes) {
        throw const ExtractionFailure('source_too_large');
      }
      final contentType = response.headers.value('content-type') ?? '';
      final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      var ext = extensionHint;
      if (ext.isEmpty) {
        final fromUrl = _extFromPath(downloadUrl);
        if (fromUrl != null && _mimeByExt.containsKey(fromUrl)) ext = fromUrl;
      }
      if (ext.isEmpty) {
        if (contentType.contains('pdf')) {
          ext = 'pdf';
        } else if (contentType.contains('json')) {
          ext = 'json';
        } else if (contentType.contains('csv')) {
          ext = 'csv';
        } else if (contentType.contains('html')) {
          ext = 'html';
        } else if (contentType.startsWith('image/')) {
          ext = 'png';
        } else if (contentType.startsWith('audio/')) {
          ext = 'mp3';
        } else {
          ext = 'txt';
        }
      }
      final text = await _extractBytes(
        data,
        ext: ext,
        mimeType: _mimeByExt[ext] ?? (contentType.isEmpty ? 'text/plain' : contentType),
        filename: _fileNameFromUrl(uri),
        cancelToken: cancelToken,
      );
      if (text.trim().isEmpty) {
        throw const ExtractionFailure('empty_source');
      }
      return ExtractedContent(
        title: _fileNameFromUrl(uri),
        text: text.trim(),
        originType: 'drive',
        mimeType: _mimeByExt[ext] ?? 'text/plain',
        remoteUrl: url,
      );
    } on AppFailure {
      rethrow;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw const ExtractionFailure('extraction_failed');
    }
  }

  Future<ExtractedContent> _extractWeb(
    String url,
    Uri uri, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await dio.get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          headers: const {
            'Accept': 'text/html,text/plain,application/json,application/pdf',
          },
        ),
        cancelToken: cancelToken,
      );
      final raw = response.data ?? const <int>[];
      if (raw.length > maxUrlBytes) {
        throw const ExtractionFailure('source_too_large');
      }
      final bytes = raw is Uint8List ? raw : Uint8List.fromList(raw);
      final contentType =
          (response.headers.value('content-type') ?? '').toLowerCase();
      var ext = _extFromPath(uri.path);
      if (ext == null || !_mimeByExt.containsKey(ext)) {
        if (contentType.contains('pdf')) {
          ext = 'pdf';
        } else if (contentType.contains('json')) {
          ext = 'json';
        } else if (contentType.startsWith('image/')) {
          ext = 'png';
        } else if (contentType.startsWith('audio/')) {
          ext = 'mp3';
        } else if (contentType.contains('html')) {
          ext = 'html';
        } else {
          ext = 'txt';
        }
      }
      final title = _fileNameFromUrl(uri);
      final text = await _extractBytes(
        bytes,
        ext: ext,
        mimeType: _mimeByExt[ext] ?? 'text/plain',
        filename: title,
        cancelToken: cancelToken,
      );
      if (text.trim().isEmpty) {
        throw const ExtractionFailure('empty_source');
      }
      return ExtractedContent(
        title: title,
        text: text.trim(),
        originType: 'web',
        mimeType: _mimeByExt[ext] ?? 'text/plain',
        remoteUrl: url,
      );
    } on AppFailure {
      rethrow;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw const ExtractionFailure('extraction_failed');
    }
  }

  Future<ExtractedContent> extractPickedFile(
    PlatformFile file, {
    CancelToken? cancelToken,
  }) async {
    final name = file.name;
    final ext = name.contains('.')
        ? name.split('.').last.toLowerCase()
        : '';
    final mime = _mimeByExt[ext] ?? 'application/octet-stream';
    final origin = _imageExts.contains(ext)
        ? 'image'
        : _audioExts.contains(ext)
        ? 'audio'
        : 'file';
    Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      throw const ExtractionFailure('file_read_failed');
    }
    final text = await _extractBytes(
      bytes,
      ext: ext,
      mimeType: mime,
      filename: name,
      cancelToken: cancelToken,
    );
    if (text.trim().isEmpty) {
      throw const ExtractionFailure('empty_source');
    }
    return ExtractedContent(
      title: name,
      text: text.trim(),
      originType: origin,
      mimeType: mime,
    );
  }

  Future<String> _extractBytes(
    Uint8List bytes, {
    required String ext,
    required String mimeType,
    required String filename,
    CancelToken? cancelToken,
  }) async {
    if (_imageExts.contains(ext)) {
      return _visionExtract(bytes, mimeType, cancelToken: cancelToken);
    }
    if (_audioExts.contains(ext)) {
      return _audioTranscribe(bytes, filename, cancelToken: cancelToken);
    }
    try {
      if (ext == 'pdf') {
        final chunks = await ingestPdfBytes(bytes);
        return chunks.map((c) => c.rawContent).join('\n\n');
      }
      if (ext == 'html' || ext == 'htm') {
        final body = utf8.decode(bytes, allowMalformed: true);
        final chunks = await ingestHtml(body);
        return chunks.map((c) => c.rawContent).join('\n\n');
      }
      if (_textExts.contains(ext) || ext == 'docx') {
        final chunks = await ingestDocumentBytes(bytes, ext);
        return chunks.map((c) => c.rawContent).join('\n\n');
      }
      final body = utf8.decode(bytes, allowMalformed: true);
      return stripHtml(body);
    } on SourceTooLargeException {
      throw const ExtractionFailure('source_too_large');
    } on PdfEncryptedException {
      throw const ExtractionFailure('pdf_encrypted');
    } on FormatException catch (e) {
      throw ExtractionFailure(e.message.isEmpty ? 'parse_failed' : e.message);
    } on AppFailure {
      rethrow;
    } catch (_) {
      throw const ExtractionFailure('parse_failed');
    }
  }

  Future<String> _visionExtract(
    Uint8List bytes,
    String mimeType, {
    CancelToken? cancelToken,
  }) async {
    final profile = await byok.getActiveProfile();
    if (profile == null) throw const ExtractionFailure('no_byok_profile');
    final gate = checkPayload(
      payload: PayloadKind.image,
      profileCapabilities: profile.capabilities,
    );
    if (gate is GateBlocked) {
      throw const ExtractionFailure('vision_unavailable');
    }
    final apiKey = await byok.readApiKey(profile.id);
    return api.visionExtract(
      profile: profile,
      apiKey: apiKey,
      imageBytes: bytes,
      mimeType: mimeType,
      prompt:
          'Extract all readable text from this image verbatim. Describe any '
          'visual content that matters for understanding.',
      cancelToken: cancelToken,
    );
  }

  Future<String> _audioTranscribe(
    Uint8List bytes,
    String filename, {
    CancelToken? cancelToken,
  }) async {
    final profile = await byok.getActiveProfile();
    if (profile == null) throw const ExtractionFailure('no_byok_profile');
    final gate = checkPayload(
      payload: PayloadKind.audio,
      profileCapabilities: profile.capabilities,
    );
    if (gate is GateBlocked) {
      throw const ExtractionFailure('stt_unavailable');
    }
    final apiKey = await byok.readApiKey(profile.id);
    return api.transcribeAudio(
      profile: profile,
      apiKey: apiKey,
      audioBytes: bytes,
      filename: filename,
      cancelToken: cancelToken,
    );
  }

  static String _decodeEntities(String raw) {
    return raw
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&#x27;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
          final code = int.tryParse(m.group(1)!);
          return code == null ? m.group(0)! : String.fromCharCode(code);
        });
  }
}

/// Convenience for callers that only need to know whether a URL is a video.
bool isVideoUrl(String url) => parseYouTubeId(url) != null;

/// Exposed to keep [ByokProfile] referenced for analyzers/tests.
typedef ExtractorProfile = ByokProfile;
