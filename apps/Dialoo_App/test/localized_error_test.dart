import 'dart:typed_data';

import 'package:dialoo/core/network/api_client.dart';
import 'package:dialoo/core/network/api_exception.dart';
import 'package:dialoo/core/network/connectivity_service.dart';
import 'package:dialoo/core/storage/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const _english = 'Wrong start code. Ask the customer for the 4-digit code shown in their app.';
const _hindi = 'स्टार्ट कोड गलत है। ग्राहक से उनके ऐप में दिखाया गया 4 अंकों का कोड पूछें।';

class _RejectingAdapter implements HttpClientAdapter {
  final languages = <Object?>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    languages.add(options.headers['Accept-Language']);
    final hindi = '${options.headers['Accept-Language']}'.startsWith('hi');
    return ResponseBody.fromString(
        hindi ? '{"error":"$_english","localizedError":"$_hindi"}' : '{"error":"$_english"}', 400,
        headers: {Headers.contentTypeHeader: ['application/json; charset=utf-8']});
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('localizedError is displayed while the English message stays matchable', () {
    final e = ApiException.fromResponse(400, {'error': _english, 'localizedError': _hindi});
    expect(e.message, _english);
    expect(e.message.startsWith('Wrong start code.'), isTrue);
    expect(e.displayMessage, _hindi);
  });

  test('without localizedError, or for transport fallbacks, the English message is displayed', () {
    expect(ApiException.fromResponse(400, {'error': _english}).displayMessage, _english);
    final unavailable = ApiException.fromResponse(503, {'error': 'x', 'localizedError': 'y'});
    expect(unavailable.localizedMessage, isNull, reason: 'the app shows its own localized title for outages');
  });

  test('every request carries the language selected at request time', () async {
    var language = 'en';
    final adapter = _RejectingAdapter();
    final client = ApiClient(
      tokens: MemoryTokenStore(),
      connectivity: AlwaysOnlineConnectivity(),
      baseUrl: 'https://example.test',
      dio: Dio()..httpClientAdapter = adapter,
      language: () => language,
      retryDelays: const [],
    );
    addTearDown(client.dispose);

    Future<ApiException> failure() async {
      try {
        await client.get('/bookings/1', auth: false);
      } on ApiException catch (e) {
        return e;
      }
      throw StateError('expected an ApiException');
    }

    expect((await failure()).displayMessage, _english);
    language = 'hi';
    final hindi = await failure();
    expect(hindi.displayMessage, _hindi);
    expect(hindi.message, _english);
    expect(adapter.languages, ['en-IN,en;q=0.9', 'hi-IN,hi;q=0.9,en;q=0.5']);
  });
}
