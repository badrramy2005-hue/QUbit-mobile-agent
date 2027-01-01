import 'dart:convert';

import 'studio_models.dart';

/// Extracts the outermost JSON object from a model response, tolerating code
/// fences or prose before/after the object.
String? extractJsonObject(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  var candidate = trimmed;
  final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(trimmed);
  if (fence != null && fence.group(1) != null) {
    candidate = fence.group(1)!.trim();
  } else {
    final start = candidate.indexOf('{');
    final end = candidate.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    candidate = candidate.substring(start, end + 1);
  }
  return candidate;
}

Map<String, dynamic>? _decodeObject(String raw) {
  final jsonText = extractJsonObject(raw);
  if (jsonText == null) return null;
  try {
    final decoded = jsonDecode(jsonText);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } on FormatException {
    return null;
  }
  return null;
}

T _reject<T>(String reason) => throw FormatException(reason);

// ---------------------------------------------------------------------------
// Strict JSON parsing with deterministic markdown fallback
// ---------------------------------------------------------------------------

SummaryArtifact parseSummaryResponse(
  String response, {
  required String kind,
  String fallbackTitle = 'Summary',
  String fallbackSectionHeading = 'Overview',
}) {
  final map = _decodeObject(response);
  if (map != null) {
    try {
      return SummaryArtifact.fromJson({...map, 'kind': kind});
    } on FormatException {
      // Fall through to deterministic markdown parser.
    }
  }
  return parseSummaryMarkdown(
    response,
    kind: kind,
    fallbackTitle: fallbackTitle,
    fallbackSectionHeading: fallbackSectionHeading,
  );
}

SummaryArtifact parseSummaryMarkdown(
  String text, {
  required String kind,
  String fallbackTitle = 'Summary',
  String fallbackSectionHeading = 'Overview',
}) {
  var title = '';
  final sections = <SummarySection>[];
  String? currentHeading;
  final currentBullets = <String>[];
  var sawMarkdownStructure = false;

  void flush() {
    if (currentHeading != null && currentBullets.isNotEmpty) {
      sections.add(
        SummarySection(
          heading: currentHeading!,
          bullets: List<String>.from(currentBullets),
        ),
      );
    }
    currentBullets.clear();
    currentHeading = null;
  }

  for (final rawLine in text.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final heading = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(line);
    if (heading != null) {
      final level = heading.group(1)!.length;
      final textValue = heading.group(2)!.replaceAll('**', '').trim();
      if (level == 1 && title.isEmpty) {
        title = textValue;
        continue;
      }
      flush();
      currentHeading = textValue;
      sawMarkdownStructure = true;
      continue;
    }
    final bullet = RegExp(r'^[-*•]\s+(.+)$').firstMatch(line) ??
        RegExp(r'^\d+[.)]\s+(.+)$').firstMatch(line);
    final content = bullet?.group(1)?.trim();
    if (content != null && content.isNotEmpty) {
      currentHeading ??= fallbackSectionHeading;
      currentBullets.add(content);
      sawMarkdownStructure = true;
      continue;
    }
    // Plain paragraph text becomes a bullet under the current section.
    currentHeading ??= fallbackSectionHeading;
    currentBullets.add(line.replaceAll('**', '').trim());
  }
  flush();

  if (sections.isEmpty || !sawMarkdownStructure) {
    return _reject('invalid_summary');
  }
  return SummaryArtifact(
    kind: kind,
    title: title.isEmpty ? fallbackTitle : title,
    sections: sections,
  );
}

FlashcardDeck parseFlashcardsResponse(
  String response, {
  String fallbackTitle = 'Flashcards',
}) {
  final map = _decodeObject(response);
  if (map != null) {
    try {
      return FlashcardDeck.fromJson(map);
    } on FormatException {
      // Fall back to markdown.
    }
  }
  return parseFlashcardsMarkdown(response, fallbackTitle: fallbackTitle);
}

FlashcardDeck parseFlashcardsMarkdown(
  String text, {
  String fallbackTitle = 'Flashcards',
}) {
  var title = '';
  final cards = <Flashcard>[];
  String? front;
  final frontPattern = RegExp(
    r'^(?:Q|Question|Front)\s*[:：]\s*(.+)$',
    caseSensitive: false,
  );
  final backPattern = RegExp(
    r'^(?:A|Answer|Back)\s*[:：]\s*(.+)$',
    caseSensitive: false,
  );
  for (final rawLine in text.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('# ')) {
      title = line.substring(2).trim();
      continue;
    }
    final frontMatch = frontPattern.firstMatch(line);
    if (frontMatch != null) {
      front = frontMatch.group(1)!.trim();
      continue;
    }
    final backMatch = backPattern.firstMatch(line);
    if (backMatch != null) {
      final back = backMatch.group(1)!.trim();
      if (front != null && front.isNotEmpty && back.isNotEmpty) {
        cards.add(Flashcard(front: front, back: back));
      }
      front = null;
    }
  }
  if (cards.isEmpty) return _reject('invalid_flashcards');
  return FlashcardDeck(
    title: title.isEmpty ? fallbackTitle : title,
    cards: cards,
  );
}

