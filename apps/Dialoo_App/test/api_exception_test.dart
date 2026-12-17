import 'package:dio/dio.dart';
import 'package:dialoo/core/network/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('400 with details -> validation', () {
    final e = ApiException.fromResponse(400, {'error': 'Validation failed', 'details': ['x']});
    expect(e.kind, ApiErrorKind.validation);
  });
  test('400 plain -> badRequest with server message', () {
    final e = ApiException.fromResponse(400, {'error': 'Invalid OTP'});
    expect(e.kind, ApiErrorKind.badRequest);
    expect(e.message, 'Invalid OTP');
  });
  test('401/403/404/409/429 mapping', () {
    expect(ApiException.fromResponse(401, {'error': 'x'}).kind, ApiErrorKind.unauthorized);
    expect(ApiException.fromResponse(403, {'error': 'x'}).kind, ApiErrorKind.forbidden);
    expect(ApiException.fromResponse(404, {'error': 'x'}).kind, ApiErrorKind.notFound);
    expect(ApiException.fromResponse(409, {'error': 'x'}).kind, ApiErrorKind.conflict);
    expect(ApiException.fromResponse(429, {'error': 'x', 'retryAfterSeconds': 30}).kind, ApiErrorKind.rateLimited);
  });
  test('502 on OTP path is an OTP provider failure, elsewhere server unavailable', () {
    expect(ApiException.fromResponse(502, {'error': 'External service failed'}, path: '/auth/otp/send').kind, ApiErrorKind.otpProvider);
    expect(ApiException.fromResponse(502, {'error': 'x'}, path: '/bookings').kind, ApiErrorKind.serverUnavailable);
  });
  test('HTML body from the edge while waking is serverUnavailable, not offline', () {
    expect(ApiException.fromResponse(503, '<html>').kind, ApiErrorKind.serverUnavailable);
  });
  test('socket error is noInternet only when the OS reports no network', () {
    final err = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError);
    expect(ApiException.fromTransport(err, hasNetwork: false).kind, ApiErrorKind.noInternet);
    expect(ApiException.fromTransport(err, hasNetwork: true).kind, isNot(ApiErrorKind.noInternet));
  });
  test('timeouts are classified separately', () {
    final c = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionTimeout);
    final r = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.receiveTimeout);
    expect(ApiException.fromTransport(c, hasNetwork: true).kind, ApiErrorKind.connectTimeout);
    expect(ApiException.fromTransport(r, hasNetwork: true).kind, ApiErrorKind.serverTimeout);
  });
}
