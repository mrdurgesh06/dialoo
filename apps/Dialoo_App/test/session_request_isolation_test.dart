import 'dart:async';
import 'dart:typed_data';

import 'package:dialoo/core/network/api_client.dart';
import 'package:dialoo/core/network/connectivity_service.dart';
import 'package:dialoo/core/storage/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class ControlledAdapter implements HttpClientAdapter {
  final firstStarted = Completer<void>();
  final first = Completer<ResponseBody>();
  final authorization = <Object?>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    authorization.add(options.headers['Authorization']);
    if (authorization.length == 1) {
      firstStarted.complete();
      return first.future;
    }
    return json('2');
  }

  static ResponseBody json(String value) => ResponseBody.fromString(value, 200,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});

  @override
  void close({bool force = false}) {}
}

void main() {
  test('a pending authenticated GET cannot coalesce across login boundaries', () async {
    final store = MemoryTokenStore();
    await store.save(access: 'old-session', refresh: 'old-refresh');
    final adapter = ControlledAdapter();
    final client = ApiClient(
      tokens: store,
      connectivity: AlwaysOnlineConnectivity(),
      baseUrl: 'https://example.test',
      dio: Dio()..httpClientAdapter = adapter,
    );
    addTearDown(client.dispose);

    final stale = client.get('/notifications/unread-count');
    final result = expectLater(stale, throwsA(anything));
    await adapter.firstStarted.future;
    await store.save(access: 'new-session', refresh: 'new-refresh');
    expect(await client.get('/notifications/unread-count'), 2);
    adapter.first.complete(ControlledAdapter.json('1'));
    await result;
    expect(adapter.authorization, ['Bearer old-session', 'Bearer new-session']);
  });
}
