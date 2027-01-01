enum SourceStatus {
  queued,
  parsing,
  indexed,
  needsOcr,
  failed;

  String get wire => this == needsOcr ? 'needs_ocr' : name;

  static SourceStatus fromWire(String? value) {
    return SourceStatus.values.firstWhere(
      (s) => s.wire == value,
      orElse: () => SourceStatus.failed,
    );
  }
}

class SourceEntity {
  const SourceEntity({
    required this.id,
    required this.notebookId,
    required this.title,
    required this.mimeType,
    required this.originType,
    this.localPath,
    this.remoteUrl,
    required this.status,
    this.errorCode,
    this.pageCount,
    required this.createdAt,
  });

  final String id;
  final String notebookId;
  final String title;
  final String mimeType;
  final String originType;
  final String? localPath;
  final String? remoteUrl;
  final SourceStatus status;
  final String? errorCode;
  final int? pageCount;
  final int createdAt;
}
