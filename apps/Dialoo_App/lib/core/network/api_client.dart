import 'dart:developer' as developer;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../storage/token_store.dart';
import 'api_exception.dart';
import 'connectivity_service.dart';
import 'json.dart';

/// Single-flight refresh-token rotation. The backend revokes the old refresh token on every rotation and treats re-use of a
/// revoked one as theft (revokes ALL sessions), so two parallel refreshes must never happen.
class TokenRefresher {
  TokenRefresher(this._tokens, this._bare);
  final TokenStore _tokens;
  final Dio _bare; // no interceptors
  final StreamController<void> _expired = StreamController<void>.broadcast();
  final _refreshes = <int, Future<bool>>{};

  Stream<void> get onSessionExpired => _expired.stream;

  Future<bool> refresh() {
    final generation = _tokens.generation;
    return _refreshes[generation] ??=
        _run(generation).whenComplete(() { _refreshes.remove(generation); });
  }

  Future<bool> _run(int generation) async {
    final rt = await _tokens.refreshToken;
    if (generation != _tokens.generation || rt == null || rt.isEmpty) return false;
    try {
      final res = await _bare.post<dynamic>('/auth/refresh', data: {'refreshToken': rt});
      final m = asMap(res.data);
      final access = toStr(m['token']);
      final refresh = toStr(m['refreshToken']);
      if (generation != _tokens.generation || access == null || refresh == null) return false;
      await _tokens.save(access: access, refresh: refresh, rotation: true);
      return generation == _tokens.generation;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (generation == _tokens.generation && (code == 400 || code == 401 || code == 403)) {
        // Refresh token is invalid / revoked / expired / account disabled: the session is really over.
        final clearedGeneration = generation + 1;
        await _tokens.clear();
        if (_tokens.generation == clearedGeneration && !_expired.isClosed) _expired.add(null);
      }
      // Network/server trouble: keep the tokens so the user is not logged out because of a bad connection.
      return false;
    }
  }

  void dispose() => _expired.close();
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this._dio, this._tokens, this._refresher);
  final Dio _dio;
  final TokenStore _tokens;
  final TokenRefresher _refresher;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (options.extra['auth'] != false) {
      final generation = options.extra.putIfAbsent('sessionGeneration', () => _tokens.generation);
      final t = await _tokens.accessToken;
      if (generation != _tokens.generation || options.cancelToken?.isCancelled == true) {
        return handler.reject(DioException(requestOptions: options, type: DioExceptionType.cancel));
      }
      if (t != null && t.isNotEmpty) options.headers['Authorization'] = 'Bearer $t';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final o = err.requestOptions;
    final is401 = err.response?.statusCode == 401;
    if (is401 && o.extra['sessionGeneration'] == _tokens.generation && o.cancelToken?.isCancelled != true && o.extra['auth'] != false && o.extra['retried'] != true && !o.path.contains('/auth/refresh')) {
      if (await _refresher.refresh()) {
        final t = await _tokens.accessToken;
        o.extra['retried'] = true;
        if (o.data case final FormData form) o.data = form.clone();
        if (t != null) o.headers['Authorization'] = 'Bearer $t';
        try {
          return handler.resolve(await _dio.fetch<dynamic>(o));
        } on DioException catch (e) {
          return handler.next(e);
        }
      }
    }
    handler.next(err);
  }
}

/// Exposed to the UI so it can show "Waking up the server..." instead of a scary error during a Render cold start.
class ServerWakeNotifier extends ValueNotifier<bool> {
  ServerWakeNotifier() : super(false);
}

/// Bounded retry with back-off for SAFE requests only (GET, or calls explicitly flagged idempotent).
/// OTP requests, payments and booking creation are never retried automatically.
class _ColdStartRetryInterceptor extends Interceptor {
  _ColdStartRetryInterceptor(this._dio, this._wake, this._net, {this.delays = const [Duration(seconds: 2), Duration(seconds: 5), Duration(seconds: 9)]});
  final Dio _dio;
  final ServerWakeNotifier _wake;
  final ConnectivityService _net;
  final List<Duration> delays;

  bool _retryable(DioException e) {
    final o = e.requestOptions;
    final safe = o.method.toUpperCase() == 'GET' || o.extra['idempotent'] == true;
    if (!safe || o.extra['noRetry'] == true) return false;
    final code = e.response?.statusCode;
    if (code == 502 || code == 503 || code == 504) return true;
    return e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.connectionError;
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final o = err.requestOptions;
    final attempt = (o.extra['attempt'] as int?) ?? 0;
    if (!_retryable(err) || attempt >= delays.length) {
      if (attempt > 0) _wake.value = false;
      return handler.next(err);
    }
    // No network at all: retrying will not help, fail fast so the UI can say so.
    if (err.type == DioExceptionType.connectionError && !await _net.hasNetwork()) return handler.next(err);
    _wake.value = true;
    await Future<void>.delayed(delays[attempt]);
    if (o.cancelToken?.isCancelled ?? false) return handler.next(err);
    o.extra['attempt'] = attempt + 1;
    try {
      final res = await _dio.fetch<dynamic>(o);
      _wake.value = false;
      return handler.resolve(res);
    } on DioException catch (e) {
      return handler.next(e);
    }
  }
}

class _ErrorMapperInterceptor extends Interceptor {
  _ErrorMapperInterceptor(this._net);
  final ConnectivityService _net;

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.error is ApiException) return handler.next(err);
    final status = err.response?.statusCode;
    final ApiException mapped;
    if (status != null) {
      mapped = ApiException.fromResponse(status, err.response?.data, path: err.requestOptions.path);
    } else {
      final needsCheck = err.type == DioExceptionType.connectionError || err.type == DioExceptionType.connectionTimeout || err.type == DioExceptionType.unknown;
      mapped = ApiException.fromTransport(err, hasNetwork: needsCheck ? await _net.hasNetwork() : true);
    }
    handler.next(err.copyWith(error: mapped));
  }
}

