import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Qubit Agent'**
  String get appTitle;

  /// No description provided for @notebooksTitle.
  ///
  /// In en, this message translates to:
  /// **'Notebooks'**
  String get notebooksTitle;

  /// No description provided for @emptyNotebooks.
  ///
  /// In en, this message translates to:
  /// **'No notebooks yet. Create your first notebook to get started.'**
  String get emptyNotebooks;

  /// No description provided for @searchNotebooks.
  ///
  /// In en, this message translates to:
  /// **'Search notebooks'**
  String get searchNotebooks;

  /// No description provided for @newNotebook.
  ///
  /// In en, this message translates to:
  /// **'New notebook'**
  String get newNotebook;

  /// No description provided for @notebookTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get notebookTitleLabel;

  /// No description provided for @notebookDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get notebookDescriptionLabel;

  /// No description provided for @sourcesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} sources'**
  String sourcesCount(int count);

  /// No description provided for @updatedDate.
  ///
  /// In en, this message translates to:
  /// **'Updated {date}'**
  String updatedDate(String date);

  /// No description provided for @deleteNotebookTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete notebook?'**
  String get deleteNotebookTitle;

  /// No description provided for @deleteNotebookMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\" and all its sources and chats?'**
  String deleteNotebookMessage(String title);

  /// No description provided for @archiveNotebook.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archiveNotebook;

  /// No description provided for @unarchiveNotebook.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get unarchiveNotebook;

  /// No description provided for @notebookActions.
  ///
  /// In en, this message translates to:
  /// **'Notebook actions'**
  String get notebookActions;

  /// No description provided for @notebookNotFound.
  ///
  /// In en, this message translates to:
  /// **'Notebook not found'**
  String get notebookNotFound;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'No notebooks match your search.'**
  String get noMatches;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageArabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get languageArabic;

  /// No description provided for @fallbackRoutingLabel.
  ///
  /// In en, this message translates to:
  /// **'Fallback routing'**
  String get fallbackRoutingLabel;

  /// No description provided for @fallbackRoutingDescription.
  ///
  /// In en, this message translates to:
  /// **'Try other enabled profiles when the active one fails or lacks a capability.'**
  String get fallbackRoutingDescription;

  /// No description provided for @byokSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Profiles (BYOK)'**
  String get byokSettingsTitle;

  /// No description provided for @byokDescription.
  ///
  /// In en, this message translates to:
  /// **'API keys are stored only in the device secure storage and are never included in backups.'**
  String get byokDescription;

  /// No description provided for @addProfile.
  ///
  /// In en, this message translates to:
  /// **'Add profile'**
  String get addProfile;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// No description provided for @noProfiles.
  ///
  /// In en, this message translates to:
  /// **'No AI profiles yet. Add a profile to start chatting.'**
  String get noProfiles;

  /// No description provided for @displayNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayNameLabel;

  /// No description provided for @providerLabel.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get providerLabel;

  /// No description provided for @baseUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Base URL'**
  String get baseUrlLabel;

  /// No description provided for @textModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Text model'**
  String get textModelLabel;

  /// No description provided for @visionModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Vision model (optional)'**
  String get visionModelLabel;

  /// No description provided for @imageModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Image model (optional)'**
  String get imageModelLabel;

  /// No description provided for @audioModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Audio model (optional)'**
  String get audioModelLabel;

  /// No description provided for @apiKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get apiKeyLabel;

  /// No description provided for @apiKeyStoredHint.
  ///
  /// In en, this message translates to:
  /// **'A key is already stored. Leave blank to keep it.'**
  String get apiKeyStoredHint;

  /// No description provided for @clearApiKey.
  ///
  /// In en, this message translates to:
  /// **'Clear stored key'**
  String get clearApiKey;

  /// No description provided for @capabilitiesLabel.
  ///
  /// In en, this message translates to:
  /// **'Capabilities'**
  String get capabilitiesLabel;

  /// No description provided for @enabledLabel.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabledLabel;

  /// No description provided for @setActiveProfile.
  ///
  /// In en, this message translates to:
  /// **'Use this profile'**
  String get setActiveProfile;

  /// No description provided for @activeProfileBadge.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeProfileBadge;

  /// No description provided for @validateKey.
  ///
  /// In en, this message translates to:
  /// **'Validate key'**
  String get validateKey;

  /// No description provided for @fetchModels.
  ///
  /// In en, this message translates to:
  /// **'Fetch models'**
  String get fetchModels;

  /// No description provided for @fetchingModels.
  ///
  /// In en, this message translates to:
  /// **'Fetching models…'**
  String get fetchingModels;

  /// No description provided for @fetchModelsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch models.'**
  String get fetchModelsFailed;

  /// No description provided for @selectModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Select model'**
  String get selectModelTitle;

  /// No description provided for @noModelsReturned.
  ///
  /// In en, this message translates to:
  /// **'The provider returned no models.'**
  String get noModelsReturned;

  /// No description provided for @selectModelHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a model to use it as the text model.'**
  String get selectModelHint;

  /// No description provided for @keyValid.
  ///
  /// In en, this message translates to:
  /// **'Key is valid'**
  String get keyValid;

  /// No description provided for @keyInvalid.
  ///
  /// In en, this message translates to:
  /// **'Key validation failed'**
  String get keyInvalid;

  /// No description provided for @deleteProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete profile?'**
  String get deleteProfileTitle;

  /// No description provided for @deleteProfileMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\" and its stored API key?'**
  String deleteProfileMessage(String name);

  /// No description provided for @capabilityText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get capabilityText;

  /// No description provided for @capabilityVision.
  ///
  /// In en, this message translates to:
  /// **'Vision'**
  String get capabilityVision;

  /// No description provided for @capabilityPdfNative.
  ///
  /// In en, this message translates to:
  /// **'PDF native'**
  String get capabilityPdfNative;

  /// No description provided for @capabilityAudioTts.
  ///
  /// In en, this message translates to:
  /// **'Audio TTS'**
  String get capabilityAudioTts;

  /// No description provided for @capabilityAudioStt.
  ///
  /// In en, this message translates to:
  /// **'Audio STT'**
  String get capabilityAudioStt;

  /// No description provided for @capabilityImageGen.
  ///
  /// In en, this message translates to:
  /// **'Image generation'**
  String get capabilityImageGen;

  /// No description provided for @capabilityStructuredJson.
  ///
  /// In en, this message translates to:
  /// **'Structured JSON'**
  String get capabilityStructuredJson;

  /// No description provided for @capabilityStreaming.
  ///
  /// In en, this message translates to:
  /// **'Streaming'**
  String get capabilityStreaming;

  /// No description provided for @sourcesTab.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get sourcesTab;

  /// No description provided for @chatTab.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chatTab;

  /// No description provided for @studioTab.
  ///
  /// In en, this message translates to:
  /// **'Studio'**
  String get studioTab;

  /// No description provided for @notesAndCitations.
  ///
  /// In en, this message translates to:
  /// **'Notes & citations'**
  String get notesAndCitations;

  /// No description provided for @pinnedNotesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No pinned notes yet.'**
  String get pinnedNotesEmpty;

  /// No description provided for @studioComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Studio artifacts will appear here.'**
  String get studioComingSoon;

  /// No description provided for @noSources.
  ///
  /// In en, this message translates to:
  /// **'No sources yet. Add a file, pasted text, or a URL.'**
  String get noSources;

  /// No description provided for @addSource.
  ///
  /// In en, this message translates to:
  /// **'Add source'**
  String get addSource;

  /// No description provided for @addFile.
  ///
  /// In en, this message translates to:
  /// **'Add file'**
  String get addFile;

  /// No description provided for @addPastedText.
  ///
  /// In en, this message translates to:
  /// **'Paste text'**
  String get addPastedText;

  /// No description provided for @addUrl.
  ///
  /// In en, this message translates to:
  /// **'Add URL'**
  String get addUrl;

  /// No description provided for @pasteTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get pasteTitleLabel;

  /// No description provided for @pasteTextLabel.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get pasteTextLabel;

  /// No description provided for @urlLabel.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get urlLabel;

  /// No description provided for @sourceStatusQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get sourceStatusQueued;

  /// No description provided for @sourceStatusParsing.
  ///
  /// In en, this message translates to:
  /// **'Parsing'**
  String get sourceStatusParsing;

  /// No description provided for @sourceStatusIndexed.
  ///
  /// In en, this message translates to:
  /// **'Indexed'**
  String get sourceStatusIndexed;

  /// No description provided for @sourceStatusNeedsOcr.
  ///
  /// In en, this message translates to:
  /// **'Needs OCR'**
  String get sourceStatusNeedsOcr;

  /// No description provided for @sourceStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get sourceStatusFailed;

  /// No description provided for @deleteSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete source?'**
  String get deleteSourceTitle;

  /// No description provided for @deleteSourceMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\" and its indexed chunks?'**
  String deleteSourceMessage(String title);

  /// No description provided for @pageCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} pages'**
  String pageCountLabel(int count);

  /// No description provided for @chatEmpty.
  ///
  /// In en, this message translates to:
  /// **'Ask a question grounded in this notebook\'s sources.'**
  String get chatEmpty;

  /// No description provided for @askPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Ask about your sources…'**
  String get askPlaceholder;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @citationInspectorTitle.
  ///
  /// In en, this message translates to:
  /// **'Citation'**
  String get citationInspectorTitle;

  /// No description provided for @sourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get sourceLabel;

  /// No description provided for @locatorLabel.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get locatorLabel;

  /// No description provided for @quoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get quoteLabel;

  /// No description provided for @switchModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch model profile'**
  String get switchModelTitle;

  /// No description provided for @noModelsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No enabled profiles available.'**
  String get noModelsAvailable;

  /// No description provided for @errorTurnTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTurnTitle;

  /// No description provided for @errorTurnRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get errorTurnRetry;

  /// No description provided for @errorTurnContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get errorTurnContinue;

  /// No description provided for @errorTurnSwitchModel.
  ///
  /// In en, this message translates to:
  /// **'Switch Model'**
  String get errorTurnSwitchModel;

  /// No description provided for @checkKeyAction.
  ///
  /// In en, this message translates to:
  /// **'Check API key'**
  String get checkKeyAction;

  /// No description provided for @errorNoByokProfile.
  ///
  /// In en, this message translates to:
  /// **'Add and enable an AI profile in settings first.'**
  String get errorNoByokProfile;

  /// No description provided for @errorInvalidApiKey.
  ///
  /// In en, this message translates to:
  /// **'The API key was rejected.'**
  String get errorInvalidApiKey;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network request failed.'**
  String get errorNetwork;

  /// No description provided for @errorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Rate limit reached. Try again shortly.'**
  String get errorRateLimited;

  /// No description provided for @errorCancelled.
  ///
  /// In en, this message translates to:
  /// **'Request cancelled.'**
  String get errorCancelled;

  /// No description provided for @errorCapabilityUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The selected model does not support this capability.'**
  String get errorCapabilityUnavailable;

  /// No description provided for @errorSourceTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The source exceeds the size limit.'**
  String get errorSourceTooLarge;

  /// No description provided for @errorPdfEncrypted.
  ///
  /// In en, this message translates to:
  /// **'The PDF is encrypted or unreadable.'**
  String get errorPdfEncrypted;

  /// No description provided for @errorDocxInvalid.
  ///
  /// In en, this message translates to:
  /// **'The DOCX file could not be parsed.'**
  String get errorDocxInvalid;

  /// No description provided for @errorUnsupportedType.
  ///
  /// In en, this message translates to:
  /// **'This file type is not supported.'**
  String get errorUnsupportedType;

  /// No description provided for @errorFileReadFailed.
  ///
  /// In en, this message translates to:
  /// **'The file could not be read.'**
  String get errorFileReadFailed;

  /// No description provided for @errorEmptySource.
  ///
  /// In en, this message translates to:
  /// **'No text was found in this source.'**
  String get errorEmptySource;

  /// No description provided for @errorInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'The URL is not valid.'**
  String get errorInvalidUrl;

  /// No description provided for @errorSttUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Speech-to-text is not available for the active profile.'**
  String get errorSttUnavailable;

  /// No description provided for @errorVisionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Vision extraction is not available for the active profile.'**
  String get errorVisionUnavailable;

  /// No description provided for @errorParseFailed.
  ///
  /// In en, this message translates to:
  /// **'The source could not be parsed.'**
  String get errorParseFailed;

  /// No description provided for @errorMissingBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'The profile has no base URL.'**
  String get errorMissingBaseUrl;

  /// No description provided for @errorEmptyResponse.
  ///
  /// In en, this message translates to:
  /// **'The model returned an empty answer.'**
  String get errorEmptyResponse;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error.'**
  String get errorUnknown;

  /// No description provided for @errorHttp.
  ///
  /// In en, this message translates to:
  /// **'The model provider returned an error.'**
  String get errorHttp;

  /// No description provided for @errorCapabilityLabelMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing capability: {capability}'**
  String errorCapabilityLabelMissing(String capability);

  /// No description provided for @errorNoSources.
  ///
  /// In en, this message translates to:
  /// **'Add at least one indexed source first.'**
  String get errorNoSources;

  /// No description provided for @studioTitle.
  ///
  /// In en, this message translates to:
  /// **'Study Studio'**
  String get studioTitle;

  /// No description provided for @studioEmpty.
  ///
  /// In en, this message translates to:
  /// **'Generate a summary, study guide, flashcards, or quiz from this notebook\'s sources.'**
  String get studioEmpty;

  /// No description provided for @createNote.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get createNote;

  /// No description provided for @generateSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get generateSummary;

  /// No description provided for @generateStudyGuide.
  ///
  /// In en, this message translates to:
  /// **'Study guide'**
  String get generateStudyGuide;

  /// No description provided for @generateOutline.
  ///
  /// In en, this message translates to:
  /// **'Concept outline'**
  String get generateOutline;

  /// No description provided for @generateFlashcards.
  ///
  /// In en, this message translates to:
  /// **'Flashcards'**
  String get generateFlashcards;

  /// No description provided for @generateQuizMcq.
  ///
  /// In en, this message translates to:
  /// **'Quiz (multiple choice)'**
  String get generateQuizMcq;

  /// No description provided for @generateQuizTrueFalse.
  ///
  /// In en, this message translates to:
  /// **'Quiz (true/false)'**
  String get generateQuizTrueFalse;

  /// No description provided for @generating.
  ///
  /// In en, this message translates to:
  /// **'Generating…'**
  String get generating;

  /// No description provided for @noteTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Note title'**
  String get noteTitleLabel;

  /// No description provided for @noteContentLabel.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get noteContentLabel;

  /// No description provided for @pinNote.
  ///
  /// In en, this message translates to:
  /// **'Pin note'**
  String get pinNote;

  /// No description provided for @unpinNote.
  ///
  /// In en, this message translates to:
  /// **'Unpin note'**
  String get unpinNote;

  /// No description provided for @deleteArtifactTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete item?'**
  String get deleteArtifactTitle;

  /// No description provided for @deleteArtifactMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\"?'**
  String deleteArtifactMessage(String title);

  /// No description provided for @exportMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Export Markdown'**
  String get exportMarkdown;

  /// No description provided for @exportPdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get exportPdf;

  /// No description provided for @artifactTypeNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get artifactTypeNote;

  /// No description provided for @artifactTypeSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get artifactTypeSummary;

  /// No description provided for @artifactTypeFlashcards.
  ///
  /// In en, this message translates to:
  /// **'Flashcards'**
  String get artifactTypeFlashcards;

  /// No description provided for @artifactTypeQuiz.
  ///
  /// In en, this message translates to:
  /// **'Quiz'**
  String get artifactTypeQuiz;

  /// No description provided for @artifactTypeImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get artifactTypeImage;

  /// No description provided for @artifactTypeAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get artifactTypeAudio;

  /// No description provided for @artifactTypeWhiteboard.
  ///
  /// In en, this message translates to:
  /// **'Whiteboard'**
  String get artifactTypeWhiteboard;

  /// No description provided for @quizCheckAnswer.
  ///
  /// In en, this message translates to:
  /// **'Check answer'**
  String get quizCheckAnswer;

  /// No description provided for @quizCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get quizCorrect;

  /// No description provided for @quizIncorrect.
  ///
  /// In en, this message translates to:
  /// **'Incorrect'**
  String get quizIncorrect;

  /// No description provided for @quizTrue.
  ///
  /// In en, this message translates to:
  /// **'True'**
  String get quizTrue;

  /// No description provided for @quizFalse.
  ///
  /// In en, this message translates to:
  /// **'False'**
  String get quizFalse;

  /// No description provided for @generateAudioMonologue.
  ///
  /// In en, this message translates to:
  /// **'Audio overview (monologue)'**
  String get generateAudioMonologue;

  /// No description provided for @generateAudioDialogue.
  ///
  /// In en, this message translates to:
  /// **'Audio overview (dialogue)'**
  String get generateAudioDialogue;

  /// No description provided for @generateWhiteboard.
  ///
  /// In en, this message translates to:
  /// **'Whiteboard timeline'**
  String get generateWhiteboard;

  /// No description provided for @generateVisual.
  ///
  /// In en, this message translates to:
  /// **'Visual diagram'**
  String get generateVisual;

  /// No description provided for @visualModeImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get visualModeImage;

  /// No description provided for @visualModeMermaid.
  ///
  /// In en, this message translates to:
  /// **'Mermaid diagram'**
  String get visualModeMermaid;

  /// No description provided for @visualModeSvg.
  ///
  /// In en, this message translates to:
  /// **'SVG diagram'**
  String get visualModeSvg;

  /// No description provided for @visualExport.
  ///
  /// In en, this message translates to:
  /// **'Export visual'**
  String get visualExport;

  /// No description provided for @visualExportSvg.
  ///
  /// In en, this message translates to:
  /// **'Export SVG'**
  String get visualExportSvg;

  /// No description provided for @visualLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load visual.'**
  String get visualLoadFailed;

  /// No description provided for @visualExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export visual.'**
  String get visualExportFailed;

  /// No description provided for @audioModeMonologue.
  ///
  /// In en, this message translates to:
  /// **'Monologue'**
  String get audioModeMonologue;

  /// No description provided for @audioModeDialogue.
  ///
  /// In en, this message translates to:
  /// **'Dialogue'**
  String get audioModeDialogue;

  /// No description provided for @audioPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get audioPlay;

  /// No description provided for @audioPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get audioPause;

  /// No description provided for @audioPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous segment'**
  String get audioPrevious;

  /// No description provided for @audioNext.
  ///
  /// In en, this message translates to:
  /// **'Next segment'**
  String get audioNext;

  /// No description provided for @audioSpeedLabel.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get audioSpeedLabel;

  /// No description provided for @audioLocalEngine.
  ///
  /// In en, this message translates to:
  /// **'Device voice'**
  String get audioLocalEngine;

  /// No description provided for @audioByokEngine.
  ///
  /// In en, this message translates to:
  /// **'BYOK audio'**
  String get audioByokEngine;

  /// No description provided for @audioFallbackNotice.
  ///
  /// In en, this message translates to:
  /// **'BYOK audio unavailable; using device voice.'**
  String get audioFallbackNotice;

  /// No description provided for @audioPlaybackFailed.
  ///
  /// In en, this message translates to:
  /// **'Audio playback failed.'**
  String get audioPlaybackFailed;

  /// No description provided for @whiteboardStepLabel.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String whiteboardStepLabel(int current, int total);

  /// No description provided for @whiteboardStepBack.
  ///
  /// In en, this message translates to:
  /// **'Previous step'**
  String get whiteboardStepBack;

  /// No description provided for @whiteboardStepForward.
  ///
  /// In en, this message translates to:
  /// **'Next step'**
  String get whiteboardStepForward;

  /// No description provided for @whiteboardAudioSync.
  ///
  /// In en, this message translates to:
  /// **'Sync voice'**
  String get whiteboardAudioSync;

  /// No description provided for @whiteboardExport.
  ///
  /// In en, this message translates to:
  /// **'Export whiteboard'**
  String get whiteboardExport;

  /// No description provided for @whiteboardExportPng.
  ///
  /// In en, this message translates to:
  /// **'Export PNG'**
  String get whiteboardExportPng;

  /// No description provided for @whiteboardExportPdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get whiteboardExportPdf;

  /// No description provided for @whiteboardExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export whiteboard.'**
  String get whiteboardExportFailed;

  /// No description provided for @backupExport.
  ///
  /// In en, this message translates to:
  /// **'Export backup'**
  String get backupExport;

  /// No description provided for @backupImport.
  ///
  /// In en, this message translates to:
  /// **'Import backup'**
  String get backupImport;

  /// No description provided for @backupExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup saved.'**
  String get backupExportSuccess;

  /// No description provided for @backupImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup restored.'**
  String get backupImportSuccess;

  /// No description provided for @backupImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import the backup file.'**
  String get backupImportFailed;

  /// No description provided for @backupImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import backup?'**
  String get backupImportTitle;

  /// No description provided for @backupImportMessage.
  ///
  /// In en, this message translates to:
  /// **'Existing data with matching IDs will be replaced. API keys are never included in backups.'**
  String get backupImportMessage;

  /// No description provided for @newChat.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get newChat;

  /// No description provided for @agentChat.
  ///
  /// In en, this message translates to:
  /// **'Agent Chat'**
  String get agentChat;

  /// No description provided for @notebooksStudyHub.
  ///
  /// In en, this message translates to:
  /// **'Notebooks (Study Hub)'**
  String get notebooksStudyHub;

  /// No description provided for @exportedFiles.
  ///
  /// In en, this message translates to:
  /// **'Exported Files'**
  String get exportedFiles;

  /// No description provided for @recentConversations.
  ///
  /// In en, this message translates to:
  /// **'Recent Conversations'**
  String get recentConversations;

  /// No description provided for @noRecentChats.
  ///
  /// In en, this message translates to:
  /// **'No recent chats yet'**
  String get noRecentChats;

  /// No description provided for @mcpServers.
  ///
  /// In en, this message translates to:
  /// **'MCP Servers'**
  String get mcpServers;

  /// No description provided for @byokAndModels.
  ///
  /// In en, this message translates to:
  /// **'BYOK & Models'**
  String get byokAndModels;

  /// No description provided for @renameChat.
  ///
  /// In en, this message translates to:
  /// **'Rename chat'**
  String get renameChat;

  /// No description provided for @deleteChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete chat?'**
  String get deleteChatTitle;

  /// No description provided for @deleteChatMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\"?'**
  String deleteChatMessage(String title);

  /// No description provided for @chatTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Chat title'**
  String get chatTitleLabel;

  /// No description provided for @openMenu.
  ///
  /// In en, this message translates to:
  /// **'Open menu'**
  String get openMenu;

  /// No description provided for @backAction.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get backAction;

  /// No description provided for @assistantEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'How can I help you today?'**
  String get assistantEmptyTitle;

  /// No description provided for @assistantEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Ask anything, search the web, summarize links, or generate files.'**
  String get assistantEmptyHint;

  /// No description provided for @assistantPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Message Qubit-agent…'**
  String get assistantPlaceholder;

  /// No description provided for @groundingSourcesOnly.
  ///
  /// In en, this message translates to:
  /// **'Sources Only'**
  String get groundingSourcesOnly;

  /// No description provided for @groundingHybrid.
  ///
  /// In en, this message translates to:
  /// **'Hybrid (Sources + Web)'**
  String get groundingHybrid;

  /// No description provided for @groundingFree.
  ///
  /// In en, this message translates to:
  /// **'Free Chat'**
  String get groundingFree;

  /// No description provided for @notebookChatEmpty.
  ///
  /// In en, this message translates to:
  /// **'Ask a question grounded in this notebook\'s sources.'**
  String get notebookChatEmpty;

  /// No description provided for @toolRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get toolRunning;

  /// No description provided for @toolCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get toolCompleted;

  /// No description provided for @toolFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get toolFailed;

  /// No description provided for @toolNoDetails.
  ///
  /// In en, this message translates to:
  /// **'No details available.'**
  String get toolNoDetails;

  /// No description provided for @toolOpenFile.
  ///
  /// In en, this message translates to:
  /// **'Open File'**
  String get toolOpenFile;

  /// No description provided for @openFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file.'**
  String get openFailed;

  /// No description provided for @toolWebSearch.
  ///
  /// In en, this message translates to:
  /// **'Web Search'**
  String get toolWebSearch;

  /// No description provided for @toolLinkExtractor.
  ///
  /// In en, this message translates to:
  /// **'Link & Media Extractor'**
  String get toolLinkExtractor;

  /// No description provided for @toolFileExporter.
  ///
  /// In en, this message translates to:
  /// **'File Generator & Exporter'**
  String get toolFileExporter;

  /// No description provided for @confirmToolTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm tool action'**
  String get confirmToolTitle;

  /// No description provided for @confirmToolMessage.
  ///
  /// In en, this message translates to:
  /// **'Allow \"{tool}\" to run with these arguments?\n{args}'**
  String confirmToolMessage(String tool, String args);

  /// No description provided for @confirmToolRun.
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get confirmToolRun;

  /// No description provided for @webSearchEndpointLabel.
  ///
  /// In en, this message translates to:
  /// **'Web search endpoint'**
  String get webSearchEndpointLabel;

  /// No description provided for @webSearchKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'Web search API key (optional)'**
  String get webSearchKeyLabel;

  /// No description provided for @webSearchKeyStoredHint.
  ///
  /// In en, this message translates to:
  /// **'A key is stored securely. Leave blank to keep it.'**
  String get webSearchKeyStoredHint;

  /// No description provided for @webSearchClearKey.
  ///
  /// In en, this message translates to:
  /// **'Clear stored key'**
  String get webSearchClearKey;

  /// No description provided for @exportDirectoryLabel.
  ///
  /// In en, this message translates to:
  /// **'External export folder'**
  String get exportDirectoryLabel;

  /// No description provided for @exportDirectoryNotSet.
  ///
  /// In en, this message translates to:
  /// **'No folder selected'**
  String get exportDirectoryNotSet;

  /// No description provided for @chooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get chooseFolder;

  /// No description provided for @resetFolder.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetFolder;

  /// No description provided for @errorExportDirectoryNotSet.
  ///
  /// In en, this message translates to:
  /// **'Choose an export folder in Settings first.'**
  String get errorExportDirectoryNotSet;

  /// No description provided for @errorExportWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not write the exported file.'**
  String get errorExportWriteFailed;

  /// No description provided for @errorExportAudioUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Audio export needs a BYOK profile with text-to-speech and an audio model.'**
  String get errorExportAudioUnavailable;

  /// No description provided for @errorWebSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Web search failed.'**
  String get errorWebSearchFailed;

  /// No description provided for @errorExtractionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not extract content from the link.'**
  String get errorExtractionFailed;

  /// No description provided for @errorMcpUnreachable.
  ///
  /// In en, this message translates to:
  /// **'MCP server unreachable. Check the endpoint and connection.'**
  String get errorMcpUnreachable;

  /// No description provided for @errorMcpInvalidArgs.
  ///
  /// In en, this message translates to:
  /// **'Invalid arguments for this tool.'**
  String get errorMcpInvalidArgs;

  /// No description provided for @errorMcpToolFailed.
  ///
  /// In en, this message translates to:
  /// **'MCP tool call failed.'**
  String get errorMcpToolFailed;

  /// No description provided for @exportedFilesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No exported files yet. Export from Studio or Agent Chat.'**
  String get exportedFilesEmpty;

  /// No description provided for @exportSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportSheetTitle;

  /// No description provided for @exportFormatLabel.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get exportFormatLabel;

  /// No description provided for @exportedToast.
  ///
  /// In en, this message translates to:
  /// **'Exported to {path}'**
  String exportedToast(String path);

  /// No description provided for @exporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting…'**
  String get exporting;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed.'**
  String get exportFailed;

  /// No description provided for @openAction.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openAction;

  /// No description provided for @shareAction.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareAction;

  /// No description provided for @mcpServersTitle.
  ///
  /// In en, this message translates to:
  /// **'MCP Servers'**
  String get mcpServersTitle;

  /// No description provided for @mcpServersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No MCP servers configured yet.'**
  String get mcpServersEmpty;

  /// No description provided for @addMcpServer.
  ///
  /// In en, this message translates to:
  /// **'Add MCP server'**
  String get addMcpServer;

  /// No description provided for @editMcpServer.
  ///
  /// In en, this message translates to:
  /// **'Edit MCP server'**
  String get editMcpServer;

  /// No description provided for @mcpNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get mcpNameLabel;

  /// No description provided for @mcpEndpointLabel.
  ///
  /// In en, this message translates to:
  /// **'Endpoint URL'**
  String get mcpEndpointLabel;

  /// No description provided for @mcpTransportLabel.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get mcpTransportLabel;

  /// No description provided for @mcpTransportHttp.
  ///
  /// In en, this message translates to:
  /// **'HTTP'**
  String get mcpTransportHttp;

  /// No description provided for @mcpTransportSse.
  ///
  /// In en, this message translates to:
  /// **'SSE'**
  String get mcpTransportSse;

  /// No description provided for @mcpTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'Bearer token (optional)'**
  String get mcpTokenLabel;

  /// No description provided for @mcpTokenStoredHint.
  ///
  /// In en, this message translates to:
  /// **'A token is stored securely. Leave blank to keep it.'**
  String get mcpTokenStoredHint;

  /// No description provided for @mcpClearToken.
  ///
  /// In en, this message translates to:
  /// **'Clear stored token'**
  String get mcpClearToken;

  /// No description provided for @mcpSyncTools.
  ///
  /// In en, this message translates to:
  /// **'Sync tools'**
  String get mcpSyncTools;

  /// No description provided for @mcpSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get mcpSyncing;

  /// No description provided for @mcpNoTools.
  ///
  /// In en, this message translates to:
  /// **'No tools discovered.'**
  String get mcpNoTools;

  /// No description provided for @mcpToolsLabel.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get mcpToolsLabel;

  /// No description provided for @mcpSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not sync tools from the server.'**
  String get mcpSyncFailed;

  /// No description provided for @deleteServerTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete server?'**
  String get deleteServerTitle;

  /// No description provided for @deleteServerMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\" and its stored token?'**
  String deleteServerMessage(String name);

  /// No description provided for @mcpDescription.
  ///
  /// In en, this message translates to:
  /// **'Connect remote MCP servers to discover tools. Tokens stay in secure storage.'**
  String get mcpDescription;

  /// No description provided for @mcpNeedSync.
  ///
  /// In en, this message translates to:
  /// **'Sync tools to see them here.'**
  String get mcpNeedSync;

  /// No description provided for @exportingPrimary.
  ///
  /// In en, this message translates to:
  /// **'Export as HTML'**
  String get exportingPrimary;

  /// No description provided for @markdownLabel.
  ///
  /// In en, this message translates to:
  /// **'Markdown'**
  String get markdownLabel;

  /// No description provided for @deleteMcpServer.
  ///
  /// In en, this message translates to:
  /// **'Delete server'**
  String get deleteMcpServer;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @settingsContrast.
  ///
  /// In en, this message translates to:
  /// **'Contrast preset'**
  String get settingsContrast;

  /// No description provided for @contrastObsidian.
  ///
  /// In en, this message translates to:
  /// **'Pure Obsidian Dark'**
  String get contrastObsidian;

  /// No description provided for @contrastCharcoal.
  ///
  /// In en, this message translates to:
  /// **'Soft Charcoal Glass'**
  String get contrastCharcoal;

  /// No description provided for @contrastWhite.
  ///
  /// In en, this message translates to:
  /// **'Pure White Light'**
  String get contrastWhite;

  /// No description provided for @showToolJson.
  ///
  /// In en, this message translates to:
  /// **'Show raw tool JSON'**
  String get showToolJson;

  /// No description provided for @showToolJsonHint.
  ///
  /// In en, this message translates to:
  /// **'Hidden by default. Display raw tool call payloads inside tool cards for debugging.'**
  String get showToolJsonHint;

  /// No description provided for @exportDiagnosticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Export diagnostics'**
  String get exportDiagnosticsTitle;

  /// No description provided for @lastVerificationLabel.
  ///
  /// In en, this message translates to:
  /// **'Last file-write verification'**
  String get lastVerificationLabel;

  /// No description provided for @verifiedStatus.
  ///
  /// In en, this message translates to:
  /// **'Verified on disk'**
  String get verifiedStatus;

  /// No description provided for @failedStatus.
  ///
  /// In en, this message translates to:
  /// **'Verification failed'**
  String get failedStatus;

  /// No description provided for @repairScan.
  ///
  /// In en, this message translates to:
  /// **'Repair missing-file index'**
  String get repairScan;

  /// No description provided for @repairScanResult.
  ///
  /// In en, this message translates to:
  /// **'Checked {checked}: {verified} verified, {removed} missing removed'**
  String repairScanResult(int checked, int verified, int removed);

  /// No description provided for @storageAccessLabel.
  ///
  /// In en, this message translates to:
  /// **'Storage access'**
  String get storageAccessLabel;

  /// No description provided for @copyPath.
  ///
  /// In en, this message translates to:
  /// **'Copy path'**
  String get copyPath;

  /// No description provided for @pathCopied.
  ///
  /// In en, this message translates to:
  /// **'Path copied'**
  String get pathCopied;

  /// No description provided for @revealFolder.
  ///
  /// In en, this message translates to:
  /// **'Reveal folder'**
  String get revealFolder;

  /// No description provided for @errorExportVerifyFailed.
  ///
  /// In en, this message translates to:
  /// **'The exported file could not be verified on disk.'**
  String get errorExportVerifyFailed;

  /// No description provided for @errorExportEmptyFile.
  ///
  /// In en, this message translates to:
  /// **'Nothing was written: the generated file was empty.'**
  String get errorExportEmptyFile;

  /// No description provided for @studioMenuTitle.
  ///
  /// In en, this message translates to:
  /// **'Study Studio actions'**
  String get studioMenuTitle;

  /// No description provided for @studioFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get studioFilterAll;

  /// No description provided for @studioFilterNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get studioFilterNotes;

  /// No description provided for @studioFilterSummaries.
  ///
  /// In en, this message translates to:
  /// **'Summaries'**
  String get studioFilterSummaries;

  /// No description provided for @studioFilterFlashcards.
  ///
  /// In en, this message translates to:
  /// **'Flashcards'**
  String get studioFilterFlashcards;

  /// No description provided for @studioFilterQuiz.
  ///
  /// In en, this message translates to:
  /// **'Quizzes'**
  String get studioFilterQuiz;

  /// No description provided for @studioFilterAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get studioFilterAudio;

  /// No description provided for @studioFilterVisuals.
  ///
  /// In en, this message translates to:
  /// **'Visuals'**
  String get studioFilterVisuals;

  /// No description provided for @flashcardShowAnswer.
  ///
  /// In en, this message translates to:
  /// **'Tap to reveal answer'**
  String get flashcardShowAnswer;

  /// No description provided for @flashcardKnow.
  ///
  /// In en, this message translates to:
  /// **'I know this'**
  String get flashcardKnow;

  /// No description provided for @flashcardReview.
  ///
  /// In en, this message translates to:
  /// **'Review again'**
  String get flashcardReview;

  /// No description provided for @flashcardProgress.
  ///
  /// In en, this message translates to:
  /// **'Card {current} of {total}'**
  String flashcardProgress(int current, int total);

  /// No description provided for @quizScore.
  ///
  /// In en, this message translates to:
  /// **'Score: {score}/{total}'**
  String quizScore(int score, int total);

  /// No description provided for @searchChats.
  ///
  /// In en, this message translates to:
  /// **'Search chats'**
  String get searchChats;

  /// No description provided for @pinChat.
  ///
  /// In en, this message translates to:
  /// **'Pin chat'**
  String get pinChat;

  /// No description provided for @unpinChat.
  ///
  /// In en, this message translates to:
  /// **'Unpin chat'**
  String get unpinChat;

  /// No description provided for @pinnedChats.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get pinnedChats;

  /// No description provided for @retryExport.
  ///
  /// In en, this message translates to:
  /// **'Retry export'**
  String get retryExport;

  /// No description provided for @starterExplainConcept.
  ///
  /// In en, this message translates to:
  /// **'Explain a concept simply'**
  String get starterExplainConcept;

  /// No description provided for @starterDraftPlan.
  ///
  /// In en, this message translates to:
  /// **'Draft a step-by-step plan'**
  String get starterDraftPlan;

  /// No description provided for @starterSummarizeText.
  ///
  /// In en, this message translates to:
  /// **'Summarize text I paste'**
  String get starterSummarizeText;

  /// No description provided for @starterNotebookKeyPoints.
  ///
  /// In en, this message translates to:
  /// **'Key points from my sources'**
  String get starterNotebookKeyPoints;

  /// No description provided for @starterNotebookQuiz.
  ///
  /// In en, this message translates to:
  /// **'Quiz me on this notebook'**
  String get starterNotebookQuiz;

  /// No description provided for @starterNotebookExplain.
  ///
  /// In en, this message translates to:
  /// **'Explain the hardest topic'**
  String get starterNotebookExplain;

  /// No description provided for @agentThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get agentThinking;

  /// No description provided for @agentPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get agentPlanTitle;

  /// No description provided for @copyMessage.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyMessage;

  /// No description provided for @copiedMessage.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copiedMessage;

  /// No description provided for @speakMessage.
  ///
  /// In en, this message translates to:
  /// **'Read aloud'**
  String get speakMessage;

  /// No description provided for @stopSpeaking.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stopSpeaking;

  /// No description provided for @contextMeterLabel.
  ///
  /// In en, this message translates to:
  /// **'Context grounded'**
  String get contextMeterLabel;

  /// No description provided for @contextMeterValue.
  ///
  /// In en, this message translates to:
  /// **'{count} source chunks'**
  String contextMeterValue(int count);

  /// No description provided for @testConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get testConnection;

  /// No description provided for @connectionOk.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connectionOk;

  /// No description provided for @connectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed'**
  String get connectionFailed;

  /// No description provided for @filePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'File preview'**
  String get filePreviewTitle;

  /// No description provided for @missingFileBadge.
  ///
  /// In en, this message translates to:
  /// **'Missing file'**
  String get missingFileBadge;

  /// No description provided for @batchSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get batchSelect;

  /// No description provided for @batchDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get batchDone;

  /// No description provided for @reIndex.
  ///
  /// In en, this message translates to:
  /// **'Re-index'**
  String get reIndex;

  /// No description provided for @removeSelected.
  ///
  /// In en, this message translates to:
  /// **'Remove selected'**
  String get removeSelected;

  /// No description provided for @storagePathLabel.
  ///
  /// In en, this message translates to:
  /// **'Storage path'**
  String get storagePathLabel;

  /// No description provided for @indexedStatus.
  ///
  /// In en, this message translates to:
  /// **'Indexed'**
  String get indexedStatus;

  /// No description provided for @lastExportLabel.
  ///
  /// In en, this message translates to:
  /// **'Last export'**
  String get lastExportLabel;

  /// No description provided for @neverExported.
  ///
  /// In en, this message translates to:
  /// **'Not exported yet'**
  String get neverExported;

  /// No description provided for @sourceIndexing.
  ///
  /// In en, this message translates to:
  /// **'Indexing… {percent}%'**
  String sourceIndexing(int percent);

  /// No description provided for @zoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomIn;

  /// No description provided for @zoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOut;

  /// No description provided for @resetZoom.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetZoom;

  /// No description provided for @notebookHealth.
  ///
  /// In en, this message translates to:
  /// **'Notebook health'**
  String get notebookHealth;

  /// No description provided for @addSourceFirst.
  ///
  /// In en, this message translates to:
  /// **'Add sources to unlock Study Studio.'**
  String get addSourceFirst;

  /// No description provided for @exportedTo.
  ///
  /// In en, this message translates to:
  /// **'Exported and verified: {path}'**
  String exportedTo(String path);

  /// No description provided for @exportVerifiedBadge.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get exportVerifiedBadge;

  /// No description provided for @autoExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Generated, but the automatic file export failed.'**
  String get autoExportFailed;

  /// No description provided for @shareFile.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareFile;

  /// No description provided for @htmlPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get htmlPreview;

  /// No description provided for @closePreview.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closePreview;

  /// No description provided for @audioTranscript.
  ///
  /// In en, this message translates to:
  /// **'Transcript'**
  String get audioTranscript;

  /// No description provided for @markdownWrap.
  ///
  /// In en, this message translates to:
  /// **'Wrap'**
  String get markdownWrap;

  /// No description provided for @markdownNoWrap.
  ///
  /// In en, this message translates to:
  /// **'No wrap'**
  String get markdownNoWrap;

  /// No description provided for @markdownCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get markdownCopy;

  /// No description provided for @markdownCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get markdownCopied;

  /// No description provided for @toolExportAction.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get toolExportAction;

  /// No description provided for @toolOpenAction.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get toolOpenAction;

  /// No description provided for @notebooksArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get notebooksArchived;

  /// No description provided for @activeNotebooks.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeNotebooks;

  /// No description provided for @noApiKeySet.
  ///
  /// In en, this message translates to:
  /// **'No API key'**
  String get noApiKeySet;

  /// No description provided for @apiKeyHealthy.
  ///
  /// In en, this message translates to:
  /// **'Key stored'**
  String get apiKeyHealthy;

  /// No description provided for @latencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Latency'**
  String get latencyLabel;

  /// No description provided for @modelLabel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get modelLabel;

  /// No description provided for @mcpToolCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tools'**
  String mcpToolCount(int count);

  /// No description provided for @mcpConnectionOk.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get mcpConnectionOk;

  /// No description provided for @mcpConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed'**
  String get mcpConnectionFailed;

  /// No description provided for @branchCopy.
  ///
  /// In en, this message translates to:
  /// **'Branch copy'**
  String get branchCopy;

  /// No description provided for @undone.
  ///
  /// In en, this message translates to:
  /// **'Undone'**
  String get undone;

  /// No description provided for @archivedToast.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archivedToast;

  /// No description provided for @deletedToast.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get deletedToast;

  /// No description provided for @sourcePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Source preview'**
  String get sourcePreviewTitle;

  /// No description provided for @sourcePreviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'No indexed content to preview yet.'**
  String get sourcePreviewEmpty;

  /// No description provided for @selectedItems.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedItems(int count);

  /// No description provided for @citationHighlighted.
  ///
  /// In en, this message translates to:
  /// **'Highlighted passage'**
  String get citationHighlighted;

  /// No description provided for @noSourcesForCitation.
  ///
  /// In en, this message translates to:
  /// **'Source preview unavailable'**
  String get noSourcesForCitation;

  /// No description provided for @shortcutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get shortcutsTitle;

  /// No description provided for @shortcutsHint.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+K search · Ctrl+N new chat · Ctrl+/ shortcuts'**
  String get shortcutsHint;

  /// No description provided for @visibleSources.
  ///
  /// In en, this message translates to:
  /// **'Showing {shown} of {total}'**
  String visibleSources(int shown, int total);

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearSearch;

  /// No description provided for @searchingSources.
  ///
  /// In en, this message translates to:
  /// **'Search sources'**
  String get searchingSources;

  /// No description provided for @repairAllVerified.
  ///
  /// In en, this message translates to:
  /// **'All indexed files verified on disk.'**
  String get repairAllVerified;

  /// No description provided for @openInAppPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview in app'**
  String get openInAppPreview;

  /// No description provided for @notebookSlugHint.
  ///
  /// In en, this message translates to:
  /// **'Saved to Documents/QubitAgent/<Notebook>/'**
  String get notebookSlugHint;

  /// No description provided for @todayLabel.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todayLabel;

  /// No description provided for @yesterdayLabel.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterdayLabel;

  /// No description provided for @renameNotebook.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get renameNotebook;

  /// No description provided for @newNoteTitleDefault.
  ///
  /// In en, this message translates to:
  /// **'Untitled note'**
  String get newNoteTitleDefault;

  /// No description provided for @generateWhiteboardDup.
  ///
  /// In en, this message translates to:
  /// **'Whiteboard timeline'**
  String get generateWhiteboardDup;

  /// No description provided for @generateVisualDiagram.
  ///
  /// In en, this message translates to:
  /// **'Visual diagram'**
  String get generateVisualDiagram;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
