import 'app_localizations.dart';
import '../services/api_client.dart';

String localizeApiError({
  required AppLocalizations l10n,
  required ApiErrorCode? errorCode,
  String? errorDetail,
  int? statusCode,
  String? fallbackMessage,
}) {
  switch (errorCode) {
    case ApiErrorCode.invalidConfig:
      return l10n.apiInvalidConfig;
    case ApiErrorCode.emptyNodeId:
      return l10n.apiEmptyNodeId;
    case ApiErrorCode.httpError:
      return l10n.apiHttpError(statusCode ?? 0);
    case ApiErrorCode.timeout:
      return l10n.apiTimeout(errorDetail ?? '');
    case ApiErrorCode.unreachable:
      return l10n.apiUnreachable(errorDetail ?? '');
    case ApiErrorCode.networkError:
      return l10n.apiNetworkError(errorDetail ?? '');
    case ApiErrorCode.invalidFormat:
      return l10n.apiInvalidFormat(errorDetail ?? '');
    case null:
      return fallbackMessage ?? l10n.unableToReachGateway;
  }
}

String localizeStatusResult(AppLocalizations l10n, GatewayStatusResult result) {
  if (result.isOnline) {
    return l10n.apiGatewayReachable;
  }
  return localizeApiError(
    l10n: l10n,
    errorCode: result.errorCode,
    errorDetail: result.errorDetail,
    statusCode: result.statusCode,
    fallbackMessage: result.message,
  );
}
