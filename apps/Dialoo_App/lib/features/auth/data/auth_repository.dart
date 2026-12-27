import 'dart:developer' as developer;

import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import '../../../core/utils/validators.dart';
import '../domain/app_user.dart';

/// All /auth/** calls. Request/response shapes: AuthController.java (see docs/API_MAPPING.md).
class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  OtpConfig? _cachedConfig;
  DateTime? _configExpires;
  Future<OtpConfig>? _configuration;

  Future<OtpConfig> otpConfig() {
    final cached = _cachedConfig;
    final expires = _configExpires;
    if (cached != null && expires != null && DateTime.now().isBefore(expires)) return Future.value(cached);
    return _configuration ??= _loadOtpConfig().whenComplete(() => _configuration = null);
  }

  Future<OtpConfig> _loadOtpConfig() async {
    final timing = developer.TimelineTask()..start('Dialoo OTP configuration');
    final Map<String, dynamic> data;
    try {
      data = asMap(await _api.get('/auth/otp/config',
          query: {'platform': 'mobile'}, auth: false));
    } finally {
      timing.finish();
    }
    if (data['mode'] != 'local' && data['mode'] != 'msg91-widget') {
      throw StateError('Invalid OTP configuration');
    }
    final config = OtpConfig.fromJson(data);
    if (config.widgetMode &&
        (config.widgetId == null || config.tokenAuth == null)) {
      throw StateError('Incomplete OTP configuration');
    }
    _cachedConfig = config;
    _configExpires = DateTime.now().add(const Duration(minutes: 1));
    return config;
  }

  /// POST /auth/otp/request {mobile}. NEVER auto-retried (would send duplicate SMS).
  Future<OtpIssued> requestOtp(String mobile) async {
    final m = asMap(await _api.post('/auth/otp/request',
        body: {'mobile': Validators.normalizeMobile(mobile)}, auth: false));
    return OtpIssued(
        expiresInSeconds: toInt(m['expiresInSeconds']) ?? 300,
        resendInSeconds: toInt(m['resendInSeconds']) ?? 30,
        devOtp: toStr(m['devOtp']));
  }

  Future<AuthResult> verifyOtp(
          {required String mobile,
          required String otp,
          required Actor actor,
          required bool acceptedTerms}) async =>
      AuthResult.fromJson(
          asMap(await _api.post('/auth/otp/verify', auth: false, body: {
        'mobile': Validators.normalizeMobile(mobile),
        'otp': otp.trim(),
        'actor': actorWire(actor),
        'acceptedTerms': acceptedTerms,
      })));

  Future<AuthResult> widgetVerify(
          {required String accessToken,
          required Actor actor,
          required bool acceptedTerms}) async =>
      AuthResult.fromJson(
          asMap(await _api.post('/auth/otp/widget-verify', auth: false, body: {
        'accessToken': accessToken,
        'actor': actorWire(actor),
        'acceptedTerms': acceptedTerms,
      })));

  Future<AuthResult> login(
      {required String identifier,
      required String password,
      required Actor actor,
      required bool acceptedTerms}) async {
    final id = identifier.trim();
    return AuthResult.fromJson(
        asMap(await _api.post('/auth/login', auth: false, body: {
      'phone': id.contains('@') ? id : Validators.normalizeMobile(id),
      'password': password,
      'actor': actorWire(actor),
      'acceptedTerms': acceptedTerms,
    })));
  }

  /// Registration always creates a CUSTOMER account; a Partner then signs in with actor=PROVIDER (same as the website).
  Future<AuthResult> register(
      {required String fullName,
      required String mobile,
      required String password,
      String? email,
      required Actor actor,
      required bool acceptedTerms}) async {
    final phone = Validators.normalizeMobile(mobile);
    await _api.post('/auth/register', auth: false, body: {
      'fullName': fullName.trim(),
      'phone': phone,
      'password': password,
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
    });
    return login(
        identifier: phone,
        password: password,
        actor: actor,
        acceptedTerms: acceptedTerms);
  }

  Future<OtpIssued> forgotRequest(String mobile) async {
    final m = asMap(await _api.post('/auth/password/forgot/request',
        auth: false, body: {'mobile': Validators.normalizeMobile(mobile)}));
    return OtpIssued(
        expiresInSeconds: toInt(m['expiresInSeconds']) ?? 300,
        resendInSeconds: toInt(m['resendInSeconds']) ?? 30,
        devOtp: toStr(m['devOtp']));
  }

  Future<void> forgotReset(
      {required String mobile,
      required String otp,
      required String newPassword}) async {
    await _api.post('/auth/password/forgot/reset', auth: false, body: {
      'mobile': Validators.normalizeMobile(mobile),
      'otp': otp.trim(),
      'newPassword': newPassword
    });
  }

  Future<AppUser> me() async =>
      AppUser.fromJson(asMap(await _api.get('/auth/me')));

  Future<AppUser> updateMe(
          {String? fullName, String? email, String? language}) async =>
      AppUser.fromJson(asMap(await _api.patch('/auth/me', body: {
        if (fullName != null) 'fullName': fullName,
        if (email != null) 'email': email,
        if (language != null) 'preferredLanguage': language
      })));

  Future<void> logout(String? refreshToken) async {
    try {
      await _api.post('/auth/logout',
          auth: false, body: {'refreshToken': refreshToken}, idempotent: true);
    } catch (_) {
      // Best effort: the local session is cleared regardless.
    }
  }
}
