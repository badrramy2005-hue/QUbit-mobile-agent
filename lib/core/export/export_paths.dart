import 'dart:math' as math;

/// Builds the export matrix path segments:
/// `QubitAgent/<NotebookSlug>/<ArtifactType>/<TitleSlug>_<YYYYMMDD>.<ext>`
String slugify(String input, {String fallback = 'untitled', int maxLength = 60}) {
  final cleaned = input
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|\u0000-\u001f]+'), '_')
      .replaceAll(RegExp(r'\s+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  if (cleaned.isEmpty) return fallback;
  return cleaned.length > maxLength
      ? cleaned.substring(0, maxLength).replaceAll(RegExp(r'_+$'), '')
      : cleaned;
}

String formatExportDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y$m$d';
}

/// Maps a studio artifact (and its payload kind) to the folder segment.
String artifactTypeFolder(String type, Map<String, dynamic>? payload) {
  if (type == 'summary') {
    final kind = payload?['kind'];
    if (kind == 'study_guide') return 'StudyGuide';
    if (kind == 'outline') return 'ConceptOutline';
    return 'Summary';
  }
  return switch (type) {
    'note' => 'Note',
    'flashcards' => 'Flashcards',
    'quiz' => 'Quiz',
    'audio' => 'AudioOverview',
    'whiteboard' => 'Whiteboard',
    'image' => 'VisualDiagram',
    _ => 'Artifacts',
  };
}

String buildArtifactExportFolder({
  required String notebookTitle,
  required String artifactType,
  required Map<String, dynamic>? payload,
}) {
  return 'QubitAgent/${slugify(notebookTitle, fallback: 'Notebook')}/'
      '${artifactTypeFolder(artifactType, payload)}';
}

String buildArtifactFileName({
  required String title,
  required String extension,
  DateTime? date,
  String suffix = '',
}) {
  final stamp = formatExportDate(date ?? DateTime.now());
  return '${slugify(title, fallback: 'artifact')}_$stamp$suffix.$extension';
}

String mimeTypeForFormat(String format, {String? fallback}) {
  return switch (format.toLowerCase()) {
    'html' || 'htm' => 'text/html',
    'md' => 'text/markdown',
    'txt' => 'text/plain',
    'pdf' => 'application/pdf',
    'json' => 'application/json',
    'csv' => 'text/csv',
    'docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'opml' => 'text/x-opml',
    'apkg' => 'application/octet-stream',
    'mp3' => 'audio/mpeg',
    'm4a' => 'audio/mp4',
    'srt' => 'application/x-subrip',
    'vtt' => 'text/vtt',
    'png' => 'image/png',
    'svg' => 'image/svg+xml',
    'mmd' => 'text/plain',
    _ => fallback ?? 'application/octet-stream',
  };
}

const Map<String, List<String>> exportMatrixFormats = {
  'note': ['md', 'txt', 'pdf'],
  'summary': ['html', 'pdf', 'md', 'docx'],
  'study_guide': ['html', 'pdf', 'md'],
  'outline': ['html', 'md', 'json', 'opml'],
  'flashcards': ['html', 'apkg', 'csv', 'json'],
  'quiz': ['html', 'pdf', 'json'],
  'audio': ['html', 'mp3', 'm4a', 'srt', 'vtt'],
  'whiteboard': ['html', 'pdf', 'png', 'json'],
  'visual': ['html', 'svg', 'png', 'mmd'],
};

String exportMatrixKey(String type, Map<String, dynamic>? payload) {
  if (type == 'summary') {
    final kind = payload?['kind'];
    if (kind == 'study_guide') return 'study_guide';
    if (kind == 'outline') return 'outline';
    return 'summary';
  }
  return type == 'image' ? 'visual' : type;
}

List<String> supportedFormatsFor(String type, Map<String, dynamic>? payload) {
  final key = exportMatrixKey(type, payload);
  return exportMatrixFormats[key] ?? const ['json'];
}

String safeFileNamePart(String title) {
  final slug = slugify(title, fallback: 'artifact');
  return slug.substring(0, math.min(slug.length, 60));
}
