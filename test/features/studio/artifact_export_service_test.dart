import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/database/app_database.dart';
import 'package:qubit_agent/core/export/export_exceptions.dart';
import 'package:qubit_agent/core/export/external_export_manager.dart';
import 'package:qubit_agent/core/network/api_client.dart';
import 'package:qubit_agent/core/security/secure_vault.dart';
import 'package:qubit_agent/features/audio_overview/application/audio_export_service.dart';
import 'package:qubit_agent/features/audio_overview/domain/audio_script.dart';
import 'package:qubit_agent/features/byok/data/byok_repository.dart';
import 'package:qubit_agent/features/exports_vault/data/exported_files_repository.dart';
import 'package:qubit_agent/features/settings/data/preferences_repository.dart';
import 'package:qubit_agent/features/studio/application/artifact_export_service.dart';
import 'package:qubit_agent/features/studio/data/studio_repository.dart';
import 'package:qubit_agent/features/studio/domain/studio_models.dart';

class _MemoryVault extends SecureVault {
  final Map<String, String> _values = {};

  @override
  Future<void> saveApiKey(String profileId, String apiKey) async {
    _values[profileId] = apiKey;
  }

  @override
  Future<String?> readApiKey(String profileId) async => _values[profileId];

  @override
  Future<void> deleteApiKey(String profileId) async {
    _values.remove(profileId);
  }
}

class _FakeAudioExport extends AudioExportService {
  _FakeAudioExport({
    required super.byok,
    required super.api,
    this.bytes,
  });

  final Uint8List? bytes;

  @override
  Future<Uint8List?> synthesizeMp3(AudioScript script) async => bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late Directory tempDir;
  late PreferencesRepository preferences;
  late ExportedFilesRepository exportedFiles;
  late ExternalExportManager manager;
  late StudioRepository studio;
  late ArtifactExportService service;
  late _FakeAudioExport audioExport;
  final mp3Bytes = Uint8List.fromList([0x49, 0x44, 0x33, 4, 0, 0, 0, 0, 0, 0, 0xFF, 0xFB, 1, 2, 3]);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tempDir = Directory.systemTemp.createTempSync('qubit_export_test_');
    preferences = PreferencesRepository(db);
    exportedFiles = ExportedFilesRepository(db);
    manager = ExternalExportManager(
      repository: exportedFiles,
      preferences: preferences,
      platformOverride: TargetPlatform.windows,
    );
    await preferences.set(
      ExternalExportManager.exportDirectoryKey,
      Uri.directory(tempDir.path).toString(),
    );
    studio = StudioRepository(db);
    await db.customStatement(
      "INSERT INTO notebooks (id, title, created_at, updated_at, is_archived) "
      "VALUES ('nb1', 'Notebook', 0, 0, 0)",
    );
    audioExport = _FakeAudioExport(
      byok: ByokRepository(db, _MemoryVault()),
      api: ByokApiClient(),
      bytes: mp3Bytes,
    );
    service = ArtifactExportService(
      manager: manager,
      studio: studio,
      audioExport: audioExport,
      tempDirProvider: () async => tempDir,
    );
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<StudioArtifact> insert(
    String type,
    String title,
    Map<String, dynamic> payload,
  ) {
    return studio.insertArtifact(
      notebookId: 'nb1',
      type: type,
      title: title,
      payloadJson: jsonEncode(payload),
    );
  }

  Future<String> exportAndRead(
    StudioArtifact artifact,
    String format, {
    String languageCode = 'ar',
  }) async {
    final result = await service.export(
      artifact: artifact,
      notebookTitle: 'Notebook',
      format: format,
      languageCode: languageCode,
    );
    final file = File(
      '${tempDir.path}${Platform.pathSeparator}'
      '${result.relativePath.replaceAll('/', Platform.pathSeparator)}',
    );
    expect(file.existsSync(), isTrue, reason: result.relativePath);
    return utf8.decode(await file.readAsBytes());
  }

