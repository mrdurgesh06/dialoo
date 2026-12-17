import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

import 'json.dart';

/// Every distinct failure the UI must be able to explain. Connectivity alone is NEVER proof of "offline":
/// [noInternet] is only produced when a socket-level failure happens AND the OS reports no network at all.
enum ApiErrorKind {
  noInternet,
  dnsFailure,
  connectTimeout,
  serverTimeout,
  tlsFailure,
  serverUnreachable,
  serverUnavailable,
  unauthorized,
  forbidden,
  validation,
  rateLimited,
  otpProvider,
  notFound,
  conflict,
  badRequest,
  unexpectedResponse,
  cancelled,
  unknown,
}

class ApiException implements Exception {
  ApiException(
    this.kind,
    this.message, {
    this.statusCode,
    this.details = const [],
    this.retryAfterSeconds,
    this.localizedMessage,
  });

  final ApiErrorKind kind;

  /// Server-provided text for business errors (HTTP 400/403/409...), otherwise an actionable English fallback.
  final String message;
  final int? statusCode;
  final List<String> details;
  final int? retryAfterSeconds;

  /// Server-reviewed translation of [message] for the requested language (`localizedError`), shown to users.
  /// [message] stays the stable English text that app logic may match on.
  final String? localizedMessage;

  /// What the UI should display for a server-provided message.
  String get displayMessage => localizedMessage ?? message;

  bool get isConnectivityRelated =>
      kind == ApiErrorKind.noInternet ||
      kind == ApiErrorKind.dnsFailure ||
      kind == ApiErrorKind.connectTimeout ||
      kind == ApiErrorKind.serverTimeout ||
      kind == ApiErrorKind.serverUnreachable ||
      kind == ApiErrorKind.serverUnavailable;

  bool get isAuth => kind == ApiErrorKind.unauthorized;

  /// Mapping from HTTP status + body (pure function: unit tested).
  factory ApiException.fromResponse(int status, Object? body, {String path = ''}) {
    final mapped = _fromResponse(status, body, path: path);
    final map = body is Map ? asMap(body) : null;
    final localized = map == null ? null : toStr(map['localizedError']);
    if (localized == null || localized.isEmpty || mapped.message != toStr(map!['error'])) return mapped;
    return ApiException(mapped.kind, mapped.message, statusCode: mapped.statusCode, details: mapped.details,
        retryAfterSeconds: mapped.retryAfterSeconds, localizedMessage: localized);
  }

  static ApiException _fromResponse(int status, Object? body, {String path = ''}) {
    final map = body is Map ? asMap(body) : null;
    final serverMsg = map == null ? null : toStr(map['error']);
    final details = map == null ? const <String>[] : (map['details'] is List ? (map['details'] as List).map((e) => '$e').toList() : const <String>[]);
    final retry = map == null ? null : toInt(map['retryAfterSeconds']);

    if (map == null && status != 204) {
      // HTML from the Render edge while the instance wakes up, or any non-JSON body.
      if (status == 502 || status == 503 || status == 504) {
        return ApiException(ApiErrorKind.serverUnavailable, 'The Dialoo server is starting up or temporarily unavailable. Please try again in a moment.', statusCode: status);
      }
      return ApiException(ApiErrorKind.unexpectedResponse, 'The server sent an unexpected response. Please try again.', statusCode: status);
    }

    switch (status) {
      case 400:
        if (details.isNotEmpty) {
          return ApiException(ApiErrorKind.validation, serverMsg ?? 'Please check the highlighted details.', statusCode: status, details: details);
        }
        return ApiException(ApiErrorKind.badRequest, serverMsg ?? 'The request could not be completed.', statusCode: status);
      case 401:
        return ApiException(ApiErrorKind.unauthorized, serverMsg ?? 'Your session has expired. Please sign in again.', statusCode: status);
      case 403:
        return ApiException(ApiErrorKind.forbidden, serverMsg ?? 'You do not have access to this.', statusCode: status);
      case 404:
        return ApiException(ApiErrorKind.notFound, serverMsg ?? 'Not found.', statusCode: status);
      case 409:
        return ApiException(ApiErrorKind.conflict, serverMsg ?? 'This conflicts with an existing record.', statusCode: status);
      case 429:
        return ApiException(ApiErrorKind.rateLimited, serverMsg ?? 'Too many attempts. Please wait a moment.', statusCode: status, retryAfterSeconds: retry);
      case 502:
        // ApiExceptionHandler maps IllegalStateException ("External service failed") to 502; on OTP routes that is the SMS/MSG91 provider.
        final otp = path.contains('/otp') || path.contains('/password/forgot');
        return ApiException(otp ? ApiErrorKind.otpProvider : ApiErrorKind.serverUnavailable,
            otp ? (serverMsg ?? 'The OTP service could not send the code. Please try again shortly.') : (serverMsg ?? 'The server is temporarily unavailable.'),
            statusCode: status);
      case 503:
      case 504:
        return ApiException(ApiErrorKind.serverUnavailable, 'The Dialoo server is temporarily unavailable. Please try again.', statusCode: status);
      default:
        if (status >= 500) {
          return ApiException(ApiErrorKind.serverUnavailable, 'Something went wrong on our side. Please try again.', statusCode: status);
        }
        return ApiException(ApiErrorKind.unknown, serverMsg ?? 'Request failed ($status).', statusCode: status);
    }
  }

  /// Mapping for transport-level failures. [hasNetwork] comes from the OS connectivity check and is only consulted
  /// for socket errors - it never overrides a response the server actually returned.
  factory ApiException.fromTransport(DioException e, {required bool hasNetwork}) {
    switch (e.type) {
      case DioExceptionType.cancel:
        return ApiException(ApiErrorKind.cancelled, 'Request cancelled.');
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
        return ApiException(ApiErrorKind.connectTimeout, hasNetwork ? 'Could not reach the Dialoo server in time. It may be waking up - please try again.' : 'No internet connection.');
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return ApiException(ApiErrorKind.serverTimeout, 'The server took too long to respond. Please try again.');
      case DioExceptionType.badCertificate:
        return ApiException(ApiErrorKind.tlsFailure, 'A secure connection to the server could not be established (certificate problem).');
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
      case DioExceptionType.badResponse:
        final err = e.error;
        if (err is HandshakeException || err is TlsException) {
          return ApiException(ApiErrorKind.tlsFailure, 'A secure connection to the server could not be established (certificate problem).');
        }
        if (err is TimeoutException) {
          return ApiException(ApiErrorKind.connectTimeout, 'Could not reach the Dialoo server in time. Please try again.');
        }
        if (err is SocketException || e.type == DioExceptionType.connectionError) {
          final text = '${err ?? ''} ${e.message ?? ''}'.toLowerCase();
          if (!hasNetwork) return ApiException(ApiErrorKind.noInternet, 'No internet connection. Check Wi-Fi or mobile data and try again.');
          if (text.contains('failed host lookup') || text.contains('nodename nor servname') || text.contains('no address associated')) {
            return ApiException(ApiErrorKind.dnsFailure, 'The server address could not be resolved. Check your network/DNS and try again.');
          }
          return ApiException(ApiErrorKind.serverUnreachable, 'Your phone is online but the Dialoo server could not be reached. Please try again shortly.');
        }
        return ApiException(ApiErrorKind.unknown, 'Something went wrong. Please try again.');
    }
  }

  @override
  String toString() => 'ApiException($kind, $statusCode, $message)';
}
