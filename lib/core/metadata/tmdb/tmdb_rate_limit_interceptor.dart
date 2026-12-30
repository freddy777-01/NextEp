import 'package:dio/dio.dart';

typedef DelayCallback = Future<void> Function(Duration duration);

/// Retries TMDB requests that hit HTTP 429 rate limits or transient 5xx errors
/// with bounded exponential backoff (honoring `Retry-After` when present).
class TmdbRateLimitInterceptor extends Interceptor {
  TmdbRateLimitInterceptor({
    required this.dio,
    this.maxRetries = 2,
    this.baseDelay = const Duration(milliseconds: 500),
    this.maxRetryAfter = const Duration(seconds: 5),
    DelayCallback? delay,
  }) : _delay = delay ?? Future<void>.delayed;

  final Dio dio;
  final int maxRetries;
  final Duration baseDelay;
  final Duration maxRetryAfter;
  final DelayCallback _delay;

  static const String _retryAttemptKey = 'nextep_retry_attempt';

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final retryable =
        statusCode == 429 || statusCode == 502 || statusCode == 503 || statusCode == 504;

    if (!retryable) {
      handler.next(err);
      return;
    }

    final attempt = (err.requestOptions.extra[_retryAttemptKey] as int?) ?? 0;
    if (attempt >= maxRetries) {
      handler.next(err);
      return;
    }

    final delayDuration = _computeDelay(err.response, attempt);
    await _delay(delayDuration);

    final options = err.requestOptions;
    options.extra[_retryAttemptKey] = attempt + 1;

    try {
      final response = await dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  Duration _computeDelay(Response<dynamic>? response, int attempt) {
    final retryAfterRaw = response?.headers.value('retry-after');
    if (retryAfterRaw != null) {
      final seconds = int.tryParse(retryAfterRaw.trim());
      if (seconds != null && seconds > 0) {
        final candidate = Duration(seconds: seconds);
        return candidate > maxRetryAfter ? maxRetryAfter : candidate;
      }
    }
    return baseDelay * (1 << attempt);
  }
}
