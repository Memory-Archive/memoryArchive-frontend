import 'package:dio/dio.dart';

import '../constants/app_strings.dart';

enum ApiErrorType {
  network,
  timeout,
  cancelled,
  validation,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  tooManyRequests,
  notImplemented,
  server,
  parsing,
  unknown,
}

/// A short, user-friendly error. Repositories never throw; they return
/// `ApiFailure(ApiError)` instead.
///
/// The backend's error body is:
/// ```json
/// { "message": "Validation failed",
///   "details": [{ "location": "body", "path": "email", "message": "Invalid email address" }] }
/// ```
/// `details[].path` becomes a key in [fieldErrors], so a screen can show the
/// message under the matching field with `error.messageFor('email')`.
class ApiError {
  const ApiError({
    required this.type,
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
    this.retryAfter,
  });

  factory ApiError.fromDio(DioException exception) {
    final type = exception.type;
    if (type == DioExceptionType.connectionTimeout ||
        type == DioExceptionType.sendTimeout ||
        type == DioExceptionType.receiveTimeout) {
      return const ApiError(type: ApiErrorType.timeout, message: AppStrings.timeoutError);
    }
    if (type == DioExceptionType.cancel) {
      return const ApiError(type: ApiErrorType.cancelled, message: 'Request cancelled.');
    }
    final response = exception.response;
    if (type == DioExceptionType.badResponse && response != null) {
      return ApiError.fromResponse(
        response.statusCode ?? 0,
        response.data,
        retryAfter: _readRetryAfter(response.headers),
      );
    }
    // connectionError, badCertificate, unknown: the server couldn't be reached.
    return const ApiError(type: ApiErrorType.network, message: AppStrings.networkError);
  }

  factory ApiError.fromResponse(int statusCode, Object? body, {Duration? retryAfter}) {
    String? serverMessage;
    final fields = <String, String>{};

    if (body is Map) {
      final message = body['message'];
      if (message is String && message.trim().isNotEmpty) {
        serverMessage = message.trim();
      }
      final details = body['details'];
      if (details is List) {
        for (final detail in details) {
          if (detail is! Map) continue;
          final path = detail['path'];
          final detailMessage = detail['message'];
          if (path == null || detailMessage is! String) continue;
          final field = path is List
              ? (path.isEmpty ? '' : path.last.toString())
              : path.toString().split('.').last;
          if (field.isNotEmpty) fields.putIfAbsent(field, () => detailMessage);
        }
      }
    }

    final type = switch (statusCode) {
      400 || 422 => ApiErrorType.validation,
      401 => ApiErrorType.unauthorized,
      403 => ApiErrorType.forbidden,
      404 => ApiErrorType.notFound,
      409 => ApiErrorType.conflict,
      429 => ApiErrorType.tooManyRequests,
      501 => ApiErrorType.notImplemented,
      >= 500 => ApiErrorType.server,
      _ => ApiErrorType.unknown,
    };

    final message = switch (type) {
      // Never show raw server errors to users. A 503 is the backend's own
      // "busy, try again in a moment" (a database lock), which is safe to show.
      ApiErrorType.server when statusCode == 503 && serverMessage != null => serverMessage,
      ApiErrorType.server => AppStrings.genericError,
      ApiErrorType.notImplemented => AppStrings.notAvailableYet,
      ApiErrorType.tooManyRequests => serverMessage ?? AppStrings.tooManyAttempts,
      _ => serverMessage ?? AppStrings.genericError,
    };

    return ApiError(
      type: type,
      message: message,
      statusCode: statusCode,
      fieldErrors: fields,
      // 429, and the backend's 503 "busy" (it sends `Retry-After: 5`).
      retryAfter: (type == ApiErrorType.tooManyRequests || statusCode == 503) ? retryAfter : null,
    );
  }

  /// How long to wait after a 429 or 503, from `Retry-After` (seconds) or the
  /// `RateLimit-Reset` header that express-rate-limit sends.
  static Duration? _readRetryAfter(Headers headers) {
    final retryAfter = headers.value('retry-after')?.trim();
    if (retryAfter != null && retryAfter.isNotEmpty) {
      final seconds = int.tryParse(retryAfter);
      if (seconds != null) return Duration(seconds: seconds);
    }
    final reset = int.tryParse(headers.value('ratelimit-reset')?.trim() ?? '');
    if (reset != null) return Duration(seconds: reset);
    // Combined RateLimit header (draft-8): "limit=5, remaining=0, reset=42".
    final combined = headers.value('ratelimit');
    final match = combined == null ? null : RegExp(r'reset=(\d+)').firstMatch(combined);
    if (match != null) return Duration(seconds: int.parse(match.group(1)!));
    return null;
  }

  factory ApiError.parsing() => const ApiError(
        type: ApiErrorType.parsing,
        message: "The server's answer wasn't in the expected format.",
      );

  factory ApiError.unknown() =>
      const ApiError(type: ApiErrorType.unknown, message: AppStrings.genericError);

  final ApiErrorType type;
  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  /// 429 and 503 only: how long the server asked to wait, if it said.
  final Duration? retryAfter;

  /// Message for one form field, or null.
  String? messageFor(String field) => fieldErrors[field];

  bool get isNotImplemented => type == ApiErrorType.notImplemented;
  bool get isRateLimited => type == ApiErrorType.tooManyRequests;

  /// The AI service can't answer (503), or the route isn't on this server
  /// yet (501 / 404). Search and picks show [AppStrings.aiUnavailable].
  bool get isServiceUnavailable =>
      statusCode == 503 || type == ApiErrorType.notImplemented || type == ApiErrorType.notFound;
  bool get isConnectionProblem =>
      type == ApiErrorType.network || type == ApiErrorType.timeout;

  ApiError copyWith({String? message, Map<String, String>? fieldErrors}) => ApiError(
        type: type,
        message: message ?? this.message,
        statusCode: statusCode,
        fieldErrors: fieldErrors ?? this.fieldErrors,
        retryAfter: retryAfter,
      );

  @override
  String toString() => 'ApiError($type, $statusCode, $message, $fieldErrors)';
}
