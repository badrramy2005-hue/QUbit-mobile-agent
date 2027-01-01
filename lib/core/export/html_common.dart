import 'dart:convert';

final RegExp _arabicPattern = RegExp(r'[\u0600-\u06FF]');

bool textContainsArabic(String text) => _arabicPattern.hasMatch(text);

String escapeHtml(String input) {
  return input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}

/// Escapes JSON for safe embedding inside a `<script>` tag.
String jsonForScript(Object? value) {
  return jsonEncode(value)
      .replaceAll('&', r'\u0026')
      .replaceAll('<', r'\u003c')
      .replaceAll('>', r'\u003e')
      .replaceAll('\u2028', r'\u2028')
      .replaceAll('\u2029', r'\u2029');
}

class ExportHtmlStrings {
  const ExportHtmlStrings({
    required this.isRtl,
    required this.toggleTheme,
    required this.searchPlaceholder,
    required this.noResults,
    required this.expandAll,
    required this.collapseAll,
    required this.filterBranches,
    required this.glossary,
    required this.examples,
    required this.sourceRef,
    required this.definition,
    required this.relations,
    required this.citation,
    required this.close,
    required this.noExamples,
    required this.noCitation,
    required this.context,
    required this.flip,
    required this.previous,
    required this.next,
    required this.know,
    required this.reviewAgain,
    required this.knowCount,
    required this.reviewCount,
    required this.tapHint,
    required this.cardOf,
    required this.check,
    required this.correct,
    required this.incorrect,
    required this.score,
    required this.retryMissed,
    required this.showScore,
    required this.rationale,
    required this.trueLabel,
    required this.falseLabel,
    required this.questionOf,
    required this.play,
    required this.pause,
    required this.transcript,
    required this.noAudio,
    required this.whiteboardPrev,
    required this.whiteboardNext,
    required this.stepOf,
    required this.zoomHint,
    required this.clickNodeHint,
    required this.incoming,
    required this.outgoing,
    required this.detailsTitle,
    required this.summary,
    required this.studyGuide,
    required this.outline,
    required this.flashcards,
    required this.quiz,
    required this.audioOverview,
    required this.whiteboard,
    required this.visual,
    required this.noTermFound,
  });

  final bool isRtl;
  final String toggleTheme;
  final String searchPlaceholder;
  final String noResults;
  final String expandAll;
  final String collapseAll;
  final String filterBranches;
  final String glossary;
  final String examples;
  final String sourceRef;
  final String definition;
  final String relations;
  final String citation;
  final String close;
  final String noExamples;
  final String noCitation;
  final String context;
  final String flip;
  final String previous;
  final String next;
  final String know;
  final String reviewAgain;
  final String knowCount;
  final String reviewCount;
  final String tapHint;
  final String cardOf;
  final String check;
  final String correct;
  final String incorrect;
  final String score;
  final String retryMissed;
  final String showScore;
  final String rationale;
  final String trueLabel;
  final String falseLabel;
  final String questionOf;
  final String play;
  final String pause;
  final String transcript;
  final String noAudio;
  final String whiteboardPrev;
  final String whiteboardNext;
  final String stepOf;
  final String zoomHint;
  final String clickNodeHint;
  final String incoming;
  final String outgoing;
  final String detailsTitle;
  final String summary;
  final String studyGuide;
  final String outline;
  final String flashcards;
  final String quiz;
  final String audioOverview;
  final String whiteboard;
  final String visual;
  final String noTermFound;