  test('exports a verified non-empty external file for every Studio action', () async {
    final samples = <(String, String, Map<String, dynamic>)>[
      (
        'note',
        'My note',
        {'title': 'My note', 'content': 'Cell notes', 'pinned': true},
      ),
      (
        'summary',
        'Summary',
        {
          'kind': 'summary',
          'title': 'Summary',
          'sections': [
            {'heading': 'Intro', 'bullets': ['Cells have mitochondria.']},
          ],
        },
      ),
      (
        'summary',
        'Study guide',
        {
          'kind': 'study_guide',
          'title': 'Study guide',
          'sections': [
            {'heading': 'Key idea', 'bullets': ['Energy conversion.']},
          ],
        },
      ),
      (
        'summary',
        'Concept outline',
        {
          'kind': 'outline',
          'title': 'Concept outline',
          'sections': [
            {'heading': 'Part A', 'bullets': ['ATP']},
          ],
        },
      ),
      (
        'flashcards',
        'Cards',
        {
          'title': 'Cards',
          'cards': [
            {'front': 'Q', 'back': 'A'},
          ],
        },
      ),
      (
        'quiz',
        'MCQ quiz',
        {
          'title': 'MCQ quiz',
          'questions': [
            {
              'type': 'mcq',
              'question': 'Which organelle?',
              'options': ['Nucleus', 'Mitochondria'],
              'correctIndex': 1,
              'rationale': 'Energy.',
            },
          ],
        },
      ),
      (
        'quiz',
        'True false quiz',
        {
          'title': 'True false quiz',
          'questions': [
            {
              'type': 'true_false',
              'question': 'Cells have DNA.',
              'correctBool': true,
              'rationale': 'Yes.',
            },
          ],
        },
      ),
      (
        'audio',
        'Audio monologue',
        {
          'title': 'Audio monologue',
          'mode': 'monologue',
          'segments': [
            {'speaker': 'Narrator', 'text': 'Hello learners.'},
          ],
        },
      ),
      (
        'audio',
        'Audio dialogue',
        {
          'title': 'Audio dialogue',
          'mode': 'dialogue',
          'segments': [
            {'speaker': 'Host', 'text': 'Question?'},
            {'speaker': 'Guest', 'text': 'Answer.'},
          ],
        },
      ),
      (
        'whiteboard',
        'Timeline',
        {
          'title': 'Timeline',
          'steps': [
            {
              'title': 'Step 1',
              'primitives': [
                {
                  'type': 'node',
                  'x': 10,
                  'y': 10,
                  'w': 100,
                  'h': 50,
                  'label': 'A',
                },
              ],
            },
          ],
        },
      ),
      (
        'image',
        'Diagram',
        {
          'mode': 'mermaid',
          'prompt': 'Cell',
          'mermaid': 'flowchart TD\n  A[Cell] --> B[Energy]',
          'citations': ['Cells.pdf (p. 1)'],
        },
      ),
    ];

    for (final sample in samples) {
      final artifact = await insert(sample.$1, sample.$2, sample.$3);
      final result = await service.exportDefault(
        artifact: artifact,
        notebookTitle: 'Biology',
        languageCode: 'en',
      );
      final file = File(
        '${tempDir.path}${Platform.pathSeparator}'
        '${result.relativePath.replaceAll('/', Platform.pathSeparator)}',
      );
      expect(file.existsSync(), isTrue, reason: result.relativePath);
      expect(await file.length(), greaterThan(0), reason: sample.$2);
      expect(result.record.sizeBytes, greaterThan(0), reason: sample.$2);
      expect(result.record.artifactId, artifact.id);
      expect(result.record.notebookId, 'nb1');
      expect(
        result.relativePath,
        contains('QubitAgent/Biology'),
        reason: sample.$2,
      );
    }

    final indexed = await exportedFiles.getExportedFiles();
    expect(indexed, hasLength(samples.length));
    expect(indexed.every((e) => e.sizeBytes > 0), isTrue);
    expect(
      indexed.map((e) => e.format).toSet(),
      containsAll(<String>['md', 'html']),
    );
    for (final record in indexed) {
      final verification = await manager.verifyRecord(record);
      expect(verification.verified, isTrue, reason: record.fileName);
      expect(verification.sizeBytes, greaterThan(0), reason: record.fileName);
    }
  });

