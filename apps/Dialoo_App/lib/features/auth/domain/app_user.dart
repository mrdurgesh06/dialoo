import '../../../core/network/json.dart';

/// One login session belongs to exactly one side of Dialoo (backend: JWT claim `actor`).
enum Actor { customer, provider }

Actor actorFrom(Object? v) => '${v ?? ''}'.toUpperCase() == 'PROVIDER' ? Actor.provider : Actor.customer;
String actorWire(Actor a) => a == Actor.provider ? 'PROVIDER' : 'CUSTOMER';

class AppUser {
  const AppUser({required this.id, required this.fullName, required this.phone, this.email, required this.role, required this.actor, this.language});
  final int id;
  final String fullName;
  final String phone;
  final String? email;
  final String role;
  final Actor actor;
  final String? language;

  factory AppUser.fromJson(JsonMap j, {Actor? actorOverride}) => AppUser(
        id: toInt(j['id']) ?? 0,
        fullName: toStr(j['full_name']) ?? 'Dialoo User',
        phone: toStr(j['phone']) ?? '',
        email: toStr(j['email']),
        role: toStr(j['role']) ?? 'CUSTOMER',
        actor: actorOverride ?? actorFrom(j['actor']),
        language: toStr(j['preferred_language']),
      );

  AppUser copyWith({String? fullName, String? email, String? language}) =>
      AppUser(id: id, fullName: fullName ?? this.fullName, phone: phone, email: email ?? this.email, role: role, actor: actor, language: language ?? this.language);

  bool get isPartner => actor == Actor.provider;
}

/// Result of any successful login/register/OTP verify call.
class AuthResult {
  const AuthResult({required this.access, required this.refresh, required this.user, this.isNewUser = false});
  final String access;
  final String refresh;
  final AppUser user;
  final bool isNewUser;

  factory AuthResult.fromJson(JsonMap j) {
    final access = toStr(j['token']);
    final refresh = toStr(j['refreshToken']);
    if (access == null || refresh == null) throw const FormatException('Missing tokens');
    return AuthResult(access: access, refresh: refresh, user: AppUser.fromJson(asMap(j['user'])), isNewUser: toBool(j['isNewUser']));
  }
}

class OtpIssued {
  const OtpIssued({this.expiresInSeconds = 300, this.resendInSeconds = 30, this.devOtp});
  final int expiresInSeconds;
  final int resendInSeconds;
  final String? devOtp; // only present when the backend runs with OTP_DEV_MODE=true
}

/// GET /auth/otp/config -> {mode:"local"} | {mode:"msg91-widget", widgetId, tokenAuth}
class OtpConfig {
  const OtpConfig({required this.widgetMode, this.widgetId, this.tokenAuth});
  final bool widgetMode;
  final String? widgetId;
  final String? tokenAuth;
  factory OtpConfig.fromJson(JsonMap j) => OtpConfig(widgetMode: j['mode'] == 'msg91-widget', widgetId: toStr(j['widgetId']), tokenAuth: toStr(j['tokenAuth']));
}
