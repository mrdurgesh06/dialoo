import 'package:flutter/foundation.dart';

/// Build-time configuration. No secrets live here: the backend Google Maps / MSG91 server keys never reach the app.
///
/// Environment policy (the app never talks to production unless the build says so):
/// * Local development (debug/profile, nothing set): `http://127.0.0.1:8080/api/v1`, which reaches the
///   developer's API through `adb reverse tcp:8080 tcp:8080` on a device, or use
///   `--dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1` on an emulator.
/// * Production release: `--dart-define=APP_ENV=production` (uses [productionApiBaseUrl]) or an explicit
///   `--dart-define=API_BASE_URL=https://...`. A release build with neither, or with a non-HTTPS URL, is rejected
///   (Gradle stops the build; the app also refuses to start, see [AppConfig.configurationError]).
/// * Any other build may still target production, but only when asked explicitly with `APP_ENV=production`.
class AppConfig {
  AppConfig._();

  static const String productionApiBaseUrl = 'https://dialoo.onrender.com/api/v1';
  static const String localApiBaseUrl = 'http://127.0.0.1:8080/api/v1';

  static const String _definedApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _definedEnvironment = String.fromEnvironment('APP_ENV');

  static final ResolvedConfig _resolved =
      resolveConfig(apiBaseUrl: _definedApiBaseUrl, environment: _definedEnvironment, release: kReleaseMode);

  static String get apiBaseUrl => _resolved.apiBaseUrl;
  static String get environment => _resolved.environment;

  /// Non-null when this build is misconfigured; `main()` shows it instead of starting the app.
  static String? get configurationError => _resolved.error;

  /// Opt-in structured request logging (method, path, status, duration only - never bodies, headers or query strings).
  static const bool apiLogs = bool.fromEnvironment('API_LOGS', defaultValue: false);

  /// Must match AuthController.TERMS_VERSION on the backend.
  static const String termsVersion = '2026-11-25';

  static const Duration connectTimeout = Duration(seconds: 20);
  // Render free instances can need ~50 s to wake up, so the receive timeout is deliberately generous.
  static const Duration receiveTimeout = Duration(seconds: 60);

  /// Raw WebSocket (STOMP) endpoint - WebSocketConfig registers /ws/tracking without SockJS.
  static String get wsUrl {
    final u = Uri.parse(apiBaseUrl);
    return Uri(
      scheme: u.scheme == 'https' ? 'wss' : 'ws',
      host: u.host,
      port: u.hasPort ? u.port : null,
      path: '/ws/tracking',
    ).toString();
  }

  static bool get isProduction => environment == 'production';
}

@immutable
class ResolvedConfig {
  const ResolvedConfig(this.apiBaseUrl, this.environment, [this.error]);
  final String apiBaseUrl;
  final String environment;
  final String? error;
}

/// Pure resolution of the environment policy described on [AppConfig] (unit-tested).
ResolvedConfig resolveConfig({required String apiBaseUrl, required String environment, required bool release}) {
  final env = environment.trim().toLowerCase();
  final explicit = apiBaseUrl.trim();
  if (env.isNotEmpty && env != 'production' && env != 'local' && env != 'staging') {
    return ResolvedConfig(AppConfig.localApiBaseUrl, env, 'Unknown APP_ENV "$environment" (use production, staging or local).');
  }
  if (explicit.isNotEmpty) {
    final uri = Uri.tryParse(explicit);
    final valid = uri != null && uri.hasAuthority && (uri.scheme == 'https' || uri.scheme == 'http');
    if (!valid) return ResolvedConfig(AppConfig.localApiBaseUrl, env.isEmpty ? 'local' : env, 'API_BASE_URL is not a valid http(s) URL.');
    if (release && uri.scheme != 'https') {
      return ResolvedConfig(explicit, env.isEmpty ? 'custom' : env, 'Release builds require an HTTPS API_BASE_URL.');
    }
    final resolvedEnv = env.isNotEmpty ? env : (explicit == AppConfig.productionApiBaseUrl ? 'production' : 'custom');
    return ResolvedConfig(explicit, resolvedEnv);
  }
  if (env == 'production') return const ResolvedConfig(AppConfig.productionApiBaseUrl, 'production');
  if (release) {
    return const ResolvedConfig(AppConfig.localApiBaseUrl, 'unconfigured',
        'Release build without API configuration: pass --dart-define=APP_ENV=production or an HTTPS API_BASE_URL.');
  }
  if (env == 'staging') {
    return const ResolvedConfig(AppConfig.localApiBaseUrl, 'staging', 'APP_ENV=staging needs an explicit API_BASE_URL.');
  }
  return const ResolvedConfig(AppConfig.localApiBaseUrl, 'local');
}