  static ExportHtmlStrings forLanguage(String? languageCode) {
    final arabic = (languageCode ?? '').toLowerCase().startsWith('ar');
    if (arabic) {
      return const ExportHtmlStrings(
        isRtl: true,
        toggleTheme: 'تبديل المظهر',
        searchPlaceholder: 'ابحث في المحتوى...',
        noResults: 'لا توجد نتائج مطابقة.',
        expandAll: 'توسيع الكل',
        collapseAll: 'طي الكل',
        filterBranches: 'تصفية الفروع...',
        glossary: 'المصطلحات',
        examples: 'أمثلة',
        sourceRef: 'مرجع المصدر',
        definition: 'التعريف',
        relations: 'العلاقات',
        citation: 'الاستشهاد',
        close: 'إغلاق',
        noExamples: 'لا توجد أمثلة مضمنة في هذا الملف.',
        noCitation: 'لا يوجد استشهاد مرفق.',
        context: 'السياق',
        flip: 'اقلب البطاقة',
        previous: 'السابق',
        next: 'التالي',
        know: 'أعرفها',
        reviewAgain: 'أراجعها لاحقاً',
        knowCount: 'أعرفها',
        reviewCount: 'أراجعها',
        tapHint: 'اضغط مسافة للقلب، والأسهم للتنقل',
        cardOf: 'البطاقة {current} من {total}',
        check: 'تحقق',
        correct: 'إجابة صحيحة',
        incorrect: 'إجابة خاطئة',
        score: 'النتيجة',
        retryMissed: 'إعادة المحاولة للأسئلة الخاطئة',
        showScore: 'عرض النتيجة',
        rationale: 'التبرير',
        trueLabel: 'صحيح',
        falseLabel: 'خطأ',
        questionOf: 'السؤال {current} من {total}',
        play: 'تشغيل',
        pause: 'إيقاف مؤقت',
        transcript: 'النص',
        noAudio: 'لا يوجد ملف صوتي مرفق. يمكن استخدام النص التفاعلي.',
        whiteboardPrev: 'السابق',
        whiteboardNext: 'التالي',
        stepOf: 'الخطوة {current} من {total}',
        zoomHint: 'استخدم العجلة للتكبير والسحب للتحريك',
        clickNodeHint: 'اضغط على أي عقدة لعرض تفاصيلها',
        incoming: 'علاقات واردة',
        outgoing: 'علاقات صادرة',
        detailsTitle: 'التفاصيل',
        summary: 'ملخص',
        studyGuide: 'دليل الدراسة',
        outline: 'مخطط المفاهيم',
        flashcards: 'بطاقات تعليمية',
        quiz: 'اختبار قصير',
        audioOverview: 'نظرة صوتية',
        whiteboard: 'السبورة الزمنية',
        visual: 'مخطط مرئي',
        noTermFound: 'لم يتم العثور على المصطلح.',
      );
    }
    return const ExportHtmlStrings(
      isRtl: false,
      toggleTheme: 'Toggle theme',
      searchPlaceholder: 'Search content...',
      noResults: 'No matching results.',
      expandAll: 'Expand all',
      collapseAll: 'Collapse all',
      filterBranches: 'Filter branches...',
      glossary: 'Glossary',
      examples: 'Examples',
      sourceRef: 'Source reference',
      definition: 'Definition',
      relations: 'Relations',
      citation: 'Citation',
      close: 'Close',
      noExamples: 'No examples were included in this export.',
      noCitation: 'No citation attached.',
      context: 'Context',
      flip: 'Flip card',
      previous: 'Previous',
      next: 'Next',
      know: 'Know',
      reviewAgain: 'Review Again',
      knowCount: 'Know',
      reviewCount: 'Review Again',
      tapHint: 'Press Space to flip, arrows to navigate',
      cardOf: 'Card {current} of {total}',
      check: 'Check',
      correct: 'Correct',
      incorrect: 'Incorrect',
      score: 'Score',
      retryMissed: 'Retry missed',
      showScore: 'Show score',
      rationale: 'Rationale',
      trueLabel: 'True',
      falseLabel: 'False',
      questionOf: 'Question {current} of {total}',
      play: 'Play',
      pause: 'Pause',
      transcript: 'Transcript',
      noAudio: 'No audio file is attached. The interactive transcript is available.',
      whiteboardPrev: 'Prev',
      whiteboardNext: 'Next',
      stepOf: 'Step {current} of {total}',
      zoomHint: 'Scroll to zoom, drag to pan',
      clickNodeHint: 'Click any node to open its details',
      incoming: 'Incoming relations',
      outgoing: 'Outgoing relations',
      detailsTitle: 'Details',
      summary: 'Summary',
      studyGuide: 'Study Guide',
      outline: 'Concept Outline',
      flashcards: 'Flashcards',
      quiz: 'Quiz',
      audioOverview: 'Audio Overview',
      whiteboard: 'Whiteboard Timeline',
      visual: 'Visual Diagram',
      noTermFound: 'Term not found.',
    );
  }
}

