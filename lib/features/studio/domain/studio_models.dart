import 'dart:convert';

class StudioArtifact {
  const StudioArtifact({
    required this.id,
    required this.notebookId,
    required this.type,
    required this.title,
    this.payloadJson,
    this.mediaPath,
    this.exportedPath,
    required this.createdAt,
  });

  final String id;
  final String notebookId;

  /// One of: note, flashcards, quiz, summary, audio, whiteboard, image.
  final String type;
  final String title;
  final String? payloadJson;
  final String? mediaPath;
  final String? exportedPath;
  final int createdAt;

  Map<String, dynamic>? get payload {
    final raw = payloadJson;
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}

class SummarySection {
  const SummarySection({required this.heading, required this.bullets});

  final String heading;
  final List<String> bullets;

  Map<String, dynamic> toJson() => {'heading': heading, 'bullets': bullets};

  factory SummarySection.fromJson(Map<String, dynamic> json) {
    final heading = json['heading'];
    final bullets = json['bullets'];
    if (heading is! String || heading.trim().isEmpty) {
      throw const FormatException('invalid_summary_section');
    }
    if (bullets is! List || bullets.any((b) => b is! String)) {
      throw const FormatException('invalid_summary_section');
    }
    final clean = bullets
        .cast<String>()
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .toList();
    if (clean.isEmpty) throw const FormatException('invalid_summary_section');
    return SummarySection(heading: heading.trim(), bullets: clean);
  }
}

class GlossaryEntry {
  const GlossaryEntry({
    required this.term,
    required this.definition,
    this.examples = const [],
    this.sourceRef,
  });

  final String term;
  final String definition;
  final List<String> examples;
  final String? sourceRef;

  Map<String, dynamic> toJson() => {
    'term': term,
    'definition': definition,
    if (examples.isNotEmpty) 'examples': examples,
    if (sourceRef != null) 'sourceRef': sourceRef,
  };

  factory GlossaryEntry.fromJson(Map<String, dynamic> json) {
    final term = json['term'];
    final definition = json['definition'];
    if (term is! String || term.trim().isEmpty ||
        definition is! String || definition.trim().isEmpty) {
      throw const FormatException('invalid_glossary_entry');
    }
    final examplesRaw = json['examples'];
    final examples = <String>[];
    if (examplesRaw is List) {
      for (final item in examplesRaw) {
        if (item is String && item.trim().isNotEmpty) {
          examples.add(item.trim());
        }
      }
    }
    final sourceRef = json['sourceRef'];
    return GlossaryEntry(
      term: term.trim(),
      definition: definition.trim(),
      examples: examples,
      sourceRef: sourceRef is String && sourceRef.trim().isNotEmpty
          ? sourceRef.trim()
          : null,
    );
  }
}

/// Used for Summary, Study Guide and Concept Outline (distinguished by [kind]).
class SummaryArtifact {
  const SummaryArtifact({
    required this.kind,
    required this.title,
    required this.sections,
    this.glossary = const [],
  });

  static const String kindSummary = 'summary';
  static const String kindStudyGuide = 'study_guide';
  static const String kindOutline = 'outline';

  final String kind;
  final String title;
  final List<SummarySection> sections;
  final List<GlossaryEntry> glossary;

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'title': title,
    'sections': sections.map((s) => s.toJson()).toList(),
    if (glossary.isNotEmpty)
      'glossary': glossary.map((g) => g.toJson()).toList(),
  };

  factory SummaryArtifact.fromJson(
    Map<String, dynamic> json, {
    String? defaultKind,
  }) {
    final title = json['title'];
    final sections = json['sections'];
    final kind = json['kind'];
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException('invalid_summary_title');
    }
    if (sections is! List || sections.isEmpty) {
      throw const FormatException('invalid_summary_sections');
    }
    final parsed = <SummarySection>[];
    for (final raw in sections) {
      if (raw is! Map) throw const FormatException('invalid_summary_section');
      parsed.add(SummarySection.fromJson(Map<String, dynamic>.from(raw)));
    }
    final glossary = <GlossaryEntry>[];
    final rawGlossary = json['glossary'];
    if (rawGlossary is List) {
      for (final raw in rawGlossary) {
        if (raw is! Map) continue;
        try {
          glossary.add(
            GlossaryEntry.fromJson(Map<String, dynamic>.from(raw)),
          );
        } on FormatException {
          // Ignore malformed glossary entries; sections remain usable.
        }
      }
    }
    return SummaryArtifact(
      kind: kind is String && kind.isNotEmpty
          ? kind
          : (defaultKind ?? kindSummary),
      title: title.trim(),
      sections: parsed,
      glossary: glossary,
    );
  }
}

class Flashcard {
  const Flashcard({required this.front, required this.back});

  final String front;
  final String back;

  Map<String, dynamic> toJson() => {'front': front, 'back': back};

