import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/export/external_export_manager.dart';
import '../../core/mcp/mcp_client.dart';
import '../../core/mcp/mcp_models.dart';
import '../../core/mcp/mcp_repository.dart';
import '../../core/mcp/mcp_service.dart';
import '../../core/network/api_client.dart';
import '../../core/security/secure_vault.dart';
import '../../features/assistant/application/link_media_extractor.dart';
import '../../features/assistant/application/web_search_service.dart';
import '../../features/audio_overview/application/audio_export_service.dart';
import '../../features/audio_overview/application/audio_overview_service.dart';
import '../../features/byok/application/model_router.dart';
import '../../features/byok/data/byok_repository.dart';
import '../../features/byok/domain/byok_profile.dart' as byok_domain;
import '../../features/chat/application/chat_service.dart';
import '../../features/chat/data/chat_repository.dart';
import '../../features/chat/domain/chat_entities.dart';
import '../../features/exports_vault/data/exported_files_repository.dart';
import '../../features/notebooks/application/backup_service.dart';
import '../../features/notebooks/data/notebook_repository.dart';
import '../../features/notebooks/domain/notebook_summary.dart';
import '../../features/settings/data/preferences_repository.dart';
import '../../features/sources/application/source_ingestion_service.dart';
import '../../features/sources/data/source_repository.dart';
import '../../features/sources/domain/source_entity.dart';
import '../../features/studio/application/artifact_export_service.dart';
import '../../features/studio/application/studio_service.dart';
import '../../features/studio/data/studio_repository.dart';
import '../../features/studio/domain/studio_models.dart';
import '../../features/visuals/application/visual_service.dart';
import '../../features/whiteboard/application/whiteboard_service.dart';

/// Overridden in `main()` with a persistent drift database.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('databaseProvider must be overridden');
});

final secureVaultProvider = Provider<SecureVault>((ref) => SecureVault());

final preferencesRepositoryProvider = Provider<PreferencesRepository>((ref) {
  return PreferencesRepository(ref.watch(databaseProvider));
});

final notebookRepositoryProvider = Provider<NotebookRepository>((ref) {
  return NotebookRepository(ref.watch(databaseProvider));
});

final sourceRepositoryProvider = Provider<SourceRepository>((ref) {
  return SourceRepository(ref.watch(databaseProvider));
});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(ref.watch(databaseProvider));
});

final byokRepositoryProvider = Provider<ByokRepository>((ref) {
  return ByokRepository(
    ref.watch(databaseProvider),
    ref.watch(secureVaultProvider),
  );
});

final dioProvider = Provider<Dio>((ref) => createDio());

final modelRouterProvider = Provider<ModelRouter>((ref) {
  return ModelRouter(ref.watch(byokRepositoryProvider));
});

final byokApiClientProvider = Provider<ByokApiClient>((ref) {
  return ByokApiClient(dio: ref.watch(dioProvider));
});

final sourceIngestionServiceProvider = Provider<SourceIngestionService>((ref) {
  return SourceIngestionService(
    sources: ref.watch(sourceRepositoryProvider),
    notebooks: ref.watch(notebookRepositoryProvider),
    byok: ref.watch(byokRepositoryProvider),
    api: ref.watch(byokApiClientProvider),
    dio: ref.watch(dioProvider),
  );
});

final sourceListProvider =
    StreamProvider.family<List<SourceEntity>, String>((ref, notebookId) {
      return ref.watch(sourceRepositoryProvider).watchSources(notebookId);
    });

final chatServiceProvider = Provider<ChatService>((ref) {
  return ChatService(ref.watch(databaseProvider));
});

final notebookSummariesProvider = StreamProvider<List<NotebookSummary>>((ref) {
  return ref.watch(notebookRepositoryProvider).watchSummaries();
});

final byokProfilesProvider = StreamProvider<List<byok_domain.ByokProfile>>((
  ref,
) {
  return ref.watch(byokRepositoryProvider).watchProfiles();
});