QuizArtifact parseQuizResponse(
  String response, {
  String fallbackTitle = 'Quiz',
}) {
  final map = _decodeObject(response);
  if (map != null) {
    try {
      return QuizArtifact.fromJson(map);
    } on FormatException {
      // Fall back to markdown.
    }
  }
  return parseQuizMarkdown(response, fallbackTitle: fallbackTitle);
}

QuizArtifact parseQuizMarkdown(
  String text, {
  String fallbackTitle = 'Quiz',
}) {
  var title = '';
  final blocks = <List<String>>[];
  final questionStart = RegExp(r'^(\d+)[.)]\s+(.*)$');
  for (final rawLine in text.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('# ')) {
      title = line.substring(2).trim();
      continue;
    }
    final qMatch = questionStart.firstMatch(line);
    if (qMatch != null) {
      blocks.add([qMatch.group(2)!.trim()]);
    } else if (blocks.isNotEmpty) {
      blocks.last.add(line);
    }
  }

  final questions = <QuizQuestion>[];
  final optionPattern = RegExp(r'^([A-Da-d])[).:]\s+(.+)$');
  final answerPattern = RegExp(
    r'^(?:Answer|Correct Answer)\s*[:：]\s*(.+)$',
    caseSensitive: false,
  );
  final rationalePattern = RegExp(
    r'^(?:Rationale|Explanation)\s*[:：]\s*(.+)$',
    caseSensitive: false,
  );

  for (final block in blocks) {
    final questionText = block.first;
    final options = <String>[];
    String? answerRaw;
    final rationaleParts = <String>[];
    var inRationale = false;
    for (final line in block.skip(1)) {
      final option = optionPattern.firstMatch(line);
      if (option != null && answerRaw == null) {
        options.add(option.group(2)!.trim());
        continue;
      }
      final answer = answerPattern.firstMatch(line);
      if (answer != null) {
        answerRaw = answer.group(1)!.trim();
        inRationale = false;
        continue;
      }
      final rationale = rationalePattern.firstMatch(line);
      if (rationale != null) {
        rationaleParts.add(rationale.group(1)!.trim());
        inRationale = true;
        continue;
      }
      if (inRationale && rationaleParts.isNotEmpty) {
        rationaleParts.add(line);
      }
    }
    if (answerRaw == null) continue;
    final rationale = rationaleParts.join(' ').trim();
    if (rationale.isEmpty) continue;

    if (options.isNotEmpty) {
      final idx = _resolveMcqAnswer(answerRaw, options);
      if (idx == null) continue;
      questions.add(
        QuizQuestion(
          type: QuizQuestionType.mcq,
          question: questionText,
          options: options,
          correctIndex: idx,
          rationale: rationale,
        ),
      );
    } else {
      final boolAnswer = _resolveBool(answerRaw);
      if (boolAnswer == null) continue;
      questions.add(
        QuizQuestion(
          type: QuizQuestionType.trueFalse,
          question: questionText,
          correctBool: boolAnswer,
          rationale: rationale,
        ),
      );
    }
  }
  if (questions.isEmpty) return _reject('invalid_quiz');
  return QuizArtifact(
    title: title.isEmpty ? fallbackTitle : title,
    questions: questions,
  );
}

int? _resolveMcqAnswer(String raw, List<String> options) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  // Letter choice (A, B, C, D) or "A) text".
  final firstChar = trimmed[0].toUpperCase();
  if (firstChar.codeUnitAt(0) >= 65 && firstChar.codeUnitAt(0) <= 90 &&
      options.length > firstChar.codeUnitAt(0) - 65) {
    final letterIndex = firstChar.codeUnitAt(0) - 65;
    if (trimmed.length == 1 ||
        RegExp(r'^[A-Za-z][).:]\s*').hasMatch(trimmed)) {
      return letterIndex;
    }
  }
  final numeric = int.tryParse(trimmed);
  if (numeric != null && numeric >= 1 && numeric <= options.length) {
    return numeric - 1;
  }
  for (var i = 0; i < options.length; i++) {
    if (options[i].toLowerCase() == trimmed.toLowerCase()) return i;
  }
  return null;
}

bool? _resolveBool(String raw) {
  final normalized = raw.trim().toLowerCase();
  if (normalized == 'true' ||
      normalized == 'صح' ||
      normalized == 'صحيح' ||
      normalized.startsWith('true')) {
    return true;
  }
  if (normalized == 'false' ||
      normalized == 'خطأ' ||
      normalized == 'خطا' ||
      normalized.startsWith('false')) {
    return false;
  }
  return null;
}
