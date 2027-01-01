class NotebookSummary {
  const NotebookSummary({
    required this.id,
    required this.title,
    this.description,
    required this.createdAt,
    required this.updatedAt,
    required this.isArchived,
    required this.sourceCount,
  });

  final String id;
  final String title;
  final String? description;
  final int createdAt;
  final int updatedAt;
  final bool isArchived;
  final int sourceCount;
}
