// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Qubit Agent';

  @override
  String get notebooksTitle => 'Notebooks';

  @override
  String get emptyNotebooks =>
      'No notebooks yet. Create your first notebook to get started.';

  @override
  String get searchNotebooks => 'Search notebooks';

  @override
  String get newNotebook => 'New notebook';

  @override
  String get notebookTitleLabel => 'Title';

  @override
  String get notebookDescriptionLabel => 'Description (optional)';

  @override
  String sourcesCount(int count) {
    return '$count sources';
  }

  @override
  String updatedDate(String date) {
    return 'Updated $date';
  }

  @override
  String get deleteNotebookTitle => 'Delete notebook?';

  @override
  String deleteNotebookMessage(String title) {
    return 'Delete \"$title\" and all its sources and chats?';
  }

  @override
  String get archiveNotebook => 'Archive';

  @override
  String get unarchiveNotebook => 'Unarchive';

  @override
  String get notebookActions => 'Notebook actions';

  @override
  String get notebookNotFound => 'Notebook not found';

  @override
  String get noMatches => 'No notebooks match your search.';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get create => 'Create';

  @override
  String get close => 'Close';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageSystem => 'System';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'Arabic';

  @override
  String get fallbackRoutingLabel => 'Fallback routing';

  @override
  String get fallbackRoutingDescription =>
      'Try other enabled profiles when the active one fails or lacks a capability.';

  @override
  String get byokSettingsTitle => 'AI Profiles (BYOK)';

  @override
  String get byokDescription =>
      'API keys are stored only in the device secure storage and are never included in backups.';

  @override
  String get addProfile => 'Add profile';

  @override
  String get editProfile => 'Edit profile';

  @override
  String get noProfiles =>
      'No AI profiles yet. Add a profile to start chatting.';

  @override
  String get displayNameLabel => 'Display name';

  @override
  String get providerLabel => 'Provider';

  @override
  String get baseUrlLabel => 'Base URL';

  @override
  String get textModelLabel => 'Text model';

  @override
  String get visionModelLabel => 'Vision model (optional)';

  @override
  String get imageModelLabel => 'Image model (optional)';

  @override
  String get audioModelLabel => 'Audio model (optional)';

  @override
  String get apiKeyLabel => 'API key';

  @override
  String get apiKeyStoredHint =>
      'A key is already stored. Leave blank to keep it.';

  @override
  String get clearApiKey => 'Clear stored key';

  @override
  String get capabilitiesLabel => 'Capabilities';

  @override
  String get enabledLabel => 'Enabled';

  @override
  String get setActiveProfile => 'Use this profile';

  @override
  String get activeProfileBadge => 'Active';

  @override
  String get validateKey => 'Validate key';

  @override
  String get fetchModels => 'Fetch models';

  @override
  String get fetchingModels => 'Fetching models…';

  @override
  String get fetchModelsFailed => 'Could not fetch models.';

  @override
  String get selectModelTitle => 'Select model';

  @override
  String get noModelsReturned => 'The provider returned no models.';

  @override
  String get selectModelHint => 'Tap a model to use it as the text model.';

  @override
  String get keyValid => 'Key is valid';

  @override
  String get keyInvalid => 'Key validation failed';

  @override
  String get deleteProfileTitle => 'Delete profile?';

  @override
  String deleteProfileMessage(String name) {
    return 'Delete \"$name\" and its stored API key?';
  }

  @override
  String get capabilityText => 'Text';

  @override
  String get capabilityVision => 'Vision';

  @override
  String get capabilityPdfNative => 'PDF native';

  @override
  String get capabilityAudioTts => 'Audio TTS';

  @override
  String get capabilityAudioStt => 'Audio STT';

  @override
  String get capabilityImageGen => 'Image generation';

  @override
  String get capabilityStructuredJson => 'Structured JSON';

  @override
  String get capabilityStreaming => 'Streaming';

  @override
  String get sourcesTab => 'Sources';

  @override
  String get chatTab => 'Chat';

  @override
  String get studioTab => 'Studio';

  @override
  String get notesAndCitations => 'Notes & citations';

  @override
  String get pinnedNotesEmpty => 'No pinned notes yet.';

  @override
  String get studioComingSoon => 'Studio artifacts will appear here.';

  @override
  String get noSources => 'No sources yet. Add a file, pasted text, or a URL.';

  @override
  String get addSource => 'Add source';

  @override
  String get addFile => 'Add file';

  @override
  String get addPastedText => 'Paste text';

  @override
  String get addUrl => 'Add URL';

  @override
  String get pasteTitleLabel => 'Title';

  @override
  String get pasteTextLabel => 'Text';

  @override
  String get urlLabel => 'URL';

  @override
  String get sourceStatusQueued => 'Queued';

  @override
  String get sourceStatusParsing => 'Parsing';

  @override
  String get sourceStatusIndexed => 'Indexed';

  @override
  String get sourceStatusNeedsOcr => 'Needs OCR';

  @override
  String get sourceStatusFailed => 'Failed';

  @override
  String get deleteSourceTitle => 'Delete source?';

  @override
  String deleteSourceMessage(String title) {
    return 'Delete \"$title\" and its indexed chunks?';
  }

  @override
  String pageCountLabel(int count) {
    return '$count pages';
  }

  @override
  String get chatEmpty =>
      'Ask a question grounded in this notebook\'s sources.';

  @override
  String get askPlaceholder => 'Ask about your sources…';

  @override
  String get send => 'Send';

  @override
  String get citationInspectorTitle => 'Citation';

  @override
  String get sourceLabel => 'Source';

  @override
  String get locatorLabel => 'Location';

  @override
  String get quoteLabel => 'Quote';

  @override
  String get switchModelTitle => 'Switch model profile';

  @override
  String get noModelsAvailable => 'No enabled profiles available.';

  @override
  String get errorTurnTitle => 'Something went wrong';

  @override
  String get errorTurnRetry => 'Retry';

  @override
  String get errorTurnContinue => 'Continue';

  @override
  String get errorTurnSwitchModel => 'Switch Model';

  @override
  String get errorNoByokProfile =>
      'Add and enable an AI profile in settings first.';

  @override
  String get errorInvalidApiKey => 'The API key was rejected.';

  @override
  String get errorNetwork => 'Network request failed.';

  @override
  String get errorRateLimited => 'Rate limit reached. Try again shortly.';

  @override
  String get errorCancelled => 'Request cancelled.';

  @override
  String get errorCapabilityUnavailable =>
      'The selected model does not support this capability.';

  @override
  String get errorSourceTooLarge => 'The source exceeds the size limit.';

  @override
  String get errorPdfEncrypted => 'The PDF is encrypted or unreadable.';

  @override
  String get errorDocxInvalid => 'The DOCX file could not be parsed.';

  @override
  String get errorUnsupportedType => 'This file type is not supported.';

  @override
  String get errorFileReadFailed => 'The file could not be read.';

  @override
  String get errorEmptySource => 'No text was found in this source.';

  @override
  String get errorInvalidUrl => 'The URL is not valid.';

  @override
  String get errorSttUnavailable =>
      'Speech-to-text is not available for the active profile.';

  @override
  String get errorVisionUnavailable =>
      'Vision extraction is not available for the active profile.';

  @override
  String get errorParseFailed => 'The source could not be parsed.';

  @override
  String get errorMissingBaseUrl => 'The profile has no base URL.';

  @override
  String get errorEmptyResponse => 'The model returned an empty answer.';

  @override
  String get errorUnknown => 'Unexpected error.';

  @override
  String get errorHttp => 'The model provider returned an error.';

  @override
  String errorCapabilityLabelMissing(String capability) {
    return 'Missing capability: $capability';
  }

  @override
  String get errorNoSources => 'Add at least one indexed source first.';

  @override
  String get studioTitle => 'Study Studio';

  @override
  String get studioEmpty =>
      'Generate a summary, study guide, flashcards, or quiz from this notebook\'s sources.';

  @override
  String get createNote => 'New note';

  @override
  String get generateSummary => 'Summary';

  @override
  String get generateStudyGuide => 'Study guide';

  @override
  String get generateOutline => 'Concept outline';

  @override
  String get generateFlashcards => 'Flashcards';

  @override
  String get generateQuizMcq => 'Quiz (multiple choice)';

  @override
  String get generateQuizTrueFalse => 'Quiz (true/false)';

  @override
  String get generating => 'Generating…';

  @override
  String get noteTitleLabel => 'Note title';

  @override
  String get noteContentLabel => 'Note';

  @override
  String get pinNote => 'Pin note';

  @override
  String get unpinNote => 'Unpin note';

  @override
  String get deleteArtifactTitle => 'Delete item?';

  @override
  String deleteArtifactMessage(String title) {
    return 'Delete \"$title\"?';
  }

  @override
  String get exportMarkdown => 'Export Markdown';

  @override
  String get exportPdf => 'Export PDF';

  @override
  String get artifactTypeNote => 'Note';

  @override
  String get artifactTypeSummary => 'Summary';

  @override
  String get artifactTypeFlashcards => 'Flashcards';

  @override
  String get artifactTypeQuiz => 'Quiz';

  @override
  String get artifactTypeImage => 'Image';

  @override
  String get artifactTypeAudio => 'Audio';

  @override
  String get artifactTypeWhiteboard => 'Whiteboard';

  @override
  String get quizCheckAnswer => 'Check answer';

  @override
  String get quizCorrect => 'Correct';

  @override
  String get quizIncorrect => 'Incorrect';

  @override
  String get quizTrue => 'True';

  @override
  String get quizFalse => 'False';

  @override
  String get generateAudioMonologue => 'Audio overview (monologue)';

  @override
  String get generateAudioDialogue => 'Audio overview (dialogue)';

  @override
  String get generateWhiteboard => 'Whiteboard timeline';

  @override
  String get generateVisual => 'Visual diagram';

  @override
  String get visualModeImage => 'Image';

  @override
  String get visualModeMermaid => 'Mermaid diagram';

  @override
  String get visualModeSvg => 'SVG diagram';

  @override
  String get visualExport => 'Export visual';

  @override
  String get visualExportSvg => 'Export SVG';

  @override
  String get visualLoadFailed => 'Could not load visual.';

  @override
  String get visualExportFailed => 'Could not export visual.';

  @override
  String get audioModeMonologue => 'Monologue';

  @override
  String get audioModeDialogue => 'Dialogue';

  @override
  String get audioPlay => 'Play';

  @override
  String get audioPause => 'Pause';

  @override
  String get audioPrevious => 'Previous segment';

  @override
  String get audioNext => 'Next segment';

  @override
  String get audioSpeedLabel => 'Speed';

  @override
  String get audioLocalEngine => 'Device voice';

  @override
  String get audioByokEngine => 'BYOK audio';

  @override
  String get audioFallbackNotice =>
      'BYOK audio unavailable; using device voice.';

  @override
  String get audioPlaybackFailed => 'Audio playback failed.';

  @override
  String whiteboardStepLabel(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get whiteboardStepBack => 'Previous step';

  @override
  String get whiteboardStepForward => 'Next step';

  @override
  String get whiteboardAudioSync => 'Sync voice';

  @override
  String get whiteboardExport => 'Export whiteboard';

  @override
  String get whiteboardExportPng => 'Export PNG';

  @override
  String get whiteboardExportPdf => 'Export PDF';

  @override
  String get whiteboardExportFailed => 'Could not export whiteboard.';

  @override
  String get backupExport => 'Export backup';

  @override
  String get backupImport => 'Import backup';

  @override
  String get backupExportSuccess => 'Backup saved.';

  @override
  String get backupImportSuccess => 'Backup restored.';

  @override
  String get backupImportFailed => 'Could not import the backup file.';

  @override
  String get backupImportTitle => 'Import backup?';

  @override
  String get backupImportMessage =>
      'Existing data with matching IDs will be replaced. API keys are never included in backups.';

  @override
  String get newChat => 'New chat';

  @override
  String get agentChat => 'Agent Chat';

  @override
  String get notebooksStudyHub => 'Notebooks (Study Hub)';

  @override
  String get exportedFiles => 'Exported Files';

  @override
  String get recentConversations => 'Recent Conversations';

  @override
  String get noRecentChats => 'No recent chats yet';

  @override
  String get mcpServers => 'MCP Servers';

  @override
  String get byokAndModels => 'BYOK & Models';

  @override
  String get renameChat => 'Rename chat';

  @override
  String get deleteChatTitle => 'Delete chat?';

  @override
  String deleteChatMessage(String title) {
    return 'Delete \"$title\"?';
  }

  @override
  String get chatTitleLabel => 'Chat title';

  @override
  String get openMenu => 'Open menu';

  @override
  String get backAction => 'Back';

  @override
  String get assistantEmptyTitle => 'How can I help you today?';

  @override
  String get assistantEmptyHint =>
      'Ask anything, search the web, summarize links, or generate files.';

  @override
  String get assistantPlaceholder => 'Message Qubit-agent…';

  @override
  String get groundingSourcesOnly => 'Sources Only';

  @override
  String get groundingHybrid => 'Hybrid (Sources + Web)';

  @override
  String get groundingFree => 'Free Chat';

  @override
  String get notebookChatEmpty =>
      'Ask a question grounded in this notebook\'s sources.';

  @override
  String get toolRunning => 'Running';

  @override
  String get toolCompleted => 'Completed';

  @override
  String get toolFailed => 'Failed';

  @override
  String get toolNoDetails => 'No details available.';

  @override
  String get toolOpenFile => 'Open File';

  @override
  String get openFailed => 'Could not open the file.';

  @override
  String get toolWebSearch => 'Web Search';

  @override
  String get toolLinkExtractor => 'Link & Media Extractor';

  @override
  String get toolFileExporter => 'File Generator & Exporter';

  @override
  String get confirmToolTitle => 'Confirm tool action';

  @override
  String confirmToolMessage(String tool, String args) {
    return 'Allow \"$tool\" to run with these arguments?\n$args';
  }

  @override
  String get confirmToolRun => 'Run';

  @override
  String get webSearchEndpointLabel => 'Web search endpoint';

  @override
  String get webSearchKeyLabel => 'Web search API key (optional)';

  @override
  String get webSearchKeyStoredHint =>
      'A key is stored securely. Leave blank to keep it.';

  @override
  String get webSearchClearKey => 'Clear stored key';

  @override
  String get exportDirectoryLabel => 'External export folder';

  @override
  String get exportDirectoryNotSet => 'No folder selected';

  @override
  String get chooseFolder => 'Choose folder';

  @override
  String get resetFolder => 'Reset';

  @override
  String get errorExportDirectoryNotSet =>
      'Choose an export folder in Settings first.';

  @override
  String get errorExportWriteFailed => 'Could not write the exported file.';

  @override
  String get errorExportAudioUnavailable =>
      'Audio export needs a BYOK profile with text-to-speech and an audio model.';

  @override
  String get errorWebSearchFailed => 'Web search failed.';

  @override
  String get errorExtractionFailed =>
      'Could not extract content from the link.';

  @override
  String get errorMcpUnreachable =>
      'MCP server unreachable. Check the endpoint and connection.';

  @override
  String get errorMcpInvalidArgs => 'Invalid arguments for this tool.';

  @override
  String get errorMcpToolFailed => 'MCP tool call failed.';

  @override
  String get exportedFilesEmpty =>
      'No exported files yet. Export from Studio or Agent Chat.';

  @override
  String get exportSheetTitle => 'Export';

  @override
  String get exportFormatLabel => 'Format';

  @override
  String exportedToast(String path) {
    return 'Exported to $path';
  }

  @override
  String get exporting => 'Exporting…';

  @override
  String get exportFailed => 'Export failed.';

  @override
  String get openAction => 'Open';

  @override
  String get shareAction => 'Share';

  @override
  String get mcpServersTitle => 'MCP Servers';

  @override
  String get mcpServersEmpty => 'No MCP servers configured yet.';

  @override
  String get addMcpServer => 'Add MCP server';

  @override
  String get editMcpServer => 'Edit MCP server';

  @override
  String get mcpNameLabel => 'Name';

  @override
  String get mcpEndpointLabel => 'Endpoint URL';

  @override
  String get mcpTransportLabel => 'Transport';

  @override
  String get mcpTransportHttp => 'HTTP';

  @override
  String get mcpTransportSse => 'SSE';

  @override
  String get mcpTokenLabel => 'Bearer token (optional)';

  @override
  String get mcpTokenStoredHint =>
      'A token is stored securely. Leave blank to keep it.';

  @override
  String get mcpClearToken => 'Clear stored token';

  @override
  String get mcpSyncTools => 'Sync tools';

  @override
  String get mcpSyncing => 'Syncing…';

  @override
  String get mcpNoTools => 'No tools discovered.';

  @override
  String get mcpToolsLabel => 'Tools';

  @override
  String get mcpSyncFailed => 'Could not sync tools from the server.';

  @override
  String get deleteServerTitle => 'Delete server?';

  @override
  String deleteServerMessage(String name) {
    return 'Delete \"$name\" and its stored token?';
  }

  @override
  String get mcpDescription =>
      'Connect remote MCP servers to discover tools. Tokens stay in secure storage.';

  @override
  String get mcpNeedSync => 'Sync tools to see them here.';

  @override
  String get exportingPrimary => 'Export as HTML';

  @override
  String get markdownLabel => 'Markdown';

  @override
  String get deleteMcpServer => 'Delete server';

  @override
  String get actionDelete => 'Delete';

  @override
  String get skip => 'Skip';
}
