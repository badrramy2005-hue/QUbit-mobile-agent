import 'package:drift/drift.dart';

class Notebooks extends Table {
  @override
  String get tableName => 'notebooks';

  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get isArchived => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class Sources extends Table {
  @override
  String get tableName => 'sources';

  TextColumn get id => text()();
  TextColumn get notebookId => text().references(Notebooks, #id)();
  TextColumn get title => text()();
  TextColumn get mimeType => text()();
  TextColumn get originType => text()();
  TextColumn get localPath => text().nullable()();
  TextColumn get remoteUrl => text().nullable()();
  TextColumn get status => text()();
  TextColumn get errorCode => text().nullable()();
  IntColumn get pageCount => integer().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

// SQLite's implicit rowid is the `rowid` used by chunks_fts (external content).
class SourceChunks extends Table {
  @override
  String get tableName => 'source_chunks';

  TextColumn get id => text().unique()();
  TextColumn get sourceId => text().references(Sources, #id)();
  TextColumn get notebookId => text().references(Notebooks, #id)();
  IntColumn get chunkIndex => integer()();
  TextColumn get locatorLabel => text().nullable()();
  TextColumn get rawContent => text()();
  TextColumn get normalizedContent => text()();
  IntColumn get tokenEstimate => integer()();
}

class ChatSessions extends Table {
  @override
  String get tableName => 'chat_sessions';

  TextColumn get id => text()();
  TextColumn get scope => text().withDefault(const Constant('notebook'))();
  TextColumn get notebookId =>
      text().nullable().references(Notebooks, #id)();
  TextColumn get groundingMode =>
      text().withDefault(const Constant('sources_only'))();
  TextColumn get title => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class ChatMessages extends Table {
  @override
  String get tableName => 'chat_messages';

  TextColumn get id => text()();
  TextColumn get sessionId => text().references(ChatSessions, #id)();
  TextColumn get turnId => text().nullable()();
  TextColumn get role => text()();
  TextColumn get content => text()();
  TextColumn get modelId => text().nullable()();
  TextColumn get toolTraceJson => text().nullable()();
  TextColumn get status => text()();
  TextColumn get errorCode => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class MessageCitations extends Table {
  @override
  String get tableName => 'message_citations';

  TextColumn get id => text()();
  TextColumn get messageId => text().references(ChatMessages, #id)();
  TextColumn get sourceId => text().references(Sources, #id)();
  TextColumn get chunkId => text().references(SourceChunks, #id)();
  TextColumn get quoteSnippet => text()();
  IntColumn get orderIndex => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('StudioArtifactRow')
class StudioArtifacts extends Table {
  @override
  String get tableName => 'studio_artifacts';

  TextColumn get id => text()();
  TextColumn get notebookId => text().references(Notebooks, #id)();
  TextColumn get type => text()();
  TextColumn get title => text()();
  TextColumn get payloadJson => text().nullable()();
  TextColumn get mediaPath => text().nullable()();
  TextColumn get exportedPath => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class McpServers extends Table {
  @override
  String get tableName => 'mcp_servers';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get endpointUrl => text()();
  TextColumn get transport => text()();
  IntColumn get isEnabled => integer().withDefault(const Constant(1))();
  TextColumn get allowedToolsJson => text().nullable()();
  IntColumn get lastSyncedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class ByokProfiles extends Table {
  @override
  String get tableName => 'byok_profiles';

  TextColumn get id => text()();
  TextColumn get providerId => text()();
  TextColumn get displayName => text()();
  TextColumn get baseUrl => text().nullable()();
  TextColumn get defaultTextModel => text().nullable()();
  TextColumn get defaultVisionModel => text().nullable()();
  TextColumn get defaultImageModel => text().nullable()();
  TextColumn get defaultAudioModel => text().nullable()();
  TextColumn get capabilitiesJson => text().nullable()();
  IntColumn get isEnabled => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {id};
}

class ExportedFiles extends Table {
  @override
  String get tableName => 'exported_files';

  TextColumn get id => text()();
  TextColumn get notebookId => text().nullable()();
  TextColumn get artifactId => text().nullable()();
  TextColumn get fileName => text()();
  TextColumn get format => text()();
  TextColumn get externalUri => text()();
  IntColumn get sizeBytes => integer()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class AppPreferences extends Table {
  @override
  String get tableName => 'app_preferences';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
