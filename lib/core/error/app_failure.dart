sealed class AppFailure implements Exception {
  const AppFailure(this.code);

  /// Stable code persisted in error columns and mapped to localized text in UI.
  final String code;

  String get messageKey => 'error_$code';

  @override
  String toString() => 'AppFailure($code)';
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure([super.code = 'network']);
}

final class RateLimitFailure extends AppFailure {
  const RateLimitFailure(this.retryAfter) : super('rate_limited');

  final Duration retryAfter;
}

final class CapabilityFailure extends AppFailure {
  const CapabilityFailure(this.missing)
    : super('capability_unavailable');

  final Set<String> missing;
}

final class CancelledFailure extends AppFailure {
  const CancelledFailure() : super('cancelled');
}

final class InvalidKeyFailure extends AppFailure {
  const InvalidKeyFailure() : super('invalid_api_key');
}

final class NoProfileFailure extends AppFailure {
  const NoProfileFailure() : super('no_byok_profile');
}

final class EmptyResponseFailure extends AppFailure {
  const EmptyResponseFailure() : super('empty_response');
}

final class SourceFailure extends AppFailure {
  const SourceFailure(super.code);
}

final class McpFailure extends AppFailure {
  const McpFailure(super.code, [this.detail]);

  final String? detail;
}

final class WebSearchFailure extends AppFailure {
  const WebSearchFailure([super.code = 'web_search_failed', this.detail]);

  final String? detail;
}

final class ExtractionFailure extends AppFailure {
  const ExtractionFailure([super.code = 'extraction_failed', this.detail]);

  final String? detail;
}

final class ExportFailure extends AppFailure {
  const ExportFailure(super.code);
}
