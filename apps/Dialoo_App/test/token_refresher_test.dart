import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dialoo/core/network/api_client.dart';
import 'package:dialoo/core/storage/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.handler);
  final Future<ResponseBody> Function(RequestOptions) handler;
  int calls = 0;
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) {
    calls++;
    return handler(o);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object body) => ResponseBody.fromString(jsonEncode(body), status, headers: {Headers.contentTypeHeader: ['application/json']});

void main() {
  test('concurrent refreshes share ONE /auth/refresh call and store rotated tokens', () async {
    final store = MemoryTokenStore();
    await store.save(access: 'a0', refresh: 'r0');
    final adapter = _Adapter((o) async {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      return _json(200, {'token': 'a1', 'refreshToken': 'r1'});
    });
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter;
    final r = TokenRefresher(store, dio);
    final res = await Future.wait([r.refresh(), r.refresh(), r.refresh()]);
    expect(res, [true, true, true]);
    expect(adapter.calls, 1);
    expect(await store.accessToken, 'a1');
    expect(await store.refreshToken, 'r1');
  });

  test('401 from refresh clears tokens and emits sessionExpired', () async {
    final store = MemoryTokenStore();
    await store.save(access: 'a0', refresh: 'r0');
    final dio = Dio(BaseOptions(baseUrl: 'http://x', validateStatus: (s) => s != null && s < 300))..httpClientAdapter = _Adapter((_) async => _json(401, {'error': 'bad'}));
    final r = TokenRefresher(store, dio);
    final expired = r.onSessionExpired.first;
    expect(await r.refresh(), false);
    await expired.timeout(const Duration(seconds: 1));
    expect(await store.refreshToken, isNull);
  });

  test('network failure keeps tokens (user is NOT logged out)', () async {
    final store = MemoryTokenStore();
    await store.save(access: 'a0', refresh: 'r0');
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = _Adapter((o) async => throw DioException(requestOptions: o, type: DioExceptionType.connectionError));
    final r = TokenRefresher(store, dio);
    expect(await r.refresh(), false);
    expect(await store.refreshToken, 'r0');
  });
}
