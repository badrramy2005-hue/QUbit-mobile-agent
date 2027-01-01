class NotebookSummary {
  const NotebookSummary({
    required this.id,
    required this.title,
    this.description,
    required this.createdAt,
    required this.updatedAt,
    required this.isArchived,
    required this.sourceCount,
    this.indexedSourceCount = 0,
    this.lastExportAt,
  });

  final String id;
  final String title;
  final String? description;
  final int createdAt;
  final int updatedAt;
  final bool isArchived;
  final int sourceCount;
  final int indexedSourceCount;
  final int? lastExportAt;

  bool get hasIndexedSources =>
      sourceCount > 0 && indexedSourceCount >= sourceCount;
}
