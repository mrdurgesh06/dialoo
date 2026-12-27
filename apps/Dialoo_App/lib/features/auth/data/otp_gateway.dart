import 'dart:developer' as developer;

import 'package:sendotp_flutter_sdk/sendotp_flutter_sdk.dart';

import '../domain/app_user.dart';

/// Client side of the MSG91 OTP *widget* flow. It mirrors apps/web/src/shared/msg91.js:
///   send(identifier "91XXXXXXXXXX") -> reqId ; verify(reqId, otp) -> JWT access token -> POST /auth/otp/widget-verify.
/// Only the public widgetId + tokenAuth (served by GET /auth/otp/config) are used. The MSG91 *auth key* stays on the server.
abstract class OtpWidgetGateway {
  Future<void> send(OtpConfig cfg, String mobile10);
  Future<void> resend();
  Future<String> verify(String otp);
}

class OtpWidgetException implements Exception {
  OtpWidgetException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Msg91OtpWidgetGateway implements OtpWidgetGateway {
  String? _reqId;

  String _text(Object? e) {
    if (e is Map) {
      final m = e['message'] ?? e['error'] ?? e['errors'];
      if (m != null) return '$m';
    }
    return e?.toString() ?? 'OTP request failed. Please try again.';
  }

  @override
  Future<void> send(OtpConfig cfg, String mobile10) async {
    final id = cfg.widgetId, token = cfg.tokenAuth;
    if (id == null || token == null) {
      throw OtpWidgetException('OTP service is not configured.');
    }
    _reqId = null;
    developer.Timeline.timeSync('Dialoo MSG91 widget initialization',
        () => OTPWidget.initializeWidget(id, token));
    try {
      final res = await OTPWidget.sendOTP({'identifier': '91$mobile10'});
      final msg = res != null ? res['message'] : null;
      if (res == null ||
          '${res['type']}'.toLowerCase() != 'success' ||
          msg is! String ||
          msg.trim().isEmpty) {
        throw OtpWidgetException(_text(res));
      }
      _reqId = msg;
    } on OtpWidgetException {
      rethrow;
    } catch (e) {
      throw OtpWidgetException(_text(e));
    }
  }

  @override
  Future<void> resend() async {
    final id = _reqId;
    if (id == null) throw OtpWidgetException('Please request a new OTP.');
    try {
      final res = await OTPWidget.retryOTP({'reqId': id});
      if (res == null || '${res['type']}'.toLowerCase() != 'success') {
        throw OtpWidgetException(_text(res));
      }
    } catch (e) {
      throw OtpWidgetException(_text(e));
    }
  }

  @override
  Future<String> verify(String otp) async {
    final id = _reqId;
    if (id == null) throw OtpWidgetException('Please request a new OTP.');
    try {
      final res = await OTPWidget.verifyOTP({'reqId': id, 'otp': otp});
      final token = res != null
          ? (res['message'] ?? res['token'] ?? res['accessToken'])
          : null;
      if (res != null && '${res['type']}'.toLowerCase() == 'error') {
        throw OtpWidgetException(_text(res));
      }
      if (token is! String || token.length < 20) {
        throw OtpWidgetException('Incorrect or expired OTP. Please try again.');
      }
      return token;
    } on OtpWidgetException {
      rethrow;
    } catch (e) {
      throw OtpWidgetException(_text(e));
    }
  }
}
