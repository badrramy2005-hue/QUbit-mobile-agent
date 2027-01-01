import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';

import '../../../core/capabilities/capability_gate.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/isolates/chunker.dart';
import '../../../core/isolates/pdf_ingestion.dart';
import '../../../core/isolates/text_ingestion.dart';
import '../../../core/network/api_client.dart';
import '../../assistant/application/link_media_extractor.dart';
import '../../byok/data/byok_repository.dart';
import '../../notebooks/data/notebook_repository.dart';
import '../data/source_repository.dart';
import '../domain/source_entity.dart';

const int maxUrlBytes = 5 * 1024 * 1024;

const Map<String, String> _mimeByExtension = {
  'pdf': 'application/pdf',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'txt': 'text/plain',
  'md': 'text/markdown',
  'csv': 'text/csv',
  'json': 'application/json',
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

class SourceIngestionService {
  SourceIngestionService({
    required this.sources,
    required this.notebooks,
    required this.byok,
    required this.api,
    required this.dio,
  });

  final SourceRepository sources;
  final NotebookRepository notebooks;
  final ByokRepository byok;
  final ByokApiClient api;
  final Dio dio;

  Future<SourceEntity> addPastedText({
    required String notebookId,
    required String title,
    required String text,
    CancelToken? cancelToken,
  }) async {
    final source = await _create(
      notebookId: notebookId,
      title: title,
      mimeType: 'text/plain',
      originType: 'paste',
    );
    return _ingest(
      source,
      () => ingestPlainText(text),
      cancelToken: cancelToken,
    );
  }

  Future<SourceEntity> addUrl({
    required String notebookId,
    required String url,
    CancelToken? cancelToken,
  }) async {
    final uri = Uri.tryParse(url.trim());
    final valid = uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    final trimmed = url.trim();
    final originType = !valid
        ? 'web'
        : parseYouTubeId(trimmed) != null
        ? 'youtube'
        : parseDriveId(trimmed) != null
        ? 'drive'
        : 'web';
    final title = valid
        ? (uri.path.isEmpty || uri.path == '/' ? uri.host : '${uri.host}${uri.path}')
        : trimmed;
    final source = await _create(
      notebookId: notebookId,
      title: title,
      mimeType: 'text/plain',
      originType: originType,
      remoteUrl: trimmed,
    );
    if (!valid) {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: 'invalid_url',
      );
      return (await sources.getSource(source.id))!;
    }
    final extractor = LinkMediaExtractor(dio: dio, byok: byok, api: api);
    return _ingest(
      source,
      () async {
        final content = await extractor.extractUrl(
          trimmed,
          cancelToken: cancelToken,
        );
        return ingestPlainText(content.text);
      },
      cancelToken: cancelToken,
    );
  }

  Future<SourceEntity> addFile({
    required String notebookId,
    required PlatformFile file,
    CancelToken? cancelToken,
  }) async {
    final name = file.name;
    final ext = name.contains('.')
        ? name.split('.').last.toLowerCase()
        : '';
    final mimeType = _mimeByExtension[ext] ?? 'application/octet-stream';
    final source = await _create(
      notebookId: notebookId,
      title: name,
      mimeType: mimeType,
      originType: _imageExts.contains(ext)
          ? 'image'
          : _audioExts.contains(ext)
          ? 'audio'
          : 'file',
      localPath: file.path,
    );

    final supported =
        ext == 'pdf' || ext == 'docx' || _textExts.contains(ext) ||
        _imageExts.contains(ext) || _audioExts.contains(ext);
    if (!supported) {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: 'unsupported_type',
      );
      return (await sources.getSource(source.id))!;
    }

    final knownSize = file.lengthSync();
    if (knownSize != null && knownSize > maxDocumentBytes) {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: 'source_too_large',
      );
      return (await sources.getSource(source.id))!;
    }
    List<int> bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: 'file_read_failed',
      );
      return (await sources.getSource(source.id))!;
    }
    if (bytes.length > maxDocumentBytes) {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: 'source_too_large',
      );
      return (await sources.getSource(source.id))!;
    }
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);

    if (_imageExts.contains(ext)) {
      return _ingestImage(source, data, mimeType, cancelToken: cancelToken);
    }
    if (_audioExts.contains(ext)) {
      return _ingestAudio(source, data, name, cancelToken: cancelToken);
    }

    return _ingest(
      source,
      () async {
        if (ext == 'pdf') {
          final chunks = await ingestPdfBytes(data);
          return chunks;
        }
        return ingestDocumentBytes(data, ext);
      },
      cancelToken: cancelToken,
    );
  }

  Future<SourceEntity> _ingestImage(
    SourceEntity source,
    Uint8List bytes,
    String mimeType, {
    CancelToken? cancelToken,
  }) async {
    final profile = await byok.getActiveProfile();
    if (profile == null) {
      await sources.updateStatus(
        source.id,
        SourceStatus.needsOcr,
        errorCode: 'no_byok_profile',
      );
      return (await sources.getSource(source.id))!;
    }
    final gate = checkPayload(
      payload: PayloadKind.image,
      profileCapabilities: profile.capabilities,
    );
    if (gate is GateBlocked) {
      await sources.updateStatus(
        source.id,
        SourceStatus.needsOcr,
        errorCode: 'vision_unavailable',
      );
      return (await sources.getSource(source.id))!;
    }
    final apiKey = await byok.readApiKey(profile.id);
    return _ingest(
      source,
      () async {
        final text = await api.visionExtract(
          profile: profile,
          apiKey: apiKey,
          imageBytes: bytes,
          mimeType: mimeType,
          prompt: 'Extract all readable text from this image verbatim.',
          cancelToken: cancelToken,
        );
        return ingestPlainText(text);
      },
      cancelToken: cancelToken,
    );
  }

  Future<SourceEntity> _ingestAudio(
    SourceEntity source,
    Uint8List bytes,
    String filename, {
    CancelToken? cancelToken,
  }) async {
    final profile = await byok.getActiveProfile();
    if (profile == null) {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: 'no_byok_profile',
      );
      return (await sources.getSource(source.id))!;
    }
    final gate = checkPayload(
      payload: PayloadKind.audio,
      profileCapabilities: profile.capabilities,
    );
    if (gate is GateBlocked) {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: 'stt_unavailable',
      );
      return (await sources.getSource(source.id))!;
    }
    final apiKey = await byok.readApiKey(profile.id);
    return _ingest(
      source,
      () async {
        final transcript = await api.transcribeAudio(
          profile: profile,
          apiKey: apiKey,
          audioBytes: bytes,
          filename: filename,
          cancelToken: cancelToken,
        );
        return ingestPlainText(transcript);
      },
      cancelToken: cancelToken,
    );
  }

  Future<SourceEntity> _create({
    required String notebookId,
    required String title,
    required String mimeType,
    required String originType,
    String? localPath,
    String? remoteUrl,
  }) {
    return sources.create(
      notebookId: notebookId,
      title: title,
      mimeType: mimeType,
      originType: originType,
      localPath: localPath,
      remoteUrl: remoteUrl,
      status: SourceStatus.parsing,
    );
  }

  /// Rebuilds chunks for an existing source from its stored text (or from the
  /// original local file when no chunks were produced yet).
  Future<SourceEntity> reindex(SourceEntity source) async {
    await sources.updateStatus(source.id, SourceStatus.parsing);
    final existing = await sources.getChunkContents(source.id);
    if (existing.isNotEmpty) {
      await sources.deleteChunks(source.id);
      final text = existing.join('\n\n');
      return _ingest(source, () => ingestPlainText(text));
    }
    final path = source.localPath;
    if (path != null && path.isNotEmpty) {
      try {
        final data = await File(path).readAsBytes();
        if (data.length > maxDocumentBytes) {
          await sources.updateStatus(
            source.id,
            SourceStatus.failed,
            errorCode: 'source_too_large',
          );
          return (await sources.getSource(source.id))!;
        }
        final mime = source.mimeType;
        if (mime == 'application/pdf') {
          return await _ingest(source, () => ingestPdfBytes(data));
        }
        if (mime.startsWith('image/')) {
          return await _ingestImage(source, data, mime);
        }
        if (mime.startsWith('audio/')) {
          return await _ingestAudio(source, data, source.title);
        }
        final ext = source.title.contains('.')
            ? source.title.split('.').last.toLowerCase()
            : '';
        return await _ingest(source, () => ingestDocumentBytes(data, ext));
      } catch (_) {
        await sources.updateStatus(
          source.id,
          SourceStatus.failed,
          errorCode: 'file_read_failed',
        );
        return (await sources.getSource(source.id))!;
      }
    }
    final url = source.remoteUrl;
    if (url != null && url.isNotEmpty) {
      await sources.deleteChunks(source.id);
      final extractor = LinkMediaExtractor(dio: dio, byok: byok, api: api);
      return _ingest(source, () async {
        final content = await extractor.extractUrl(url);
        return ingestPlainText(content.text);
      });
    }
    await sources.updateStatus(
      source.id,
      SourceStatus.failed,
      errorCode: 'empty_source',
    );
    return (await sources.getSource(source.id))!;
  }

  Future<SourceEntity> _ingest(
    SourceEntity source,
    Future<List<ChunkDraft>> Function() parse, {
    CancelToken? cancelToken,
  }) async {
    try {
      final chunks = await parse();
      if (chunks.isEmpty) {
        await sources.updateStatus(
          source.id,
          SourceStatus.failed,
          errorCode: 'empty_source',
        );
        return (await sources.getSource(source.id))!;
      }
      await sources.insertChunks(
        sourceId: source.id,
        notebookId: source.notebookId,
        chunks: chunks,
      );
      final pageCount = _maxPage(chunks);
      await sources.updateStatus(
        source.id,
        SourceStatus.indexed,
        pageCount: pageCount,
      );
      await notebooks.touch(source.notebookId);
    } on SourceTooLargeException {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: 'source_too_large',
      );
    } on PdfEncryptedException {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: 'pdf_encrypted',
      );
    } on AppFailure catch (e) {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: e.code,
      );
    } on FormatException catch (e) {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: e.message.isEmpty ? 'parse_failed' : e.message,
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: status == 401 || status == 403
            ? 'invalid_api_key'
            : status == null
            ? 'network'
            : 'http_$status',
      );
    } catch (_) {
      await sources.updateStatus(
        source.id,
        SourceStatus.failed,
        errorCode: 'parse_failed',
      );
    }
    return (await sources.getSource(source.id))!;
  }

  int? _maxPage(List<ChunkDraft> chunks) {
    final regex = RegExp(r'^p\.\s*(\d+)$');
    int? max;
    for (final chunk in chunks) {
      final match = regex.firstMatch(chunk.locatorLabel);
      if (match == null) continue;
      final page = int.parse(match.group(1)!);
      if (max == null || page > max) max = page;
    }
    return max;
  }
}
