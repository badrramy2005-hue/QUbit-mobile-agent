import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/database/app_database.dart';
import 'package:qubit_agent/core/export/export_exceptions.dart';
import 'package:qubit_agent/core/export/external_export_manager.dart';
import 'package:qubit_agent/features/exports_vault/data/exported_files_repository.dart';
import 'package:qubit_agent/features/settings/data/preferences_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(ExternalExportManager.channelName);
  late AppDatabase db;
  late PreferencesRepository preferences;
  late ExportedFilesRepository repository;
  late ExternalExportManager manager;
  late List<MethodCall> calls;
  Future<Object?> Function(MethodCall call)? handler;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    preferences = PreferencesRepository(db);
    repository = ExportedFilesRepository(db);
    manager = ExternalExportManager(
      repository: repository,
      preferences: preferences,
      platformOverride: TargetPlatform.android,
    );
    calls = [];
    handler = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          final current = handler;
          return current == null ? null : current(call);
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await db.close();
  });

  test('parses SAF tree document ids', () {
    expect(
      ExternalExportManager.treeDocumentId(
        'content://com.android.externalstorage.documents/tree/primary%3AQubitAgent',
      ),
      'primary:QubitAgent',
    );
    expect(
      ExternalExportManager.treeDocumentId(
        'content://com.android.externalstorage.documents/tree/primary%3AQubitAgent/document/primary%3AQubitAgent',
      ),
      'primary:QubitAgent',
    );
    expect(ExternalExportManager.treeDocumentId('not-a-tree'), isNull);
  });

  test('pickDirectory persists the Android SAF tree URI', () async {
    const treeUri =
        'content://com.android.externalstorage.documents/tree/primary%3AQubitAgent';
    handler = (call) async {
      expect(call.method, 'pickDirectory');
      return treeUri;
    };

    final picked = await manager.pickExportDirectory();

    expect(picked, treeUri);
    expect(await manager.getExportDirectoryUri(), treeUri);
    expect(calls.single.method, 'pickDirectory');
  });

  test('writeFile sends bytes through the SAF channel and records history', () async {
    const treeUri =
        'content://com.android.externalstorage.documents/tree/primary%3AQubitAgent';
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    await manager.setExportDirectoryUri(treeUri);
    handler = (call) async {
      if (call.method == 'writeFile') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        expect(args['treeUri'], treeUri);
        expect(args['relativePath'], 'Notebook/Summary');
        expect(args['fileName'], 'Title_20260101.html');
        expect(args['mimeType'], 'text/html');
        expect(args['bytes'], bytes);
        return '$treeUri/document/primary%3AQubitAgent%2FNotebook%2FSummary%2FTitle_20260101.html';
      }
      return null;
    };

    final result = await manager.writeFile(
      relativeFolder: 'Notebook/Summary',
      fileName: 'Title_20260101.html',
      bytes: bytes,
      format: 'html',
      notebookId: 'nb1',
      artifactId: 'a1',
    );

    expect(result.relativePath, 'Notebook/Summary/Title_20260101.html');
    expect(result.record.fileName, 'Title_20260101.html');
    expect(result.record.format, 'html');
    expect(result.record.sizeBytes, 4);
    expect(result.record.notebookId, 'nb1');
    expect(result.record.artifactId, 'a1');
    expect(result.record.externalUri, startsWith(treeUri));
    final stored = await repository.getExportedFiles();
    expect(stored, hasLength(1));
    expect(stored.single.id, result.record.id);
    expect(calls.map((c) => c.method), ['writeFile']);
  });

  test('writeFile requires a configured export directory', () async {
    await expectLater(
      manager.writeFile(
        relativeFolder: 'Notebook/Summary',
        fileName: 'a.html',
        bytes: Uint8List(1),
        format: 'html',
      ),
      throwsA(
        isA<ExportDirectoryException>().having(
          (e) => e.code,
          'code',
          'export_directory_not_set',
        ),
      ),
    );
  });

  test('channel failures map to export_write_failed without leaking details', () async {
    await manager.setExportDirectoryUri(
      'content://com.android.externalstorage.documents/tree/primary%3AQubitAgent',
    );
    handler = (call) async {
      throw PlatformException(code: 'io_error', message: 'secret-token');
    };

    await expectLater(
      manager.writeFile(
        relativeFolder: 'Notebook/Summary',
        fileName: 'a.html',
        bytes: Uint8List(1),
        format: 'html',
      ),
      throwsA(
        isA<ExportDirectoryException>()
            .having((e) => e.code, 'code', 'export_write_failed')
            .having((e) => e.toString(), 'message', isNot(contains('secret-token'))),
      ),
    );
  });

  test('openFile, shareFile and deleteFile delegate to SAF methods', () async {
    final uri =
        'content://com.android.externalstorage.documents/tree/x/document/y.html';
    await manager.setExportDirectoryUri(
      'content://com.android.externalstorage.documents/tree/x',
    );
    handler = (call) async {
      if (call.method == 'openFile') return true;
      if (call.method == 'shareFile') return true;
      if (call.method == 'deleteFile') return true;
      if (call.method == 'writeFile') return uri;
      return null;
    };

    final result = await manager.writeFile(
      relativeFolder: 'Notebook/Summary',
      fileName: 'a.html',
      bytes: Uint8List(2),
      format: 'html',
    );
    expect(await manager.openFile(result.record.externalUri), isTrue);
    expect(
      await manager.shareFile(result.record.externalUri, mimeType: 'text/html'),
      isTrue,
    );
    await manager.deleteRecordAndFile(result.record);

    final byMethod = {for (final call in calls) call.method: call.arguments};
    expect(byMethod['openFile'], {
      'uri': result.record.externalUri,
      'mimeType': 'text/html',
    });
    expect(byMethod['shareFile'], {
      'uri': result.record.externalUri,
      'mimeType': 'text/html',
    });
    expect(byMethod['deleteFile'], {'uri': result.record.externalUri});
    expect(await repository.getExportedFiles(), isEmpty);
  });

  test('non-Android file URI writes nested folders on disk', () async {
    final temp = Directory.systemTemp.createTempSync('qubit_saf_test_');
    addTearDown(() => temp.deleteSync(recursive: true));
    final desktop = ExternalExportManager(
      repository: repository,
      preferences: preferences,
      platformOverride: TargetPlatform.windows,
    );
    await desktop.setExportDirectoryUri(temp.uri.toString());
    final bytes = Uint8List.fromList([9, 8, 7]);

    final result = await desktop.writeFile(
      relativeFolder: 'Notebook/Summary',
      fileName: 'Title_20260101.html',
      bytes: bytes,
      format: 'html',
    );

    final file = File(
      '${temp.path}${Platform.pathSeparator}Notebook${Platform.pathSeparator}'
      'Summary${Platform.pathSeparator}Title_20260101.html',
    );
    expect(file.existsSync(), isTrue);
    expect(file.readAsBytesSync(), bytes);
    expect(result.record.externalUri, file.uri.toString());
  });
}
