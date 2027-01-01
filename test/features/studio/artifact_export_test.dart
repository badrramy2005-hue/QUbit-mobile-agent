import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/features/studio/domain/artifact_markdown.dart';
import 'package:qubit_agent/features/studio/domain/studio_models.dart';

StudioArtifact _artifact(String type, Map<String, dynamic> payload) {
  return StudioArtifact(
    id: 'a1',
    notebookId: 'n1',
    type: type,
    title: payload['title']?.toString() ?? 'Title',
    payloadJson: jsonEncode(payload),
    createdAt: 0,
  );
}

void main() {
  test('renders notes as markdown', () {
    final artifact = _artifact('note', {
      'title': 'My note',
      'content': 'Line one\nLine two',
      'pinned': true,
    });
    final markdown = artifactToMarkdown(artifact);
    expect(markdown, contains('# My note'));
    expect(markdown, contains('Line one\nLine two'));
  });

  test('renders summaries and outlines as markdown', () {
    final artifact = _artifact('summary', {
      'kind': 'outline',
      'title': 'Cells',
      'sections': [
        {
          'heading': 'Parts',
          'bullets': ['Nucleus', 'Mitochondria'],
        },
      ],
    });
    final markdown = artifactToMarkdown(artifact);
    expect(markdown, contains('# Cells'));
    expect(markdown, contains('## Parts'));
    expect(markdown, contains('- Nucleus'));
    expect(markdown, contains('- Mitochondria'));
  });

  test('renders flashcards and quizzes as markdown', () {
    final deck = _artifact('flashcards', {
      'title': 'Terms',
      'cards': [
        {'front': 'ATP', 'back': 'Energy'},
      ],
    });
    expect(artifactToMarkdown(deck), contains('**Q:** ATP'));
    expect(artifactToMarkdown(deck), contains('**A:** Energy'));

    final quiz = _artifact('quiz', {
      'title': 'Check',
      'questions': [
        {
          'type': 'mcq',
          'question': 'Choose one',
          'options': ['A', 'B'],
          'correctIndex': 1,
          'rationale': 'B is right.',
        },
        {
          'type': 'true_false',
          'question': 'Sky is blue.',
          'correctBool': true,
          'rationale': 'Rayleigh scattering.',
        },
      ],
    });
    final markdown = artifactToMarkdown(quiz);
    expect(markdown, contains('1. Choose one'));
    expect(markdown, contains('B) B'));
    expect(markdown, contains('Answer: B'));
    expect(markdown, contains('2. Sky is blue.'));
    expect(markdown, contains('Answer: True'));
  });

  test('falls back to JSON preview for unknown types', () {
    final artifact = _artifact('whiteboard', {'title': 'Board'});
    expect(artifactToMarkdown(artifact), contains('```json'));
  });
}