const String exportBaseCss = r'''
:root {
  --bg: #000000;
  --bg-2: #0A0A0C;
  --surface: rgba(255,255,255,0.06);
  --surface-2: rgba(255,255,255,0.10);
  --border: rgba(255,255,255,0.10);
  --text: #FFFFFF;
  --text-2: #E5E7EB;
  --muted: #9CA3AF;
  --accent: #8AB4F8;
  --accent-2: #34D399;
  --danger: #F87171;
  --warn: #FBBF24;
  --shadow: 0 18px 40px rgba(0,0,0,0.45);
  --radius: 22px;
}
html.light {
  --bg: #FFFFFF;
  --bg-2: #F8F9FA;
  --surface: rgba(10,10,12,0.04);
  --surface-2: rgba(10,10,12,0.07);
  --border: rgba(10,10,12,0.10);
  --text: #0A0A0C;
  --text-2: #1F2937;
  --muted: #6B7280;
  --accent: #2563EB;
  --accent-2: #059669;
  --danger: #DC2626;
  --warn: #B45309;
  --shadow: 0 18px 40px rgba(15,23,42,0.12);
}
* { box-sizing: border-box; }
html, body { margin: 0; padding: 0; }
body {
  background: radial-gradient(circle at 15% -10%, var(--surface-2), transparent 45%), var(--bg);
  color: var(--text);
  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Tahoma, "Noto Sans Arabic", Arial, sans-serif;
  line-height: 1.6;
  min-height: 100vh;
  -webkit-text-size-adjust: 100%;
}
.wrap { max-width: 960px; margin: 0 auto; padding: 18px 16px 64px; }
.topbar {
  position: sticky; top: 12px; z-index: 20;
  display: flex; align-items: center; gap: 10px;
  padding: 10px 12px 10px 16px;
  margin-bottom: 18px;
  background: var(--surface-2);
  border: 1px solid var(--border);
  border-radius: 999px;
  backdrop-filter: blur(18px);
  -webkit-backdrop-filter: blur(18px);
  box-shadow: var(--shadow);
}
[dir="rtl"] .topbar { padding: 10px 16px 10px 12px; }
.topbar .brand { font-weight: 700; font-size: 15px; letter-spacing: .2px; flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.glass {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: var(--radius);
  box-shadow: 0 2px 0 rgba(255,255,255,0.02) inset;
}
.btn {
  appearance: none; border: 1px solid var(--border);
  background: var(--surface-2); color: var(--text);
  border-radius: 999px; padding: 8px 14px; font: inherit; font-size: 14px;
  cursor: pointer; transition: transform .15s ease, background .15s ease, border-color .15s ease;
  display: inline-flex; align-items: center; gap: 6px; user-select: none;
}
.btn:hover { background: var(--surface); border-color: var(--accent); }
.btn:active { transform: scale(.97); }
.btn.primary { background: var(--accent); color: #00121F; border-color: transparent; font-weight: 600; }
html.light .btn.primary { color: #FFFFFF; }
.btn.ghost { background: transparent; }
.btn.small { padding: 5px 10px; font-size: 12.5px; }
.btn:disabled { opacity: .45; cursor: not-allowed; }
.icon-btn {
  width: 38px; height: 38px; border-radius: 50%;
  padding: 0; justify-content: center; flex: 0 0 auto;
}
input[type="text"], input[type="search"], select, textarea {
  width: 100%; background: var(--surface); color: var(--text);
  border: 1px solid var(--border); border-radius: 14px;
  padding: 10px 12px; font: inherit; outline: none;
}
input:focus, select:focus { border-color: var(--accent); }
h1 { font-size: 25px; line-height: 1.25; margin: 0 0 6px; }
h2 { font-size: 18px; margin: 0; }
h3 { font-size: 15px; margin: 0 0 6px; }
p { margin: 0 0 10px; }
.muted { color: var(--muted); }
.small { font-size: 13px; }
.row { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.stack { display: flex; flex-direction: column; gap: 12px; }
.title-block { padding: 4px 4px 14px; }
.chip {
  display: inline-flex; align-items: center; gap: 5px;
  padding: 4px 10px; border-radius: 999px; font-size: 12px;
  background: var(--surface-2); border: 1px solid var(--border); color: var(--text-2);
}
.hidden { display: none !important; }
@media (max-width: 560px) {
  .wrap { padding: 12px 10px 48px; }
  h1 { font-size: 21px; }
  .topbar { top: 8px; }
}
''';

const String exportBaseScript = r'''
function initTheme() {
  var root = document.documentElement;
  var stored = null;
  try { stored = localStorage.getItem('qubit_export_theme'); } catch (e) {}
  var prefersLight = window.matchMedia && window.matchMedia('(prefers-color-scheme: light)').matches;
  if (stored === 'light' || (stored === null && prefersLight)) root.classList.add('light');
  var btn = document.getElementById('theme-toggle');
  if (btn) {
    btn.addEventListener('click', function () {
      root.classList.toggle('light');
      try { localStorage.setItem('qubit_export_theme', root.classList.contains('light') ? 'light' : 'dark'); } catch (e) {}
    });
  }
}
window.addEventListener('DOMContentLoaded', initTheme);
''';

String buildHtmlDocument({
  required String title,
  required String languageCode,
  required ExportHtmlStrings strings,
  required String bodyHtml,
  required String script,
  String pageType = '',
}) {
  final rtl = strings.isRtl;
  final lang = rtl ? 'ar' : (languageCode.isEmpty ? 'en' : languageCode);
  final dir = rtl ? 'rtl' : 'ltr';
  return '<!DOCTYPE html>\n'
      '<html lang="$lang" dir="$dir">\n'
      '<head>\n'
      '<meta charset="utf-8">\n'
      '<meta name="viewport" content="width=device-width, initial-scale=1">\n'
      '<title>${escapeHtml(title)}</title>\n'
      '<style>$exportBaseCss</style>\n'
      '</head>\n'
      '<body data-export-type="${escapeHtml(pageType)}">\n'
      '<div class="wrap">\n'
      '<div class="topbar">\n'
      '<div class="brand">Qubit-agent</div>\n'
      '<button id="theme-toggle" class="btn icon-btn" type="button" title="${escapeHtml(strings.toggleTheme)}" aria-label="${escapeHtml(strings.toggleTheme)}">◐</button>\n'
      '</div>\n'
      '$bodyHtml\n'
      '</div>\n'
      '<script>$exportBaseScript\n$script</script>\n'
      '</body>\n'
      '</html>\n';
}
