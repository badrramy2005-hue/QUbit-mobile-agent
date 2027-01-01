/// Lightweight deterministic router that runs before retrieval/tool dispatch
/// (spec §4.1). It prevents strict "answer only from sources" refusals on
/// greetings and meta turns and identifies built-in tool actions.
enum AssistantIntent { casualMeta, toolAction, groundedQuery }

enum BuiltInTool { webSearch, extractLink, generateFile, mcp }

class RouteDecision {
  const RouteDecision({
    required this.intent,
    this.tools = const [],
    this.urls = const [],
    this.searchQuery,
    this.fileFormat,
  });

  final AssistantIntent intent;
  final List<BuiltInTool> tools;
  final List<String> urls;
  final String? searchQuery;
  final String? fileFormat;

  bool has(BuiltInTool tool) => tools.contains(tool);
  bool get isCasual => intent == AssistantIntent.casualMeta;
  bool get isToolAction => intent == AssistantIntent.toolAction;
}

final RegExp _urlPattern = RegExp(
  r'''https?://[^\s<>"'\)\]]+''',
  caseSensitive: false,
);

final RegExp _bareUrlPattern = RegExp(
  r'''(?<![\w@])(?:www\.)?(?:youtube\.com|youtu\.be|drive\.google\.com|docs\.google\.com)/[^\s<>"'\)\]]+''',
  caseSensitive: false,
);

final RegExp _fileExtensionPattern = RegExp(
  r'\.(md|markdown|txt|html|htm|pdf|csv|json|docx?|srt|vtt)\b',
  caseSensitive: false,
);

const String _metaTerms = r'''
hello|hi|hey|hiya|good morning|good afternoon|good evening|how are you|how r u|thanks|thank you|thx|bye|goodbye|
who are you|what are you|what can you do|what do you do|your name|who made you|who created you|who built you|about you|about yourself|
are you (a )?(bot|ai|human|assistant)|introduce yourself|tell me about yourself|help me get started|what is qubit|qubit-agent|
مرحبا|مرحباً|اهلا|أهلا|أهلاً|السلام عليكم|سلام|صباح الخير|مساء الخير|كيف حالك|كيفك|شكرا|شكراً|مع السلامه|وداعا|
من انت|من أنت|ما اسمك|ماذا تفعل|ماذا تستطيع|ما هي قدراتك|عرف بنفسك|حدثني عن نفسك|ما هو كيوبت|مساعده|مساعدة
''';

final RegExp _metaPattern = RegExp(
  '^(?:\\s*(?:${_metaTerms.trim().replaceAll('\n', '')}))\\s*[!?.,،؟]*\\s*\$',
  caseSensitive: false,
);

final RegExp _metaStartsPattern = RegExp(
  r'^\s*(?:who are you|what are you|what can you do|your name|tell me about yourself|introduce yourself|how are you|من انت|من أنت|ما اسمك|ماذا تستطيع|عرف بنفسك|كيف حالك)',
  caseSensitive: false,
);

final RegExp _searchPattern = RegExp(
  r'\b(search (the web )?for|search|look up|lookup|google|web search|latest news|news about|what.s the latest|current events|find information (about|on)|ابحث|ابحثي|بحث|فتش|آخر الأخبار|اخر الاخبار|أخبار|اخبار)\b',
  caseSensitive: false,
);

final RegExp _filePattern = RegExp(
  r'\b(create|write|generate|make|save|export|download)\b[^.\n]{0,40}\b(file|document|report|pdf|markdown|html|csv|json|text)\b|\b(export|save)\b[^.\n]{0,40}\b(as|to)\b|\.(md|txt|html|pdf|csv|json)\b|(?:أنشئ|انشئ|اكتب|ولد|صدر|صدّر|احفظ|حفظ)[^.\n]{0,40}(?:ملف|مستند|تقرير|pdf|html|markdown)',
  caseSensitive: false,
);

List<String> extractUrls(String text) {
  final found = <String>[];
  void add(String raw) {
    var url = raw.trim();
    while (url.isNotEmpty && ').,;:!?،؛'.contains(url[url.length - 1])) {
      url = url.substring(0, url.length - 1);
    }
    if (url.isEmpty) return;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    if (!found.contains(url)) found.add(url);
  }

  for (final m in _urlPattern.allMatches(text)) {
    add(m.group(0)!);
  }
  for (final m in _bareUrlPattern.allMatches(text)) {
    add(m.group(0)!);
  }
  return found;
}

String? detectFileFormat(String text) {
  final ext = _fileExtensionPattern.firstMatch(text)?.group(1)?.toLowerCase();
  if (ext == null) return null;
  if (ext == 'markdown') return 'md';
  if (ext == 'htm') return 'html';
  if (ext == 'doc' || ext == 'docx') return 'docx';
  return ext;
}

bool isCasualOrMeta(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return true;
  final lower = trimmed.toLowerCase();
  if (_metaPattern.hasMatch(lower)) return true;
  if (_metaStartsPattern.hasMatch(lower)) return true;
  // Short purely conversational turns (<=4 words) without a question about a
  // factual topic are treated as casual only when they match common phrases.
  return false;
}

/// Classifies a turn. [notebookScoped] true inside a notebook session;
/// [groundingMode] is `free`, `hybrid` or `sources_only` for notebooks.
RouteDecision routeTurn(
  String text, {
  bool notebookScoped = false,
  String groundingMode = 'free',
}) {
  final trimmed = text.trim();
  final urls = extractUrls(trimmed);
  final casual = urls.isEmpty && isCasualOrMeta(trimmed);
  if (casual) {
    return const RouteDecision(intent: AssistantIntent.casualMeta);
  }

  final tools = <BuiltInTool>[];
  if (urls.isNotEmpty) tools.add(BuiltInTool.extractLink);

  final freeOrHybrid = !notebookScoped || groundingMode != 'sources_only';
  final fileFormat = detectFileFormat(trimmed);
  final requestsFile =
      freeOrHybrid && fileFormat != null && _filePattern.hasMatch(trimmed);
  if (requestsFile) tools.add(BuiltInTool.generateFile);

  final asksSearch = _searchPattern.hasMatch(trimmed);
  if (asksSearch && freeOrHybrid) tools.add(BuiltInTool.webSearch);

  if (tools.contains(BuiltInTool.webSearch) ||
      tools.contains(BuiltInTool.extractLink) ||
      tools.contains(BuiltInTool.generateFile)) {
    return RouteDecision(
      intent: AssistantIntent.toolAction,
      tools: tools,
      urls: urls,
      searchQuery: asksSearch ? _stripSearchLead(trimmed) : null,
      fileFormat: requestsFile ? fileFormat : null,
    );
  }

  return RouteDecision(
    intent: AssistantIntent.groundedQuery,
    urls: urls,
  );
}

String _stripSearchLead(String text) {
  var q = text.trim();
  q = q.replaceFirst(
    RegExp(
      r'^\s*(please\s+)?(search (the web )?for|search|look up|lookup|google|web search|find information (about|on))\s*',
      caseSensitive: false,
    ),
    '',
  );
  q = q.replaceFirst(
    RegExp(r'^\s*(ابحث|ابحثي|بحث|فتش)\s*(عن|لي عن)?\s*', caseSensitive: false),
    '',
  );
  return q.trim().isEmpty ? text.trim() : q.trim();
}