final studioRepositoryProvider = Provider<StudioRepository>((ref) {
  return StudioRepository(ref.watch(databaseProvider));
});

final studioServiceProvider = Provider<StudioService>((ref) {
  return StudioService(
    repository: ref.watch(studioRepositoryProvider),
    byok: ref.watch(byokRepositoryProvider),
    router: ref.watch(modelRouterProvider),
    api: ref.watch(byokApiClientProvider),
  );
});

final studioArtifactsProvider =
    StreamProvider.family<List<StudioArtifact>, String>((ref, notebookId) {
      return ref.watch(studioRepositoryProvider).watchArtifacts(notebookId);
    });

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref.watch(databaseProvider));
});

final audioOverviewServiceProvider = Provider<AudioOverviewService>((ref) {
  return AudioOverviewService(
    repository: ref.watch(studioRepositoryProvider),
    studio: ref.watch(studioServiceProvider),
  );
});

final whiteboardServiceProvider = Provider<WhiteboardService>((ref) {
  return WhiteboardService(
    repository: ref.watch(studioRepositoryProvider),
    studio: ref.watch(studioServiceProvider),
  );
});

final visualServiceProvider = Provider<VisualService>((ref) {
  return VisualService(
    repository: ref.watch(studioRepositoryProvider),
    studio: ref.watch(studioServiceProvider),
    byok: ref.watch(byokRepositoryProvider),
    router: ref.watch(modelRouterProvider),
    api: ref.watch(byokApiClientProvider),
  );
});

final exportedFilesRepositoryProvider = Provider<ExportedFilesRepository>((
  ref,
) {
  return ExportedFilesRepository(ref.watch(databaseProvider));
});

final externalExportManagerProvider = Provider<ExternalExportManager>((ref) {
  return ExternalExportManager(
    repository: ref.watch(exportedFilesRepositoryProvider),
    preferences: ref.watch(preferencesRepositoryProvider),
  );
});

final audioExportServiceProvider = Provider<AudioExportService>((ref) {
  return AudioExportService(
    byok: ref.watch(byokRepositoryProvider),
    api: ref.watch(byokApiClientProvider),
  );
});

final artifactExportServiceProvider = Provider<ArtifactExportService>((ref) {
  return ArtifactExportService(
    manager: ref.watch(externalExportManagerProvider),
    studio: ref.watch(studioRepositoryProvider),
    audioExport: ref.watch(audioExportServiceProvider),
  );
});

final mcpClientProvider = Provider<McpClient>((ref) => McpClient());

final mcpRepositoryProvider = Provider<McpRepository>((ref) {
  return McpRepository(ref.watch(databaseProvider));
});

final mcpServiceProvider = Provider<McpService>((ref) {
  return McpService(
    repository: ref.watch(mcpRepositoryProvider),
    vault: ref.watch(secureVaultProvider),
    client: ref.watch(mcpClientProvider),
  );
});

final webSearchServiceProvider = Provider<WebSearchService>((ref) {
  return WebSearchService(
    preferences: ref.watch(preferencesRepositoryProvider),
    vault: ref.watch(secureVaultProvider),
    dio: ref.watch(dioProvider),
  );
});

final linkMediaExtractorProvider = Provider<LinkMediaExtractor>((ref) {
  return LinkMediaExtractor(
    dio: ref.watch(dioProvider),
    byok: ref.watch(byokRepositoryProvider),
    api: ref.watch(byokApiClientProvider),
  );
});

final exportedFilesProvider = StreamProvider<List<ExportedFileEntity>>((ref) {
  return ref.watch(exportedFilesRepositoryProvider).watchExportedFiles();
});

final mcpServersProvider = StreamProvider<List<McpServerEntity>>((ref) {
  return ref.watch(mcpRepositoryProvider).watchServers();
});

final recentConversationsProvider =
    StreamProvider<List<ChatSessionEntity>>((ref) {
      return ref.watch(chatRepositoryProvider).watchGeneralSessions();
    });
