import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/exports_vault/data/exported_files_repository.dart';
import '../../features/settings/data/preferences_repository.dart';
import '../utils/ids.dart';
import 'export_exceptions.dart';
import 'export_paths.dart';

/// Manages the public external export folder. On Android it uses a persisted
/// SAF directory tree URI through a dedicated MethodChannel; on other platforms
/// it writes to a user-picked file URI or an injected test directory.
class ExternalExportManager {
  ExternalExportManager({
    required this.repository,
    required this.preferences,
    MethodChannel? channel,
    this.platformOverride,
  }) : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.qubitagent.app/saf';
  static const String exportDirectoryKey = 'export_directory_uri';

  final ExportedFilesRepository repository;
  final PreferencesRepository preferences;
  final MethodChannel _channel;
  final TargetPlatform? platformOverride;

  TargetPlatform get _platform =>
      platformOverride ?? defaultTargetPlatform;

  bool get _isAndroid => _platform == TargetPlatform.android;

  Future<String?> getExportDirectoryUri() {
    return preferences.get(exportDirectoryKey);
  }

  Future<void> setExportDirectoryUri(String? uri) async {
    if (uri == null || uri.trim().isEmpty) {
      await preferences.set(exportDirectoryKey, '');
    } else {
      await preferences.set(exportDirectoryKey, uri.trim());
    }
  }

  Future<String?> pickExportDirectory() async {
    if (_isAndroid) {
      final uri = await _channel.invokeMethod<String>('pickDirectory');
      if (uri == null || uri.trim().isEmpty) return null;
      await setExportDirectoryUri(uri);
      return uri;
    }
    final picked = await FilePicker.pickDirectory();
    if (picked == null) return null;
    final value = picked.toString();
    await setExportDirectoryUri(value);
    return value;
  }

  Future<ExportedFileResult> writeFile({
    required String relativeFolder,
    required String fileName,
    required Uint8List bytes,
    required String format,
    String? notebookId,
    String? artifactId,
  }) async {
    final uri = await getExportDirectoryUri();
    if (uri == null || uri.trim().isEmpty) {
      throw const ExportDirectoryException('export_directory_not_set');
    }
    final mime = mimeTypeForFormat(format);
    final relativePath = '$relativeFolder/$fileName';
    final String externalUri;
    if (_isAndroid) {
      try {
        final written = await _channel.invokeMethod<String>('writeFile', {
          'treeUri': uri,
          'relativePath': relativeFolder,
          'fileName': fileName,
          'mimeType': mime,
          'bytes': bytes,
        });
        if (written == null || written.isEmpty) {
          throw const ExportDirectoryException('export_write_failed');
        }
        externalUri = written;
      } on PlatformException {
        throw const ExportDirectoryException('export_write_failed');
      } on MissingPluginException {
        throw const ExportDirectoryException('export_write_failed');
      }
    } else if (uri.startsWith('file:')) {
      final rawBaseDir = Uri.parse(uri).toFilePath();
      final baseDir = rawBaseDir.replaceFirst(RegExp(r'[\\/]+$'), '');
      final file = File('$baseDir/$relativeFolder/$fileName');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      externalUri = file.uri.toString();
    } else {
      final base = await getApplicationDocumentsDirectory();
      final file = File(
        '${base.path}${Platform.pathSeparator}'
        '${relativeFolder.replaceAll('/', Platform.pathSeparator)}'
        '${Platform.pathSeparator}$fileName',
      );
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      externalUri = file.uri.toString();
    }
    final record = await repository.record(
      id: newId(),
      notebookId: notebookId,
      artifactId: artifactId,
      fileName: fileName,
      format: format,
      externalUri: externalUri,
      sizeBytes: bytes.length,
    );
    return ExportedFileResult(record: record, relativePath: relativePath);
  }

  Future<bool> openFile(String externalUri) async {
    if (_isAndroid) {
      try {
        final opened = await _channel.invokeMethod<bool>('openFile', {
          'uri': externalUri,
          'mimeType': _mimeFromUri(externalUri),
        });
        return opened ?? false;
      } on PlatformException {
        return false;
      } on MissingPluginException {
        return false;
      }
    }
    return false;
  }

  Future<bool> shareFile(String externalUri, {String? mimeType}) async {
    if (_isAndroid) {
      try {
        final shared = await _channel.invokeMethod<bool>('shareFile', {
          'uri': externalUri,
          'mimeType': mimeType ?? _mimeFromUri(externalUri),
        });
        return shared ?? false;
      } on PlatformException {
        return false;
      } on MissingPluginException {
        return false;
      }
    }
    return false;
  }

  Future<void> deleteRecordAndFile(ExportedFileEntity record) async {
    if (_isAndroid) {
      try {
        await _channel.invokeMethod<bool>('deleteFile', {
          'uri': record.externalUri,
        });
      } on PlatformException {
        // The file may already be gone; still remove the history row.
      } on MissingPluginException {
        // Nothing else to delete on unsupported platforms.
      }
    } else if (record.externalUri.startsWith('file:')) {
      try {
        final file = File(Uri.parse(record.externalUri).toFilePath());
        if (await file.exists()) await file.delete();
      } catch (_) {
        // Ignore missing files.
      }
    }
    await repository.deleteById(record.id);
  }

  String _mimeFromUri(String uri) {
    final lower = uri.toLowerCase();
    if (lower.endsWith('.html') || lower.endsWith('.htm')) return 'text/html';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.md')) return 'text/markdown';
    if (lower.endsWith('.txt')) return 'text/plain';
    if (lower.endsWith('.json')) return 'application/json';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.svg')) return 'image/svg+xml';
    if (lower.endsWith('.mp3')) return 'audio/mpeg';
    if (lower.endsWith('.csv')) return 'text/csv';
    return 'application/octet-stream';
  }

  /// Parses a SAF document id from a tree URI (shared helper for tests).
  static String? treeDocumentId(String treeUri) {
    try {
      final decoded = Uri.decodeComponent(treeUri);
      final marker = '/tree/';
      final idx = decoded.indexOf(marker);
      if (idx < 0) return null;
      final rest = decoded.substring(idx + marker.length);
      final slash = rest.indexOf('/document/');
      final id = slash >= 0 ? rest.substring(0, slash) : rest.split('/').first;
      return id.isEmpty ? null : id;
    } catch (_) {
      return null;
    }
  }

  /// Exposed for tests: encodes bytes as base64 when needed by callers.
  static String encodeBase64(Uint8List bytes) => base64Encode(bytes);
}
