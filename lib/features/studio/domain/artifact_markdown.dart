import 'dart:convert';

import 'studio_models.dart';

String _payloadToJsonPreview(StudioArtifact artifact) {
  final raw = artifact.payloadJson;
  if (raw == null || raw.isEmpty) return '';
  try {
    return const JsonEncoder.withIndent('  ').convert(jsonDecode(raw));
  } on FormatException {
    return raw;
  }
}

String artifactToMarkdown(StudioArtifact artifact) {
  final payload = artifact.payload;
  switch (artifact.type) {
    case 'note':
      final note = NoteArtifact.fromJson({
        'title': artifact.title,
        ...?payload,
      });
      final buffer = StringBuffer()
        ..writeln('# ${note.title.isEmpty ? artifact.title : note.title}')
        ..writeln()
        ..writeln(note.content);
      return buffer.toString().trimRight();
    case 'summary':
      if (payload != null) {
        try {
          final summary = SummaryArtifact.fromJson(
            payload,
            defaultKind: SummaryArtifact.kindSummary,
          );
          final buffer = StringBuffer()
            ..writeln('# ${summary.title}')
            ..writeln();
          for (final section in summary.sections) {
            buffer
              ..writeln('## ${section.heading}')
              ..writeln();
            for (final bullet in section.bullets) {
              buffer.writeln('- $bullet');
            }
            buffer.writeln();
          }
          return buffer.toString().trimRight();
        } on FormatException {
          // Fall back to raw payload.
        }
      }
    case 'flashcards':
      if (payload != null) {
        try {
          final deck = FlashcardDeck.fromJson(payload);
          final buffer = StringBuffer()
            ..writeln('# ${deck.title}')
            ..writeln();
          for (var i = 0; i < deck.cards.length; i++) {
            final card = deck.cards[i];
            buffer
              ..writeln('## Card ${i + 1}')
              ..writeln('**Q:** ${card.front}')
              ..writeln()
              ..writeln('**A:** ${card.back}')
              ..writeln();
          }
          return buffer.toString().trimRight();
        } on FormatException {
          // Fall back to raw payload.
        }
      }
    case 'quiz':
      if (payload != null) {
        try {
          final quiz = QuizArtifact.fromJson(payload);
          final buffer = StringBuffer()
            ..writeln('# ${quiz.title}')
            ..writeln();
          for (var i = 0; i < quiz.questions.length; i++) {
            final q = quiz.questions[i];
            buffer.writeln('${i + 1}. ${q.question}');
            if (q.type == QuizQuestionType.mcq) {
              const labels = ['A', 'B', 'C', 'D', 'E', 'F'];
              for (var j = 0; j < q.options.length; j++) {
                final label = j < labels.length ? labels[j] : '${j + 1}';
                buffer.writeln('$label) ${q.options[j]}');
              }
              final idx = q.correctIndex ?? 0;
              final label = idx < labels.length ? labels[idx] : '${idx + 1}';
              buffer.writeln('Answer: $label');
            } else {
              buffer.writeln('Answer: ${q.correctBool == true ? 'True' : 'False'}');
            }
            buffer
              ..writeln('Rationale: ${q.rationale}')
              ..writeln();
          }
          return buffer.toString().trimRight();
        } on FormatException {
          // Fall back to raw payload.
        }
      }
  }
  final preview = _payloadToJsonPreview(artifact);
  final buffer = StringBuffer()..writeln('# ${artifact.title}');
  if (preview.isNotEmpty) {
    buffer
      ..writeln()
      ..writeln('```json')
      ..writeln(preview)
      ..writeln('```');
  }
  return buffer.toString().trimRight();
}
