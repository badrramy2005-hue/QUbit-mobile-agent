// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'كيوبيت إيجنت';

  @override
  String get notebooksTitle => 'الدفاتر';

  @override
  String get emptyNotebooks => 'لا توجد دفاتر بعد. أنشئ دفترك الأول للبدء.';

  @override
  String get searchNotebooks => 'ابحث في الدفاتر';

  @override
  String get newNotebook => 'دفتر جديد';

  @override
  String get notebookTitleLabel => 'العنوان';

  @override
  String get notebookDescriptionLabel => 'الوصف (اختياري)';

  @override
  String sourcesCount(int count) {
    return 'المصادر: $count';
  }

  @override
  String updatedDate(String date) {
    return 'آخر تحديث $date';
  }

  @override
  String get deleteNotebookTitle => 'حذف الدفتر؟';

  @override
  String deleteNotebookMessage(String title) {
    return 'حذف \"$title\" وكل مصادره ومحادثاته؟';
  }

  @override
  String get archiveNotebook => 'أرشفة';

  @override
  String get unarchiveNotebook => 'إلغاء الأرشفة';

  @override
  String get notebookActions => 'إجراءات الدفتر';

  @override
  String get notebookNotFound => 'الدفتر غير موجود';

  @override
  String get noMatches => 'لا توجد دفاتر مطابقة لبحثك.';

  @override
  String get cancel => 'إلغاء';

  @override
  String get save => 'حفظ';

  @override
  String get delete => 'حذف';

  @override
  String get edit => 'تعديل';

  @override
  String get create => 'إنشاء';

  @override
  String get close => 'إغلاق';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get settingsTheme => 'المظهر';

  @override
  String get settingsLanguage => 'اللغة';

  @override
  String get themeSystem => 'حسب النظام';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get languageSystem => 'حسب النظام';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get fallbackRoutingLabel => 'التوجيه الاحتياطي';

  @override
  String get fallbackRoutingDescription =>
      'جرّب الملفات المفعّلة الأخرى عند فشل الملف النشط أو نقص قدرة.';

  @override
  String get byokSettingsTitle => 'ملفات الذكاء الاصطناعي (BYOK)';

  @override
  String get byokDescription =>
      'تُخزَّن مفاتيح API في التخزين الآمن للجهاز فقط ولا تُدرج أبدًا في النسخ الاحتياطية.';

  @override
  String get addProfile => 'إضافة ملف';

  @override
  String get editProfile => 'تعديل الملف';

  @override
  String get noProfiles =>
      'لا توجد ملفات ذكاء اصطناعي بعد. أضف ملفًا لبدء الدردشة.';

  @override
  String get displayNameLabel => 'الاسم الظاهر';

  @override
  String get providerLabel => 'المزوّد';

  @override
  String get baseUrlLabel => 'الرابط الأساسي';

  @override
  String get textModelLabel => 'نموذج النص';

  @override
  String get visionModelLabel => 'نموذج الرؤية (اختياري)';

  @override
  String get imageModelLabel => 'نموذج الصور (اختياري)';

  @override
  String get audioModelLabel => 'نموذج الصوت (اختياري)';

  @override
  String get apiKeyLabel => 'مفتاح API';

  @override
  String get apiKeyStoredHint =>
      'يوجد مفتاح محفوظ بالفعل. اتركه فارغًا للإبقاء عليه.';

  @override
  String get clearApiKey => 'مسح المفتاح المحفوظ';

  @override
  String get capabilitiesLabel => 'القدرات';

  @override
  String get enabledLabel => 'مفعّل';

  @override
  String get setActiveProfile => 'استخدم هذا الملف';

  @override
  String get activeProfileBadge => 'نشط';

  @override
  String get validateKey => 'التحقق من المفتاح';

  @override
  String get fetchModels => 'جلب النماذج';

  @override
  String get fetchingModels => 'جاري جلب النماذج…';

  @override
  String get fetchModelsFailed => 'تعذر جلب النماذج.';

  @override
  String get selectModelTitle => 'اختر النموذج';

  @override
  String get noModelsReturned => 'لم يُعد المزوّد أي نماذج.';

  @override
  String get selectModelHint => 'اضغط على نموذج لاستخدامه كنموذج نصي.';

  @override
  String get keyValid => 'المفتاح صالح';

  @override
  String get keyInvalid => 'فشل التحقق من المفتاح';

  @override
  String get deleteProfileTitle => 'حذف الملف؟';

  @override
  String deleteProfileMessage(String name) {
    return 'حذف \"$name\" ومفتاح API المحفوظ؟';
  }

  @override
  String get capabilityText => 'النص';

  @override
  String get capabilityVision => 'الرؤية';

  @override
  String get capabilityPdfNative => 'PDF أصلي';

  @override
  String get capabilityAudioTts => 'تحويل النص إلى صوت';

  @override
  String get capabilityAudioStt => 'تحويل الصوت إلى نص';

  @override
  String get capabilityImageGen => 'توليد الصور';

  @override
  String get capabilityStructuredJson => 'JSON منظم';

  @override
  String get capabilityStreaming => 'البث المباشر';

  @override
  String get sourcesTab => 'المصادر';

  @override
  String get chatTab => 'الدردشة';

  @override
  String get studioTab => 'الاستوديو';

  @override
  String get notesAndCitations => 'الملاحظات والاستشهادات';

  @override
  String get pinnedNotesEmpty => 'لا توجد ملاحظات مثبتة بعد.';

  @override
  String get studioComingSoon => 'ستظهر عناصر الاستوديو هنا.';

  @override
  String get noSources =>
      'لا توجد مصادر بعد. أضف ملفًا أو نصًا منسوخًا أو رابطًا.';

  @override
  String get addSource => 'إضافة مصدر';

  @override
  String get addFile => 'إضافة ملف';

  @override
  String get addPastedText => 'لصق نص';

  @override
  String get addUrl => 'إضافة رابط';

  @override
  String get pasteTitleLabel => 'العنوان';

  @override
  String get pasteTextLabel => 'النص';

  @override
  String get urlLabel => 'الرابط';

  @override
  String get sourceStatusQueued => 'في الانتظار';

  @override
  String get sourceStatusParsing => 'جاري التحليل';

  @override
  String get sourceStatusIndexed => 'مفهرس';

  @override
  String get sourceStatusNeedsOcr => 'يحتاج OCR';

  @override
  String get sourceStatusFailed => 'فشل';

  @override
  String get deleteSourceTitle => 'حذف المصدر؟';

  @override
  String deleteSourceMessage(String title) {
    return 'حذف \"$title\" ومقاطعه المفهرسة؟';
  }

  @override
  String pageCountLabel(int count) {
    return '$count صفحات';
  }

  @override
  String get chatEmpty => 'اطرح سؤالًا معتمدًا على مصادر هذا الدفتر.';

  @override
  String get askPlaceholder => 'اسأل عن مصادرك…';

  @override
  String get send => 'إرسال';

  @override
  String get citationInspectorTitle => 'استشهاد';

  @override
  String get sourceLabel => 'المصدر';

  @override
  String get locatorLabel => 'الموضع';

  @override
  String get quoteLabel => 'الاقتباس';

  @override
  String get switchModelTitle => 'تبديل ملف النموذج';

  @override
  String get noModelsAvailable => 'لا توجد ملفات مفعّلة.';

  @override
  String get errorTurnTitle => 'حدث خطأ';

  @override
  String get errorTurnRetry => 'إعادة المحاولة';

  @override
  String get errorTurnContinue => 'متابعة';

  @override
  String get errorTurnSwitchModel => 'تبديل النموذج';

  @override
  String get checkKeyAction => 'تحقق من مفتاح API';

  @override
  String get errorNoByokProfile =>
      'أضف ملف ذكاء اصطناعي وفعّله من الإعدادات أولًا.';

  @override
  String get errorInvalidApiKey => 'تم رفض مفتاح API.';

  @override
  String get errorNetwork => 'فشل طلب الشبكة.';

  @override
  String get errorRateLimited => 'تم بلوغ حد الطلبات. حاول بعد قليل.';

  @override
  String get errorCancelled => 'تم إلغاء الطلب.';

  @override
  String get errorCapabilityUnavailable =>
      'النموذج المختار لا يدعم هذه القدرة.';

  @override
  String get errorSourceTooLarge => 'يتجاوز المصدر الحد الأقصى للحجم.';

  @override
  String get errorPdfEncrypted => 'ملف PDF مشفّر أو غير قابل للقراءة.';

  @override
  String get errorDocxInvalid => 'تعذر تحليل ملف DOCX.';

  @override
  String get errorUnsupportedType => 'نوع الملف هذا غير مدعوم.';

  @override
  String get errorFileReadFailed => 'تعذر قراءة الملف.';

  @override
  String get errorEmptySource => 'لم يُعثر على نص في هذا المصدر.';

  @override
  String get errorInvalidUrl => 'الرابط غير صالح.';

  @override
  String get errorSttUnavailable => 'تحويل الصوت إلى نص غير متاح للملف النشط.';

  @override
  String get errorVisionUnavailable => 'استخراج الرؤية غير متاح للملف النشط.';

  @override
  String get errorParseFailed => 'تعذر تحليل المصدر.';

  @override
  String get errorMissingBaseUrl => 'لا يوجد رابط أساسي للملف.';

  @override
  String get errorEmptyResponse => 'أعاد النموذج إجابة فارغة.';

  @override
  String get errorUnknown => 'خطأ غير متوقع.';

  @override
  String get errorHttp => 'أعاد مزوّد النموذج خطأً.';

  @override
  String errorCapabilityLabelMissing(String capability) {
    return 'قدرة مفقودة: $capability';
  }

  @override
  String get errorNoSources => 'أضف مصدرًا مفهرسًا واحدًا على الأقل أولًا.';

  @override
  String get studioTitle => 'استوديو الدراسة';

  @override
  String get studioEmpty =>
      'أنشئ ملخصًا أو دليل دراسة أو بطاقات تعليمية أو اختبارًا من مصادر هذا الدفتر.';

  @override
  String get createNote => 'ملاحظة جديدة';

  @override
  String get generateSummary => 'ملخص';

  @override
  String get generateStudyGuide => 'دليل دراسة';

  @override
  String get generateOutline => 'مخطط المفاهيم';

  @override
  String get generateFlashcards => 'بطاقات تعليمية';

  @override
  String get generateQuizMcq => 'اختبار (اختيار من متعدد)';

  @override
  String get generateQuizTrueFalse => 'اختبار (صح/خطأ)';

  @override
  String get generating => 'جاري الإنشاء…';

  @override
  String get noteTitleLabel => 'عنوان الملاحظة';

  @override
  String get noteContentLabel => 'الملاحظة';

  @override
  String get pinNote => 'تثبيت الملاحظة';

  @override
  String get unpinNote => 'إلغاء التثبيت';

  @override
  String get deleteArtifactTitle => 'حذف العنصر؟';

  @override
  String deleteArtifactMessage(String title) {
    return 'حذف \"$title\"؟';
  }

  @override
  String get exportMarkdown => 'تصدير Markdown';

  @override
  String get exportPdf => 'تصدير PDF';

  @override
  String get artifactTypeNote => 'ملاحظة';

  @override
  String get artifactTypeSummary => 'ملخص';

  @override
  String get artifactTypeFlashcards => 'بطاقات تعليمية';

  @override
  String get artifactTypeQuiz => 'اختبار';

  @override
  String get artifactTypeImage => 'صورة';

  @override
  String get artifactTypeAudio => 'صوت';

  @override
  String get artifactTypeWhiteboard => 'السبورة التفاعلية';

  @override
  String get quizCheckAnswer => 'تحقق من الإجابة';

  @override
  String get quizCorrect => 'صحيح';

  @override
  String get quizIncorrect => 'غير صحيح';

  @override
  String get quizTrue => 'صح';

  @override
  String get quizFalse => 'خطأ';

  @override
  String get generateAudioMonologue => 'نظرة صوتية (فردية)';

  @override
  String get generateAudioDialogue => 'نظرة صوتية (حوار)';

  @override
  String get generateWhiteboard => 'السبورة التفاعلية';

  @override
  String get generateVisual => 'مخطط مرئي';

  @override
  String get visualModeImage => 'صورة';

  @override
  String get visualModeMermaid => 'مخطط Mermaid';

  @override
  String get visualModeSvg => 'مخطط SVG';

  @override
  String get visualExport => 'تصدير المخطط';

  @override
  String get visualExportSvg => 'تصدير SVG';

  @override
  String get visualLoadFailed => 'تعذر تحميل المخطط.';

  @override
  String get visualExportFailed => 'تعذر تصدير المخطط.';

  @override
  String get audioModeMonologue => 'فردي';

  @override
  String get audioModeDialogue => 'حوار';

  @override
  String get audioPlay => 'تشغيل';

  @override
  String get audioPause => 'إيقاف مؤقت';

  @override
  String get audioPrevious => 'المقطع السابق';

  @override
  String get audioNext => 'المقطع التالي';

  @override
  String get audioSpeedLabel => 'السرعة';

  @override
  String get audioLocalEngine => 'صوت الجهاز';

  @override
  String get audioByokEngine => 'صوت BYOK';

  @override
  String get audioFallbackNotice =>
      'صوت BYOK غير متاح؛ يتم استخدام صوت الجهاز.';

  @override
  String get audioPlaybackFailed => 'فشل تشغيل الصوت.';

  @override
  String whiteboardStepLabel(int current, int total) {
    return 'الخطوة $current من $total';
  }

  @override
  String get whiteboardStepBack => 'الخطوة السابقة';

  @override
  String get whiteboardStepForward => 'الخطوة التالية';

  @override
  String get whiteboardAudioSync => 'مزامنة الصوت';

  @override
  String get whiteboardExport => 'تصدير السبورة';

  @override
  String get whiteboardExportPng => 'تصدير PNG';

  @override
  String get whiteboardExportPdf => 'تصدير PDF';

  @override
  String get whiteboardExportFailed => 'تعذر تصدير السبورة.';

  @override
  String get backupExport => 'تصدير نسخة احتياطية';

  @override
  String get backupImport => 'استيراد نسخة احتياطية';

  @override
  String get backupExportSuccess => 'تم حفظ النسخة الاحتياطية.';

  @override
  String get backupImportSuccess => 'تمت استعادة النسخة الاحتياطية.';

  @override
  String get backupImportFailed => 'تعذر استيراد ملف النسخة الاحتياطية.';

  @override
  String get backupImportTitle => 'استيراد نسخة احتياطية؟';

  @override
  String get backupImportMessage =>
      'سيتم استبدال البيانات الحالية ذات المعرفات المطابقة. لا تُدرج مفاتيح API في النسخ الاحتياطية.';

  @override
  String get newChat => 'محادثة جديدة';

  @override
  String get agentChat => 'الدردشة الذكية';

  @override
  String get notebooksStudyHub => 'الدفاتر (مركز الدراسة)';

  @override
  String get exportedFiles => 'الملفات المصدّرة';

  @override
  String get recentConversations => 'المحادثات الأخيرة';

  @override
  String get noRecentChats => 'لا توجد محادثات حديثة بعد';

  @override
  String get mcpServers => 'خوادم MCP';

  @override
  String get byokAndModels => 'المفاتيح والنماذج';

  @override
  String get renameChat => 'إعادة تسمية المحادثة';

  @override
  String get deleteChatTitle => 'حذف المحادثة؟';

  @override
  String deleteChatMessage(String title) {
    return 'حذف \"$title\"؟';
  }

  @override
  String get chatTitleLabel => 'عنوان المحادثة';

  @override
  String get openMenu => 'فتح القائمة';

  @override
  String get backAction => 'رجوع';

  @override
  String get assistantEmptyTitle => 'كيف يمكنني مساعدتك اليوم؟';

  @override
  String get assistantEmptyHint =>
      'اسأل أي شيء، ابحث في الويب، لخّص الروابط، أو أنشئ ملفات.';

  @override
  String get assistantPlaceholder => 'اكتب رسالة إلى Qubit-agent…';

  @override
  String get groundingSourcesOnly => 'المصادر فقط';

  @override
  String get groundingHybrid => 'مختلط (المصادر + الويب)';

  @override
  String get groundingFree => 'دردشة حرة';

  @override
  String get notebookChatEmpty => 'اسأل سؤالاً مستنداً إلى مصادر هذا الدفتر.';

  @override
  String get toolRunning => 'قيد التشغيل';

  @override
  String get toolCompleted => 'اكتمل';

  @override
  String get toolFailed => 'فشل';

  @override
  String get toolNoDetails => 'لا توجد تفاصيل متاحة.';

  @override
  String get toolOpenFile => 'فتح الملف';

  @override
  String get openFailed => 'تعذر فتح الملف.';

  @override
  String get toolWebSearch => 'بحث الويب';

  @override
  String get toolLinkExtractor => 'مستخرج الروابط والوسائط';

  @override
  String get toolFileExporter => 'مولّد ومصدّر الملفات';

  @override
  String get confirmToolTitle => 'تأكيد إجراء الأداة';

  @override
  String confirmToolMessage(String tool, String args) {
    return 'السماح لـ \"$tool\" بالعمل بهذه المعاملات؟\n$args';
  }

  @override
  String get confirmToolRun => 'تشغيل';

  @override
  String get webSearchEndpointLabel => 'نقطة بحث الويب';

  @override
  String get webSearchKeyLabel => 'مفتاح بحث الويب (اختياري)';

  @override
  String get webSearchKeyStoredHint =>
      'المفتاح مخزّن بشكل آمن. اتركه فارغاً للاحتفاظ به.';

  @override
  String get webSearchClearKey => 'حذف المفتاح المخزّن';

  @override
  String get exportDirectoryLabel => 'مجلد التصدير الخارجي';

  @override
  String get exportDirectoryNotSet => 'لم يتم اختيار مجلد';

  @override
  String get chooseFolder => 'اختر مجلداً';

  @override
  String get resetFolder => 'إعادة تعيين';

  @override
  String get errorExportDirectoryNotSet =>
      'اختر مجلد التصدير من الإعدادات أولاً.';

  @override
  String get errorExportWriteFailed => 'تعذرت كتابة الملف المصدّر.';

  @override
  String get errorExportAudioUnavailable =>
      'تصدير الصوت يحتاج ملف تعريف BYOK يدعم تحويل النص إلى كلام مع نموذج صوتي.';

  @override
  String get errorWebSearchFailed => 'فشل بحث الويب.';

  @override
  String get errorExtractionFailed => 'تعذر استخراج المحتوى من الرابط.';

  @override
  String get errorMcpUnreachable =>
      'خادم MCP غير متاح. تحقق من العنوان والاتصال.';

  @override
  String get errorMcpInvalidArgs => 'معاملات غير صالحة لهذه الأداة.';

  @override
  String get errorMcpToolFailed => 'فشل استدعاء أداة MCP.';

  @override
  String get exportedFilesEmpty =>
      'لا توجد ملفات مصدّرة بعد. صدّر من الاستوديو أو الدردشة الذكية.';

  @override
  String get exportSheetTitle => 'تصدير';

  @override
  String get exportFormatLabel => 'الصيغة';

  @override
  String exportedToast(String path) {
    return 'تم التصدير إلى $path';
  }

  @override
  String get exporting => 'جارٍ التصدير…';

  @override
  String get exportFailed => 'فشل التصدير.';

  @override
  String get openAction => 'فتح';

  @override
  String get shareAction => 'مشاركة';

  @override
  String get mcpServersTitle => 'خوادم MCP';

  @override
  String get mcpServersEmpty => 'لم يتم إعداد أي خوادم MCP بعد.';

  @override
  String get addMcpServer => 'إضافة خادم MCP';

  @override
  String get editMcpServer => 'تعديل خادم MCP';

  @override
  String get mcpNameLabel => 'الاسم';

  @override
  String get mcpEndpointLabel => 'عنوان URL';

  @override
  String get mcpTransportLabel => 'آلية النقل';

  @override
  String get mcpTransportHttp => 'HTTP';

  @override
  String get mcpTransportSse => 'SSE';

  @override
  String get mcpTokenLabel => 'رمز Bearer (اختياري)';

  @override
  String get mcpTokenStoredHint =>
      'الرمز مخزّن بشكل آمن. اتركه فارغاً للاحتفاظ به.';

  @override
  String get mcpClearToken => 'حذف الرمز المخزّن';

  @override
  String get mcpSyncTools => 'مزامنة الأدوات';

  @override
  String get mcpSyncing => 'جارٍ المزامنة…';

  @override
  String get mcpNoTools => 'لم يتم العثور على أدوات.';

  @override
  String get mcpToolsLabel => 'الأدوات';

  @override
  String get mcpSyncFailed => 'تعذرت مزامنة الأدوات من الخادم.';

  @override
  String get deleteServerTitle => 'حذف الخادم؟';

  @override
  String deleteServerMessage(String name) {
    return 'حذف \"$name\" والرمز المخزّن الخاص به؟';
  }

  @override
  String get mcpDescription =>
      'اربط خوادم MCP البعيدة لاكتشاف الأدوات. تبقى الرموز في التخزين الآمن.';

  @override
  String get mcpNeedSync => 'زامن الأدوات لعرضها هنا.';

  @override
  String get exportingPrimary => 'تصدير بصيغة HTML';

  @override
  String get markdownLabel => 'Markdown';

  @override
  String get deleteMcpServer => 'حذف الخادم';

  @override
  String get actionDelete => 'حذف';

  @override
  String get skip => 'تخطي';

  @override
  String get settingsContrast => 'نمط التباين';

  @override
  String get contrastObsidian => 'أسود أوبسيديان نقي';

  @override
  String get contrastCharcoal => 'زجاج فحمي ناعم';

  @override
  String get contrastWhite => 'أبيض نقي فاتح';

  @override
  String get showToolJson => 'إظهار JSON الخاص بالأدوات';

  @override
  String get showToolJsonHint =>
      'مخفي افتراضياً. اعرض بيانات استدعاء الأدوات الخام داخل بطاقات الأدوات للتشخيص.';

  @override
  String get exportDiagnosticsTitle => 'تشخيص التصدير';

  @override
  String get lastVerificationLabel => 'آخر تحقق من كتابة الملف';

  @override
  String get verifiedStatus => 'تم التحقق على القرص';

  @override
  String get failedStatus => 'فشل التحقق';

  @override
  String get repairScan => 'إصلاح فهرس الملفات المفقودة';

  @override
  String repairScanResult(int checked, int verified, int removed) {
    return 'تم فحص $checked: $verified مؤكد، $removed مفقود أُزيل';
  }

  @override
  String get storageAccessLabel => 'صلاحية التخزين';

  @override
  String get copyPath => 'نسخ المسار';

  @override
  String get pathCopied => 'تم نسخ المسار';

  @override
  String get revealFolder => 'فتح المجلد';

  @override
  String get errorExportVerifyFailed =>
      'تعذر التحقق من الملف المُصدَّر على القرص.';

  @override
  String get errorExportEmptyFile => 'لم يُكتب شيء: الملف الناتج فارغ.';

  @override
  String get studioMenuTitle => 'إجراءات Study Studio';

  @override
  String get studioFilterAll => 'الكل';

  @override
  String get studioFilterNotes => 'الملاحظات';

  @override
  String get studioFilterSummaries => 'الملخصات';

  @override
  String get studioFilterFlashcards => 'البطاقات';

  @override
  String get studioFilterQuiz => 'الاختبارات';

  @override
  String get studioFilterAudio => 'الصوت';

  @override
  String get studioFilterVisuals => 'المرئيات';

  @override
  String get flashcardShowAnswer => 'اضغط لعرض الإجابة';

  @override
  String get flashcardKnow => 'أعرفها';

  @override
  String get flashcardReview => 'راجعها لاحقاً';

  @override
  String flashcardProgress(int current, int total) {
    return 'البطاقة $current من $total';
  }

  @override
  String quizScore(int score, int total) {
    return 'النتيجة: $score/$total';
  }

  @override
  String get searchChats => 'بحث في المحادثات';

  @override
  String get pinChat => 'تثبيت المحادثة';

  @override
  String get unpinChat => 'إلغاء التثبيت';

  @override
  String get pinnedChats => 'المثبتة';

  @override
  String get retryExport => 'إعادة التصدير';

  @override
  String get starterExplainConcept => 'اشرح مفهوماً ببساطة';

  @override
  String get starterDraftPlan => 'اكتب خطة خطوة بخطوة';

  @override
  String get starterSummarizeText => 'لخّص نصاً سألصقه';

  @override
  String get starterNotebookKeyPoints => 'أهم النقاط من مصادري';

  @override
  String get starterNotebookQuiz => 'اختبرني على هذا الدفتر';

  @override
  String get starterNotebookExplain => 'اشرح أصعب موضوع';

  @override
  String get agentThinking => 'جارٍ التفكير…';

  @override
  String get agentPlanTitle => 'الخطة';

  @override
  String get copyMessage => 'نسخ';

  @override
  String get copiedMessage => 'تم النسخ';

  @override
  String get speakMessage => 'قراءة بصوت عالٍ';

  @override
  String get stopSpeaking => 'إيقاف';

  @override
  String get contextMeterLabel => 'الاستناد إلى السياق';

  @override
  String contextMeterValue(int count) {
    return '$count مقطع مصدر';
  }

  @override
  String get testConnection => 'اختبار الاتصال';

  @override
  String get connectionOk => 'متصل';

  @override
  String get connectionFailed => 'فشل الاتصال';

  @override
  String get filePreviewTitle => 'معاينة الملف';

  @override
  String get missingFileBadge => 'ملف مفقود';

  @override
  String get batchSelect => 'تحديد';

  @override
  String get batchDone => 'تم';

  @override
  String get reIndex => 'إعادة الفهرسة';

  @override
  String get removeSelected => 'إزالة المحدد';

  @override
  String get storagePathLabel => 'مسار التخزين';

  @override
  String get indexedStatus => 'مفهرس';

  @override
  String get lastExportLabel => 'آخر تصدير';

  @override
  String get neverExported => 'لم يُصدَّر بعد';

  @override
  String sourceIndexing(int percent) {
    return 'الفهرسة… $percent%';
  }

  @override
  String get zoomIn => 'تكبير';

  @override
  String get zoomOut => 'تصغير';

  @override
  String get resetZoom => 'إعادة الضبط';

  @override
  String get notebookHealth => 'صحة الدفتر';

  @override
  String get addSourceFirst => 'أضف مصادر لفتح Study Studio.';

  @override
  String exportedTo(String path) {
    return 'تم التصدير والتحقق: $path';
  }

  @override
  String get exportVerifiedBadge => 'مؤكد';

  @override
  String get autoExportFailed => 'تم التوليد، لكن فشل التصدير التلقائي للملف.';

  @override
  String get shareFile => 'مشاركة';

  @override
  String get htmlPreview => 'معاينة';

  @override
  String get closePreview => 'إغلاق';

  @override
  String get audioTranscript => 'النص';

  @override
  String get markdownWrap => 'التفاف';

  @override
  String get markdownNoWrap => 'بلا التفاف';

  @override
  String get markdownCopy => 'نسخ';

  @override
  String get markdownCopied => 'تم النسخ';

  @override
  String get toolExportAction => 'تصدير';

  @override
  String get toolOpenAction => 'فتح';

  @override
  String get notebooksArchived => 'المؤرشفة';

  @override
  String get activeNotebooks => 'النشطة';

  @override
  String get noApiKeySet => 'لا يوجد مفتاح API';

  @override
  String get apiKeyHealthy => 'المفتاح محفوظ';

  @override
  String get latencyLabel => 'زمن الاستجابة';

  @override
  String get modelLabel => 'النموذج';

  @override
  String mcpToolCount(int count) {
    return '$count أدوات';
  }

  @override
  String get mcpConnectionOk => 'متصل';

  @override
  String get mcpConnectionFailed => 'فشل الاتصال';

  @override
  String get branchCopy => 'نسخة فرعية';

  @override
  String get undone => 'تم التراجع';

  @override
  String get archivedToast => 'تمت الأرشفة';

  @override
  String get deletedToast => 'تم الحذف';

  @override
  String get sourcePreviewTitle => 'معاينة المصدر';

  @override
  String get sourcePreviewEmpty => 'لا يوجد محتوى مفهرس للمعاينة بعد.';

  @override
  String selectedItems(int count) {
    return 'تم تحديد $count';
  }

  @override
  String get citationHighlighted => 'المقطع المُشار إليه';

  @override
  String get noSourcesForCitation => 'معاينة المصدر غير متاحة';

  @override
  String get shortcutsTitle => 'اختصارات لوحة المفاتيح';

  @override
  String get shortcutsHint =>
      'Ctrl+K بحث · Ctrl+N محادثة جديدة · Ctrl+/ الاختصارات';

  @override
  String visibleSources(int shown, int total) {
    return 'عرض $shown من $total';
  }

  @override
  String get clearSearch => 'مسح';

  @override
  String get searchingSources => 'بحث في المصادر';

  @override
  String get repairAllVerified => 'كل الملفات المفهرسة مؤكدة على القرص.';

  @override
  String get openInAppPreview => 'معاينة داخل التطبيق';

  @override
  String get notebookSlugHint => 'يُحفظ في Documents/QubitAgent/<اسم الدفتر>/';

  @override
  String get todayLabel => 'اليوم';

  @override
  String get yesterdayLabel => 'أمس';

  @override
  String get renameNotebook => 'إعادة تسمية';

  @override
  String get newNoteTitleDefault => 'ملاحظة بلا عنوان';

  @override
  String get generateWhiteboardDup => 'الخط الزمني للسبورة';

  @override
  String get generateVisualDiagram => 'مخطط مرئي';
}
