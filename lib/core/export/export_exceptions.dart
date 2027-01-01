import '../../features/exports_vault/data/exported_files_repository.dart';

class ExportDirectoryException implements Exception {
  const ExportDirectoryException(this.code);

  final String code;

  @override
  String toString() => 'ExportDirectoryException($code)';
}

class ExportedFileResult {
  const ExportedFileResult({
    required this.record,
    required this.relativePath,
  });

  final ExportedFileEntity record;
  final String relativePath;
}