  factory Flashcard.fromJson(Map<String, dynamic> json) {
    final front = json['front'];
    final back = json['back'];
    if (front is! String ||
        front.trim().isEmpty ||
        back is! String ||
        back.trim().isEmpty) {
      throw const FormatException('invalid_flashcard');
    }
    return Flashcard(front: front.trim(), back: back.trim());
  }
}

class FlashcardDeck {
  const FlashcardDeck({required this.title, required this.cards});

  final String title;
  final List<Flashcard> cards;

  Map<String, dynamic> toJson() => {
    'title': title,
    'cards': cards.map((c) => c.toJson()).toList(),
  };

  factory FlashcardDeck.fromJson(Map<String, dynamic> json) {
    final title = json['title'];
    final cards = json['cards'];
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException('invalid_flashcards_title');
    }
    if (cards is! List || cards.isEmpty) {
      throw const FormatException('invalid_flashcards');
    }
    final parsed = <Flashcard>[];
    for (final raw in cards) {
      if (raw is! Map) throw const FormatException('invalid_flashcard');
      parsed.add(Flashcard.fromJson(Map<String, dynamic>.from(raw)));
    }
    return FlashcardDeck(title: title.trim(), cards: parsed);
  }
}

enum QuizQuestionType { mcq, trueFalse }

class QuizQuestion {
  const QuizQuestion({
    required this.type,
    required this.question,
    this.options = const [],
    this.correctIndex,
    this.correctBool,
    required this.rationale,
  });

  final QuizQuestionType type;
  final String question;
  final List<String> options;
  final int? correctIndex;
  final bool? correctBool;
  final String rationale;

  Map<String, dynamic> toJson() => {
    'type': type == QuizQuestionType.mcq ? 'mcq' : 'true_false',
    'question': question,
    if (type == QuizQuestionType.mcq) 'options': options,
    if (type == QuizQuestionType.mcq) 'correctIndex': correctIndex,
    if (type == QuizQuestionType.trueFalse) 'correctBool': correctBool,
    'rationale': rationale,
  };

  factory QuizQuestion.fromJson(Map<String, dynamic> json) {
    final typeRaw = json['type'];
    final question = json['question'];
    final rationale = json['rationale'];
    if (question is! String || question.trim().isEmpty) {
      throw const FormatException('invalid_quiz_question');
    }
    if (rationale is! String || rationale.trim().isEmpty) {
      throw const FormatException('invalid_quiz_rationale');
    }
    switch (typeRaw) {
      case 'mcq':
        final options = json['options'];
        final correctIndex = json['correctIndex'];
        if (options is! List ||
            options.length < 2 ||
            options.any((o) => o is! String || o.trim().isEmpty)) {
          throw const FormatException('invalid_quiz_options');
        }
        if (correctIndex is! int ||
            correctIndex < 0 ||
            correctIndex >= options.length) {
          throw const FormatException('invalid_quiz_answer');
        }
        return QuizQuestion(
          type: QuizQuestionType.mcq,
          question: question.trim(),
          options: options.cast<String>().map((o) => o.trim()).toList(),
          correctIndex: correctIndex,
          rationale: rationale.trim(),
        );
      case 'true_false':
        final correctBool = json['correctBool'];
        if (correctBool is! bool) {
          throw const FormatException('invalid_quiz_answer');
        }
        return QuizQuestion(
          type: QuizQuestionType.trueFalse,
          question: question.trim(),
          correctBool: correctBool,
          rationale: rationale.trim(),
        );
      default:
        throw const FormatException('invalid_quiz_type');
    }
  }
}

class QuizArtifact {
  const QuizArtifact({required this.title, required this.questions});

  final String title;
  final List<QuizQuestion> questions;

  Map<String, dynamic> toJson() => {
    'title': title,
    'questions': questions.map((q) => q.toJson()).toList(),
  };

  factory QuizArtifact.fromJson(Map<String, dynamic> json) {
    final title = json['title'];
    final questions = json['questions'];
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException('invalid_quiz_title');
    }
    if (questions is! List || questions.isEmpty) {
      throw const FormatException('invalid_quiz_questions');
    }
    final parsed = <QuizQuestion>[];
    for (final raw in questions) {
      if (raw is! Map) throw const FormatException('invalid_quiz_question');
      parsed.add(QuizQuestion.fromJson(Map<String, dynamic>.from(raw)));
    }
    return QuizArtifact(title: title.trim(), questions: parsed);
  }
}

class NoteArtifact {
  const NoteArtifact({
    required this.title,
    required this.content,
    required this.pinned,
  });

  final String title;
  final String content;
  final bool pinned;

  Map<String, dynamic> toJson() => {
    'title': title,
    'content': content,
    'pinned': pinned,
  };

  factory NoteArtifact.fromJson(Map<String, dynamic> json) {
    final content = json['content'];
    return NoteArtifact(
      title: json['title'] is String ? json['title'] as String : '',
      content: content is String ? content : '',
      pinned: json['pinned'] == true,
    );
  }
}
