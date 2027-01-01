import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/features/studio/domain/artifact_parser.dart';
import 'package:qubit_agent/features/studio/domain/studio_models.dart';

void main() {
  group('summary', () {
    test('parses strict JSON wrapped in a code fence', () {
      const response = '''Here you go:
```json
{"title": "Cell Biology", "sections": [{"heading": "Mitochondria", "bullets": ["Produces ATP", "Has its own DNA"]}]}
```''';
      final summary = parseSummaryResponse(
        response,
        kind: SummaryArtifact.kindStudyGuide,
      );
      expect(summary.kind, SummaryArtifact.kindStudyGuide);
      expect(summary.title, 'Cell Biology');
      expect(summary.sections, hasLength(1));
      expect(summary.sections.first.bullets, [
        'Produces ATP',
        'Has its own DNA',
      ]);
    });

    test('falls back to markdown when JSON is invalid', () {
      const response = '# Photosynthesis\n## Light reactions\n- Occurs in thylakoids\n- Produces ATP\n## Calvin cycle\n1. Fixes carbon dioxide';
      final summary = parseSummaryResponse(
        response,
        kind: SummaryArtifact.kindOutline,
      );
      expect(summary.title, 'Photosynthesis');
      expect(summary.sections.map((s) => s.heading), [
        'Light reactions',
        'Calvin cycle',
      ]);
      expect(summary.sections.first.bullets, hasLength(2));
      expect(summary.sections.last.bullets, ['Fixes carbon dioxide']);
    });

    test('uses fallback title and heading for plain markdown', () {
      final summary = parseSummaryMarkdown(
        '- one point',
        kind: SummaryArtifact.kindSummary,
        fallbackTitle: 'Summary',
        fallbackSectionHeading: 'Overview',
      );
      expect(summary.title, 'Summary');
      expect(summary.sections.single.heading, 'Overview');
      expect(summary.sections.single.bullets, ['one point']);
    });

    test('rejects unparseable responses', () {
      expect(
        () => parseSummaryResponse('not json and not markdown', kind: 'summary'),
        throwsFormatException,
      );
    });
  });

  group('flashcards', () {
    test('parses JSON deck', () {
      const response =
          '{"title":"Key terms","cards":[{"front":"ATP","back":"Energy currency"}]}';
      final deck = parseFlashcardsResponse(response);
      expect(deck.title, 'Key terms');
      expect(deck.cards.single.front, 'ATP');
      expect(deck.cards.single.back, 'Energy currency');
    });

    test('falls back to markdown Q/A pairs', () {
      const response = '# Terms\nQ: DNA\nA: Genetic material\nQuestion: RNA\nAnswer: Protein synthesis';
      final deck = parseFlashcardsResponse(response);
      expect(deck.title, 'Terms');
      expect(deck.cards, hasLength(2));
      expect(deck.cards.last.front, 'RNA');
      expect(deck.cards.last.back, 'Protein synthesis');
    });

    test('rejects empty decks', () {
      expect(() => parseFlashcardsResponse('nothing here'), throwsFormatException);
    });
  });

  group('quiz', () {
    test('parses MCQ JSON', () {
      const response =
          '{"title":"Quiz 1","questions":[{"type":"mcq","question":"Powerhouse?","options":["Nucleus","Mitochondria"],"correctIndex":1,"rationale":"It makes ATP."}]}';
      final quiz = parseQuizResponse(response);
      expect(quiz.questions.single.type, QuizQuestionType.mcq);
      expect(quiz.questions.single.correctIndex, 1);
      expect(quiz.questions.single.options, ['Nucleus', 'Mitochondria']);
    });

    test('parses true/false JSON', () {
      const response =
          '{"title":"Quiz 2","questions":[{"type":"true_false","question":"DNA is double stranded.","correctBool":true,"rationale":"Watson and Crick."}]}';
      final quiz = parseQuizResponse(response);
      expect(quiz.questions.single.type, QuizQuestionType.trueFalse);
      expect(quiz.questions.single.correctBool, isTrue);
    });

    test('rejects out-of-range correctIndex', () {
      const response =
          '{"title":"Bad","questions":[{"type":"mcq","question":"Q","options":["A","B"],"correctIndex":5,"rationale":"r"}]}';
      expect(() => parseQuizResponse(response), throwsFormatException);
    });

    test('falls back to markdown MCQ', () {
      const response = '''# Cells
1. Which organelle makes ATP?
A) Nucleus
B) Mitochondria
C) Ribosome
D) Golgi
Answer: B
Rationale: Mitochondria produce ATP.''';
      final quiz = parseQuizResponse(response);
      expect(quiz.title, 'Cells');
      final q = quiz.questions.single;
      expect(q.type, QuizQuestionType.mcq);
      expect(q.question, 'Which organelle makes ATP?');
      expect(q.options, ['Nucleus', 'Mitochondria', 'Ribosome', 'Golgi']);
      expect(q.correctIndex, 1);
      expect(q.rationale, 'Mitochondria produce ATP.');
    });

    test('falls back to markdown true/false with Arabic answer', () {
      const response = '''# Check
1. الماء يغلي عند 100 درجة.
Answer: صح
Rationale: درجة الغليان القياسية.''';
      final quiz = parseQuizResponse(response);
      final q = quiz.questions.single;
      expect(q.type, QuizQuestionType.trueFalse);
      expect(q.correctBool, isTrue);
    });

    test('skips questions without rationale', () {
      const response = '''# Cells
1. Question one?
A) Yes
B) No
Answer: A''';
      expect(() => parseQuizResponse(response), throwsFormatException);
    });
  });
}