/// Debug-only structured log. Deliberately omits headers, bodies and query strings
/// (they can contain tokens, OTPs, passwords and addresses).
class _SafeLogInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra['t0'] = DateTime.now().millisecondsSinceEpoch;
    handler.next(options);
  }

  void _log(RequestOptions o, Object status) {
    final ms = DateTime.now().millisecondsSinceEpoch - ((o.extra['t0'] as int?) ?? 0);
    debugPrint('[api] ${o.method} ${o.path} -> $status (${ms}ms)');
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    _log(response.requestOptions, response.statusCode ?? '?');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _log(err.requestOptions, err.response?.statusCode ?? err.type.name);
    handler.next(err);
  }
}

/// The ONLY place that talks HTTP. Screens go through repositories which go through this class.
class ApiClient {
  ApiClient({
    required TokenStore tokens,
    required ConnectivityService connectivity,
    Dio? dio,
    String? baseUrl,
    List<Duration>? retryDelays,
    String Function()? language,
  })  : tokens = tokens,
        wake = ServerWakeNotifier(),
        dio = dio ?? Dio() {
    final opts = BaseOptions(
      baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      sendTimeout: AppConfig.connectTimeout,
      contentType: 'application/json',
      responseType: ResponseType.json,
      headers: {'Accept': 'application/json'},
      // We map every non-2xx ourselves through the interceptors.
      validateStatus: (s) => s != null && s >= 200 && s < 300,
    );
    this.dio.options = opts;
    final bare = Dio(opts.copyWith());
    refresher = TokenRefresher(tokens, bare);
    this.dio.interceptors.addAll([
      if (language != null) _LanguageInterceptor(language),
      _AuthInterceptor(this.dio, tokens, refresher),
      _ColdStartRetryInterceptor(this.dio, wake, connectivity, delays: retryDelays ?? const [Duration(seconds: 2), Duration(seconds: 5), Duration(seconds: 9)]),
      _ErrorMapperInterceptor(connectivity),
      if (AppConfig.apiLogs && kDebugMode) _SafeLogInterceptor(),
    ]);
  }

  final TokenStore tokens;
  final Dio dio;
  final ServerWakeNotifier wake;
  late final TokenRefresher refresher;
  final Map<String, Future<dynamic>> _inflight = {};

  Stream<void> get onSessionExpired => refresher.onSessionExpired;

  /// GET with in-flight de-duplication (identical concurrent GETs share one request).
  Future<dynamic> get(String path, {Map<String, dynamic>? query, bool auth = true, CancelToken? cancel}) {
    final q = <String, dynamic>{...?query}..removeWhere((k, v) => v == null || (v is String && v.isEmpty));
    final key = '$auth|${auth ? tokens.generation : 0}|$path|${(q.entries.toList()..sort((a, b) => a.key.compareTo(b.key))).map((e) => '${e.key}=${e.value}').join('&')}';
    if (cancel == null && _inflight.containsKey(key)) return _inflight[key]!;
    final f = _send('GET', path, query: q, auth: auth, cancel: cancel);
    if (cancel == null) {
      _inflight[key] = f;
      f.whenComplete(() => _inflight.remove(key)).ignore();
    }
    return f;
  }

  Future<dynamic> post(String path, {Object? body, Map<String, dynamic>? query, bool auth = true, bool idempotent = false, CancelToken? cancel}) =>
      _send('POST', path, body: body, query: query, auth: auth, idempotent: idempotent, cancel: cancel);
  Future<dynamic> put(String path, {Object? body, bool auth = true, bool idempotent = true}) => _send('PUT', path, body: body, auth: auth, idempotent: idempotent);
  Future<dynamic> patch(String path, {Object? body, bool auth = true}) => _send('PATCH', path, body: body, auth: auth);
  Future<dynamic> delete(String path, {bool auth = true, bool idempotent = true}) => _send('DELETE', path, auth: auth, idempotent: idempotent);

  Future<dynamic> _send(String method, String path,
      {Object? body, Map<String, dynamic>? query, bool auth = true, bool idempotent = false, CancelToken? cancel}) async {
    final timing = developer.TimelineTask()..start('Dialoo API request', arguments: {'method': method});
    try {
      final res = await dio.request<dynamic>(
        path,
        data: body,
        queryParameters: query,
        cancelToken: cancel,
        options: Options(method: method, extra: {'auth': auth, 'idempotent': idempotent, if (auth) 'sessionGeneration': tokens.generation}),
      );
      if (auth && res.requestOptions.extra['sessionGeneration'] != tokens.generation) {
        throw ApiException(ApiErrorKind.unknown, 'Something went wrong. Please try again.');
      }
      return res.data;
    } on DioException catch (e) {
      final err = e.error;
      if (err is ApiException) throw err;
      throw ApiException(ApiErrorKind.unknown, 'Something went wrong. Please try again.');
    } finally {
      timing.finish();
    }
  }

  void dispose() => refresher.dispose();
}

/// Tells the API which language the user reads, so error bodies can carry a reviewed `localizedError`.
/// Read per request: switching language takes effect immediately without rebuilding the client.
class _LanguageInterceptor extends Interceptor {
  _LanguageInterceptor(this._language);
  final String Function() _language;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Accept-Language'] = _language() == 'hi' ? 'hi-IN,hi;q=0.9,en;q=0.5' : 'en-IN,en;q=0.9';
    handler.next(options);
  }
}
