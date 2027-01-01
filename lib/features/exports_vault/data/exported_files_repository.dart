import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/ids.dart';

class ExportedFileEntity {
  const ExportedFileEntity({
    required this.id,
    this.notebookId,
    this.artifactId,
    required this.fileName,
    required this.format,
    required this.externalUri,
    required this.sizeBytes,
    required this.createdAt,
  });

  final String id;
  final String? notebookId;
  final String? artifactId;
  final String fileName;
  final String format;
  final String externalUri;
  final int sizeBytes;
  final int createdAt;
}

class ExportedFilesRepository {
  ExportedFilesRepository(this._db);

  final AppDatabase _db;

  Stream<List<ExportedFileEntity>> watchExportedFiles() {
    return _db
        .customSelect(
          'SELECT id, notebook_id, artifact_id, file_name, format, external_uri, '
          'size_bytes, created_at FROM exported_files ORDER BY created_at DESC',
          readsFrom: {_db.exportedFiles},
        )
        .watch()
        .map((rows) => rows.map(_map).toList());
  }

  Future<List<ExportedFileEntity>> getExportedFiles() async {
    final rows = await _db
        .customSelect(
          'SELECT id, notebook_id, artifact_id, file_name, format, external_uri, '
          'size_bytes, created_at FROM exported_files ORDER BY created_at DESC',
        )
        .get();
    return rows.map(_map).toList();
  }

  ExportedFileEntity _map(QueryRow row) => ExportedFileEntity(
    id: row.read<String>('id'),
    notebookId: row.readNullable<String>('notebook_id'),
    artifactId: row.readNullable<String>('artifact_id'),
    fileName: row.read<String>('file_name'),
    format: row.read<String>('format'),
    externalUri: row.read<String>('external_uri'),
    sizeBytes: row.read<int>('size_bytes'),
    createdAt: row.read<int>('created_at'),
  );

  Future<ExportedFileEntity> record({
    String? id,
    String? notebookId,
    String? artifactId,
    required String fileName,
    required String format,
    required String externalUri,
    required int sizeBytes,
    int? createdAt,
  }) async {
    final record = ExportedFileEntity(
      id: id ?? newId(),
      notebookId: notebookId,
      artifactId: artifactId,
      fileName: fileName,
      format: format,
      externalUri: externalUri,
      sizeBytes: sizeBytes,
      createdAt: createdAt ?? DateTime.now().millisecondsSinceEpoch,
    );
    await _db
        .into(_db.exportedFiles)
        .insert(
          ExportedFilesCompanion.insert(
            id: record.id,
            notebookId: Value(record.notebookId),
            artifactId: Value(record.artifactId),
            fileName: record.fileName,
            format: record.format,
            externalUri: record.externalUri,
            sizeBytes: record.sizeBytes,
            createdAt: record.createdAt,
          ),
        );
    return record;
  }

  Future<void> deleteById(String id) async {
    await _db.customStatement('DELETE FROM exported_files WHERE id = ?', [id]);
  }
}
