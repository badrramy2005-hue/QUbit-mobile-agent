import 'dart:async';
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

/// Result of a post-write verification probe.
class ExportVerification {
  const ExportVerification({
    required this.verified,
    required this.sizeBytes,
    required this.path,
    required this.timestamp,
    this.format,
    this.errorCode,
  });

  final bool verified;
  final int sizeBytes;
  final String path;
  final int timestamp;
  final String? format;
  final String? errorCode;

  Map<String, dynamic> toJson() => {
    'verified': verified,
    'sizeBytes': sizeBytes,
    'path': path,
    'timestamp': timestamp,
    if (format != null) 'format': format,
    if (errorCode != null) 'errorCode': errorCode,
  };

  static ExportVerification? fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      return ExportVerification(
        verified: map['verified'] == true,
        sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
        path: map['path'] as String? ?? '',
        timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
        format: map['format'] as String?,
        errorCode: map['errorCode'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

class ExportRepairReport {
  const ExportRepairReport({
    required this.checked,
    required this.verified,
    required this.missingRemoved,
    required this.emptyRemoved,
  });

  final int checked;
  final int verified;
  final int missingRemoved;
  final int emptyRemoved;
}

/// Manages the public external export folder. Every Studio action and chat
/// artifact is written outside internal app data:
///
/// * Desktop: `~/Documents/QubitAgent/<NotebookSlug>/...` by default (or a
///   user-picked folder that still receives the `QubitAgent/` subtree).
/// * Android: `Documents/QubitAgent/<NotebookSlug>/...` through MediaStore on
///   Android 10+ via [channelName] (`writeDefaultFile`), or a persisted SAF
///   directory tree when one has been picked.
///
/// After each write the file is verified (`exists`, `length > 0`, readable)
/// before it is indexed in `exported_files`, and the last verification is kept
/// for the diagnostics log.
class ExternalExportManager {
  ExternalExportManager({
    required this.repository,
    required this.preferences,
    MethodChannel? channel,
    this.platformOverride,
    this.documentsDirectoryProvider,
  }) : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.qubitagent.app/saf';
  static const String exportDirectoryKey = 'export_directory_uri';
  static const String lastVerificationKey = 'export_last_verification';

  final ExportedFilesRepository repository;
  final PreferencesRepository preferences;
  final MethodChannel _channel;
  final TargetPlatform? platformOverride;
  final Future<Directory> Function()? documentsDirectoryProvider;

  TargetPlatform get _platform =>
      platformOverride ?? defaultTargetPlatform;

  bool get _isAndroid => _platform == TargetPlatform.android;

  Future<Directory> _documentsDirectory() async {
    final provider = documentsDirectoryProvider;
    if (provider != null) return provider();
    return getApplicationDocumentsDirectory();
  }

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

  /// Human-readable storage root shown in the UI and diagnostics. When no
  /// custom folder is set this is the default public `Documents/QubitAgent`
  /// location that every export falls back to automatically.
  Future<String> effectiveExportRootLabel() async {
    final uri = await getExportDirectoryUri();
    if (uri != null && uri.trim().isNotEmpty) {
      return _isAndroid
          ? 'Documents/QubitAgent (SAF: ${Uri.decodeComponent(uri)})'
          : uri.startsWith('file:')
          ? Uri.parse(uri).toFilePath()
          : uri;
    }
    if (_isAndroid) return 'Documents/QubitAgent';
    final docs = await _documentsDirectory();
    return '${docs.path}${Platform.pathSeparator}QubitAgent';
  }

  /// Short status used by the diagnostics card.
  Future<String> storageAccessStatus() async {
    final uri = await getExportDirectoryUri();
    if (uri != null && uri.trim().isNotEmpty) {
      if (_isAndroid) return 'saf_folder';
      return 'custom_folder';
    }
    return _isAndroid ? 'documents_mediastore' : 'documents_default';
  }

  Future<ExportedFileResult> writeFile({
    required String relativeFolder,
    required String fileName,
    required Uint8List bytes,
    required String format,
    String? notebookId,
    String? artifactId,
  }) async {
    if (bytes.isEmpty) {
      throw const ExportDirectoryException('export_empty_file');
    }
    final storedUri = await getExportDirectoryUri();
    final hasCustomFolder = storedUri != null && storedUri.trim().isNotEmpty;
    final mime = mimeTypeForFormat(format);
    final relativePath = '$relativeFolder/$fileName';
    final String externalUri;
    String? localFilePath;

    if (_isAndroid) {
      try {
        if (hasCustomFolder) {
          final written = await _channel.invokeMethod<String>('writeFile', {
            'treeUri': storedUri,
            'relativePath': relativeFolder,
            'fileName': fileName,
            'mimeType': mime,
            'bytes': bytes,
          });
          if (written == null || written.isEmpty) {
            throw const ExportDirectoryException('export_write_failed');
          }
          externalUri = written;
        } else {
          // Default public storage: Documents/QubitAgent/... via MediaStore.
          final written = await _channel.invokeMethod<String>(
            'writeDefaultFile',
            {
              'relativePath': relativeFolder,
              'fileName': fileName,
              'mimeType': mime,
              'bytes': bytes,
            },
          );
          if (written == null || written.isEmpty) {
            throw const ExportDirectoryException('export_write_failed');
          }
          externalUri = written;
        }
      } on ExportDirectoryException {
        rethrow;
      } on PlatformException {
        throw const ExportDirectoryException('export_write_failed');
      } on MissingPluginException {
        throw const ExportDirectoryException('export_write_failed');
      }
    } else {
      final Directory baseDir;
      if (hasCustomFolder && storedUri.startsWith('file:')) {
        baseDir = Directory(Uri.parse(storedUri).toFilePath());
      } else {
        // Default: user Documents folder. relativeFolder already carries the
        // `QubitAgent/<NotebookSlug>/...` prefix, producing
        // `~/Documents/QubitAgent/<NotebookSlug>/...`.
        baseDir = await _documentsDirectory();
      }
      final basePath = baseDir.path.replaceFirst(
        RegExp(r'[\\/]+$'),
        '',
      );
      final file = File(
        '$basePath${Platform.pathSeparator}'
        '${relativeFolder.replaceAll('/', Platform.pathSeparator)}'
        '${Platform.pathSeparator}$fileName',
      );
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      externalUri = file.uri.toString();
      localFilePath = file.path;
    }

    // Post-write verification before the file is indexed as exported.
    final verification = await _verifyUri(
      externalUri,
      localFilePath: localFilePath,
      format: format,
    );
    if (!verification.verified || verification.sizeBytes <= 0) {
      throw const ExportDirectoryException('export_verify_failed');
    }
    await preferences.set(
      lastVerificationKey,
      jsonEncode(verification.toJson()),
    );

    final record = await repository.record(
      id: newId(),
      notebookId: notebookId,
      artifactId: artifactId,
      fileName: fileName,
      format: format,
      externalUri: externalUri,
      sizeBytes: verification.sizeBytes,
    );
    return ExportedFileResult(record: record, relativePath: relativePath);
  }

  Future<ExportVerification> _verifyUri(
    String externalUri, {
    String? localFilePath,
    String? format,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_isAndroid) {
      try {
        final raw = await _channel.invokeMethod<Object?>('verifyFile', {
          'uri': externalUri,
        });
        if (raw is Map) {
          final map = Map<String, dynamic>.from(raw);
          final exists = map['exists'] == true;
          final size = (map['size'] as num?)?.toInt() ?? 0;
          final readable = map['readable'] != false;
          return ExportVerification(
            verified: exists && size > 0 && readable,
            sizeBytes: size,
            path: externalUri,
            timestamp: now,
            format: format,
            errorCode: exists ? (size > 0 ? null : 'empty') : 'missing',
          );
        }
        return ExportVerification(
          verified: false,
          sizeBytes: 0,
          path: externalUri,
          timestamp: now,
          format: format,
          errorCode: 'verify_unavailable',
        );
      } on PlatformException {
        return ExportVerification(
          verified: false,
          sizeBytes: 0,
          path: externalUri,
          timestamp: now,
          format: format,
          errorCode: 'verify_failed',
        );
      } on MissingPluginException {
        return ExportVerification(
          verified: false,
          sizeBytes: 0,
          path: externalUri,
          timestamp: now,
          format: format,
          errorCode: 'verify_unavailable',
        );
      }
    }
    try {
      final path = localFilePath ??
          (externalUri.startsWith('file:')
              ? Uri.parse(externalUri).toFilePath()
              : externalUri);
      final file = File(path);
      final exists = await file.exists();
      if (!exists) {
        return ExportVerification(
          verified: false,
          sizeBytes: 0,
          path: path,
          timestamp: now,
          format: format,
          errorCode: 'missing',
        );
      }
      final length = await file.length();
      var readable = false;
      if (length > 0) {
        final raf = await file.open();
        try {
          final first = await raf.read(1);
          readable = first.isNotEmpty;
        } finally {
          await raf.close();
        }
      }
      return ExportVerification(
        verified: length > 0 && readable,
        sizeBytes: length,
        path: path,
        timestamp: now,
        format: format,
        errorCode: length > 0 ? (readable ? null : 'unreadable') : 'empty',
      );
    } catch (_) {
      return ExportVerification(
        verified: false,
        sizeBytes: 0,
        path: localFilePath ?? externalUri,
        timestamp: now,
        format: format,
        errorCode: 'verify_failed',
      );
    }
  }

  /// Re-verifies an indexed export record and returns its live status.
  Future<ExportVerification> verifyRecord(ExportedFileEntity record) async {
    return _verifyUri(record.externalUri, format: record.format);
  }

  /// Scans every indexed export and prunes rows whose file vanished or is
  /// empty. The files themselves are never deleted by a repair scan.
  Future<ExportRepairReport> repairIndex() async {
    final records = await repository.getExportedFiles();
    var verified = 0;
    var missingRemoved = 0;
    var emptyRemoved = 0;
    for (final record in records) {
      final result = await verifyRecord(record);
      if (result.verified) {
        verified++;
        continue;
      }
      if (result.errorCode == 'empty') {
        emptyRemoved++;
      } else {
        missingRemoved++;
      }
      await repository.deleteById(record.id);
    }
    return ExportRepairReport(
      checked: records.length,
      verified: verified,
      missingRemoved: missingRemoved,
      emptyRemoved: emptyRemoved,
    );
  }

  Future<ExportVerification?> getLastVerification() async {
    return ExportVerification.fromJsonString(
      await preferences.get(lastVerificationKey),
    );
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
    try {
      if (externalUri.startsWith('file:')) {
        final file = File(Uri.parse(externalUri).toFilePath());
        if (!await file.exists()) return false;
        if (Platform.isWindows) {
          await Process.start('cmd', ['/c', 'start', '', file.path]);
          return true;
        }
        if (Platform.isMacOS) {
          await Process.start('open', [file.path]);
          return true;
        }
        if (Platform.isLinux) {
          await Process.start('xdg-open', [file.path]);
          return true;
        }
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<bool> revealExportFolder({String? externalUri}) async {
    if (_isAndroid) {
      try {
        final revealed = await _channel.invokeMethod<bool>('revealFolder', {
          'uri': ?externalUri,
        });
        return revealed ?? false;
      } on PlatformException {
        return false;
      } on MissingPluginException {
        return false;
      }
    }
    try {
      final uri = await getExportDirectoryUri();
      final Directory dir;
      if (uri != null && uri.startsWith('file:')) {
        dir = Directory(Uri.parse(uri).toFilePath());
      } else if (externalUri != null && externalUri.startsWith('file:')) {
        dir = File(Uri.parse(externalUri).toFilePath()).parent;
      } else {
        final docs = await _documentsDirectory();
        dir = Directory('${docs.path}${Platform.pathSeparator}QubitAgent');
      }
      if (!await dir.exists()) await dir.create(recursive: true);
      if (Platform.isWindows) {
        await Process.start('explorer.exe', [dir.path]);
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start('open', [dir.path]);
        return true;
      }
      if (Platform.isLinux) {
        await Process.start('xdg-open', [dir.path]);
        return true;
      }
    } catch (_) {
      return false;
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