  test('formatsFor keeps the primary export format first', () {
    StudioArtifact artifact(String type, [Map<String, dynamic>? payload]) {
      return StudioArtifact(
        id: 'a',
        notebookId: 'nb1',
        type: type,
        title: 't',
        payloadJson: payload == null ? null : jsonEncode(payload),
        createdAt: 0,
      );
    }

    expect(service.formatsFor(artifact('note')).first, 'md');
    expect(
      service.formatsFor(artifact('summary', {'kind': 'summary'})).first,
      'html',
    );
    expect(
      service.formatsFor(artifact('summary', {'kind': 'study_guide'})).first,
      'html',
    );
    expect(
      service.formatsFor(artifact('summary', {'kind': 'outline'})).first,
      'html',
    );
    expect(service.formatsFor(artifact('flashcards')).first, 'html');
    expect(service.formatsFor(artifact('quiz')).first, 'html');
    expect(service.formatsFor(artifact('audio')).first, 'html');
    expect(service.formatsFor(artifact('whiteboard')).first, 'html');
    expect(service.formatsFor(artifact('image')).first, 'html');
    expect(
      service.formatsFor(artifact('audio')),
      ['html', 'mp3', 'srt', 'vtt'],
    );
  });

  test('exports UTF-8 self-contained Arabic HTML for all HTML artifacts', () async {
    final summary = await insert('summary', 'ملخص الخلايا', {
      'kind': 'study_guide',
      'title': 'ملخص الخلايا',
      'sections': [
        {
          'heading': 'المقدمة',
          'bullets': ['الخلايا تحتوي على ميتوكوندريا.'],
        },
      ],
      'glossary': [
        {
          'term': 'الميتوكوندريا',
          'definition': 'مصنع الطاقة في الخلية.',
          'examples': ['تنتج الطاقة من الغذاء.'],
          'sourceRef': 'Cells.pdf (p. 1)',
        },
      ],
    });
    final studyGuide = await exportAndRead(summary, 'html');
    expect(studyGuide, contains('ملخص الخلايا'));
    expect(studyGuide, contains('dir="rtl"'));
    expect(studyGuide, contains('<details class="sec glass"'));
    expect(studyGuide, contains('id="drawer"'));
    expect(studyGuide, contains('مصنع الطاقة في الخلية.'));
    expect(studyGuide, contains('Cells.pdf (p. 1)'));
    expect(studyGuide, contains('id="search"'));
    expect(studyGuide, contains('localStorage'));

    final outline = await insert('summary', 'مخطط المفاهيم', {
      'kind': 'outline',
      'title': 'مخطط المفاهيم',
      'sections': [
        {
          'heading': 'الفرع الأول',
          'bullets': ['عنصر أول', 'عنصر ثاني'],
        },
      ],
    });
    final outlineHtml = await exportAndRead(outline, 'html');
    expect(outlineHtml, contains('مخطط المفاهيم'));
    expect(outlineHtml, contains('id="filter"'));
    expect(outlineHtml, contains('expand-all'));
    expect(outlineHtml, contains('collapse-all'));

    final deck = await insert('flashcards', 'البطاقات', {
      'title': 'البطاقات',
      'cards': [
        {'front': 'ATP', 'back': 'الطاقة'},
      ],
    });
    final deckHtml = await exportAndRead(deck, 'html');
    expect(deckHtml, contains('flip-card'));
    expect(deckHtml, contains('know-count'));
    expect(deckHtml, contains('review-count'));
    expect(deckHtml, contains('keydown'));

    final quiz = await insert('quiz', 'اختبار', {
      'title': 'اختبار',
      'questions': [
        {
          'type': 'mcq',
          'question': 'ما هو مصنع الطاقة؟',
          'options': ['النواة', 'الميتوكوندريا'],
          'correctIndex': 1,
          'rationale': 'الميتوكوندريا تنتج الطاقة.',
        },
        {
          'type': 'true_false',
          'question': 'الخلايا تحتوي على ميتوكوندريا.',
          'correctBool': true,
          'rationale': 'هذا صحيح.',
        },
      ],
    });
    final quizHtml = await exportAndRead(quiz, 'html');
    expect(quizHtml, contains('retry-missed'));
    expect(quizHtml, contains('id="score-text"'));
    expect(quizHtml, contains('الميتوكوندريا تنتج الطاقة.'));
    expect(quizHtml, contains('data-export-type="quiz"'));

    final audio = await insert('audio', 'ملخص صوتي', {
      'title': 'ملخص صوتي',
      'mode': 'monologue',
      'segments': [
        {'speaker': 'Narrator', 'text': 'مرحبا بالطلاب.'},
      ],
    });
    final audioHtml = await exportAndRead(audio, 'html');
    expect(audioHtml, contains('data:audio/mpeg;base64,'));
    expect(audioHtml, contains('tts-play'));
    expect(audioHtml, contains('مرحبا بالطلاب.'));
    expect(audioHtml, contains('seg-time'));

    final whiteboard = await insert('whiteboard', 'السبورة', {
      'title': 'السبورة',
      'width': 1000,
      'height': 600,
      'steps': [
        {
          'title': 'الخطوة الأولى',
          'narration': 'شرح',
          'primitives': [
            {
              'type': 'node',
              'x': 10,
              'y': 10,
              'w': 120,
              'h': 60,
              'label': 'خلية',
            },
          ],
        },
      ],
    });
    final wbHtml = await exportAndRead(whiteboard, 'html');
    expect(wbHtml, contains('wb-svg'));
    expect(wbHtml, contains('id="scrubber"'));
    expect(wbHtml, contains('id="prev"'));
    expect(wbHtml, contains('id="play"'));
    expect(wbHtml, contains('id="next"'));
    expect(wbHtml, isNot(contains('مرحبا')));
    expect(wbHtml, contains('خلية'));

    final visual = await insert('image', 'المخطط البصري', {
      'mode': 'mermaid',
      'prompt': 'اشرح الخلية',
      'mermaid': 'flowchart TD\n  A[خلية] --> B[ميتوكوندريا]',
      'nodeDetails': {
        'A': {
          'definition': 'وحدة بناء الكائن الحي.',
          'examples': ['خلية نباتية'],
          'citation': 'Cells.pdf (p. 1)',
        },
      },
      'citations': ['Cells.pdf (p. 1)'],
    });
    final visualHtml = await exportAndRead(visual, 'html');
    expect(visualHtml, contains('وحدة بناء الكائن الحي.'));
    expect(visualHtml, contains('خلية نباتية'));
    expect(visualHtml, contains('Cells.pdf (p. 1)'));
    expect(visualHtml, contains('vis-node'));
    expect(visualHtml, contains('id="drawer"'));

    for (final html in [
      studyGuide,
      outlineHtml,
      deckHtml,
      quizHtml,
      audioHtml,
      wbHtml,
      visualHtml,
    ]) {
      expect(html, startsWith('<!DOCTYPE html>'));
      expect(html, contains('<style>'));
      expect(html, contains('<script>'));
      expect(html, isNot(contains('<script src=')));
      expect(html, isNot(contains('<link rel="stylesheet"')));
      expect(html, isNot(contains('@import')));
      expect(html, isNot(contains('url(http')));
      expect(html, isNot(contains('cdn.')));
    }
  });

