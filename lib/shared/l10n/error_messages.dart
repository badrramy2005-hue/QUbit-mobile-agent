import '../../l10n/generated/app_localizations.dart';

String localizedError(AppLocalizations l10n, String? code) {
  return switch (code) {
    'no_byok_profile' => l10n.errorNoByokProfile,
    'invalid_api_key' => l10n.errorInvalidApiKey,
    'network' || 'missing_base_url' => code == 'missing_base_url'
        ? l10n.errorMissingBaseUrl
        : l10n.errorNetwork,
    'rate_limited' => l10n.errorRateLimited,
    'cancelled' => l10n.errorCancelled,
    'capability_unavailable' => l10n.errorCapabilityUnavailable,
    'source_too_large' => l10n.errorSourceTooLarge,
    'pdf_encrypted' => l10n.errorPdfEncrypted,
    'docx_invalid' => l10n.errorDocxInvalid,
    'unsupported_type' => l10n.errorUnsupportedType,
    'file_read_failed' => l10n.errorFileReadFailed,
    'empty_source' => l10n.errorEmptySource,
    'no_sources' => l10n.errorNoSources,
    'invalid_url' => l10n.errorInvalidUrl,
    'stt_unavailable' => l10n.errorSttUnavailable,
    'vision_unavailable' => l10n.errorVisionUnavailable,
    'parse_failed' => l10n.errorParseFailed,
    'empty_response' => l10n.errorEmptyResponse,
    'export_directory_not_set' => l10n.errorExportDirectoryNotSet,
    'export_write_failed' || 'export_failed' => l10n.errorExportWriteFailed,
    'export_verify_failed' => l10n.errorExportVerifyFailed,
    'export_empty_file' => l10n.errorExportEmptyFile,
    'export_audio_unavailable' => l10n.errorExportAudioUnavailable,
    'web_search_failed' => l10n.errorWebSearchFailed,
    'extraction_failed' => l10n.errorExtractionFailed,
    'mcp_unreachable' => l10n.errorMcpUnreachable,
    'mcp_invalid_args' => l10n.errorMcpInvalidArgs,
    'mcp_tool_failed' => l10n.errorMcpToolFailed,
    final String c when c.startsWith('http_') => l10n.errorHttp,
    _ => l10n.errorUnknown,
  };
}