  test('exports note text formats and audio subtitle/audio files', () async {
    final note = await insert('note', 'ملاحظة عربية', {
      'title': 'ملاحظة عربية',
      'content': 'محتوى الملاحظة',
      'pinned': false,
    });
    final md = await exportAndRead(note, 'md');
    final txt = await exportAndRead(note, 'txt');
    expect(md, contains('# ملاحظة عربية'));
    expect(txt, contains('محتوى الملاحظة'));
    final stored = await studio.getArtifact(note.id);
    expect(stored?.exportedPath, isNotNull);

    final audio = await insert('audio', 'صوت', {
      'title': 'صوت',
      'mode': 'dialogue',
      'segments': [
        {'speaker': 'Host 1', 'text': 'سؤال'},
        {'speaker': 'Host 2', 'text': 'جواب'},
      ],
    });
    final srt = await exportAndRead(audio, 'srt');
    expect(srt, contains('1'));
    expect(srt, contains('-->'));
    expect(srt, contains('سؤال'));
    expect(srt, contains('Host 1: سؤال'));
    final vtt = await exportAndRead(audio, 'vtt');
    expect(vtt, startsWith('WEBVTT'));
    expect(vtt, contains('Host 2: جواب'));

    final mp3Result = await service.export(
      artifact: audio,
      notebookTitle: 'Notebook',
      format: 'mp3',
      languageCode: 'ar',
    );
    final mp3File = File(
      '${tempDir.path}${Platform.pathSeparator}'
      '${mp3Result.relativePath.replaceAll('/', Platform.pathSeparator)}',
    );
    expect(await mp3File.readAsBytes(), mp3Bytes);

    final noAudioService = ArtifactExportService(
      manager: manager,
      studio: studio,
      audioExport: _FakeAudioExport(
        byok: ByokRepository(db, _MemoryVault()),
        api: ByokApiClient(),
      ),
    );
    await expectLater(
      noAudioService.export(
        artifact: audio,
        notebookTitle: 'Notebook',
        format: 'mp3',
        languageCode: 'ar',
      ),
      throwsA(
        isA<ExportDirectoryException>().having(
          (e) => e.code,
          'code',
          'export_audio_unavailable',
        ),
      ),
    );
  });

  test('exports binary generators and quiz PDF answer key', () async {
    final summary = await insert('summary', 'الملخص', {
      'kind': 'summary',
      'title': 'الملخص',
      'sections': [
        {
          'heading': 'العنوان',
          'bullets': ['نقطة'],
        },
      ],
    });
    final docxResult = await service.export(
      artifact: summary,
      notebookTitle: 'Notebook',
      format: 'docx',
      languageCode: 'ar',
    );
    final docxFile = File(
      '${tempDir.path}${Platform.pathSeparator}'
      '${docxResult.relativePath.replaceAll('/', Platform.pathSeparator)}',
    );
    expect((await docxFile.readAsBytes()).take(2).toList(), [0x50, 0x4B]);

    final deck = await insert('flashcards', 'Deck', {
      'title': 'Deck',
      'cards': [
        {'front': 'Q', 'back': 'A'},
      ],
    });
    final apkgResult = await service.export(
      artifact: deck,
      notebookTitle: 'Notebook',
      format: 'apkg',
      languageCode: 'en',
    );
    final apkgFile = File(
      '${tempDir.path}${Platform.pathSeparator}'
      '${apkgResult.relativePath.replaceAll('/', Platform.pathSeparator)}',
    );
    expect((await apkgFile.readAsBytes()).take(2).toList(), [0x50, 0x4B]);

    final outline = await insert('summary', 'Outline', {
      'kind': 'outline',
      'title': 'Outline',
      'sections': [
        {
          'heading': 'Part',
          'bullets': ['One'],
        },
      ],
    });
    final json = await exportAndRead(outline, 'json', languageCode: 'en');
    expect(json, contains('"heading": "Part"'));
    final opml = await exportAndRead(outline, 'opml', languageCode: 'en');
    expect(opml, contains('<opml'));

    final quiz = await insert('quiz', 'Quiz', {
      'title': 'Quiz',
      'questions': [
        {
          'type': 'true_false',
          'question': 'Sky is blue.',
          'correctBool': true,
          'rationale': 'Rayleigh scattering.',
        },
      ],
    });
    final quizJson = await exportAndRead(quiz, 'json', languageCode: 'en');
    expect(quizJson, contains('"correctBool": true'));
    final quizPdf = await service.export(
      artifact: quiz,
      notebookTitle: 'Notebook',
      format: 'pdf',
      languageCode: 'en',
    );
    expect(quizPdf.relativePath, endsWith('.pdf'));
    final folder = quizPdf.relativePath.split('/').last;
    final pdfDir = Directory(
      '${tempDir.path}${Platform.pathSeparator}'
      '${quizPdf.relativePath.replaceAll('/', Platform.pathSeparator)}',
    ).parent;
    final pdfs = pdfDir.listSync().whereType<File>().map((f) => f.path).toList();
    expect(pdfs.any((p) => p.endsWith('.pdf') && !p.contains('_answer_key')), isTrue);
    expect(pdfs.any((p) => p.endsWith('_answer_key.pdf')), isTrue);
    expect(folder, endsWith('.pdf'));

    final visual = await insert('image', 'Flow', {
      'mode': 'mermaid',
      'prompt': 'p',
      'mermaid': 'flowchart TD\n  A[One] --> B[Two]',
      'citations': ['Doc.pdf (p. 2)'],
    });
    final mmd = await exportAndRead(visual, 'mmd', languageCode: 'en');
    expect(mmd, contains('flowchart TD'));
    final svg = await exportAndRead(visual, 'svg', languageCode: 'en');
    expect(svg, contains('<svg'));

    final whiteboard = await insert('whiteboard', 'Board', {
      'title': 'Board',
      'steps': [
        {
          'primitives': [
            {
              'type': 'node',
              'x': 10,
              'y': 10,
              'w': 100,
              'h': 50,
              'label': 'A',
            },
          ],
        },
      ],
    });
    final wbJson = await exportAndRead(whiteboard, 'json', languageCode: 'en');
    expect(wbJson, contains('"Board"'));
  });
}
