import 'dart:developer' as developer;
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/api_client.dart';
import '../providers.dart';
import '../../features/auth/domain/app_user.dart';

@pragma('vm:entry-point')
Future<void> dialooBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) await Firebase.initializeApp();
  // Notification payloads are displayed by the OS in the background.
}

Future<void>? _foregroundInitialization;

Future<void> initializeForegroundPush() =>
    _foregroundInitialization ??= _initializeForegroundPush();

Future<void> _initializeForegroundPush() async {
  if (kIsWeb || (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS)) return;
  try {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(dialooBackgroundHandler);
  } catch (error) {
    debugPrint('Dialoo Firebase initialization failed: ${error.runtimeType}');
  }
}

String routeForPush(Map<String, dynamic> data, Actor actor) {
  final partner = actor == Actor.provider;
  final id = int.tryParse('${data['bookingId'] ?? ''}');
  if (id == null || id <= 0) return partner ? '/p/alerts' : '/c/alerts';
  final base = partner ? '/p/job/$id' : '/c/booking/$id';
  switch (data['targetScreen']) {
    case 'CHAT':
      return '$base/chat';
    case 'LIVE_TRACKING':
      return base;
    default:
      return base;
  }
}

final pushServiceProvider = Provider<PushService>((ref) {
  final service = PushService(ref.watch(apiClientProvider));
  ref.onDispose(service.dispose);
  return service;
});

class PushService {
  PushService(this._api);
  final ApiClient _api;
  static const _storage = FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true));

  // Serialized with token operations. Save the revision before issuing the request.
  Future<Map<String, dynamic>> _nextOperation() async {
    const key = 'dialoo.push.installation';
    final saved = await _storage.read(key: key);
    final parts = saved?.split(':');
    final random = Random.secure();
    final installation = parts?.first ??
        base64UrlEncode(List.generate(32, (_) => random.nextInt(256))).replaceAll('=', '');
    final revision = (parts == null ? 0 : int.parse(parts.last)) + 1;
    await _storage.write(key: key, value: '$installation:$revision');
    return {'installation': installation, 'revision': revision};
  }
  String? _registered;
  String? _registeredLanguage;
  String? _language;
  bool _active = false;
  bool _permissionRequested = false;
  bool _disposed = false;
  int _generation = 0;
  CancelToken? _registrationCancel;
  Future<void>? _registration;
  Future<void> _queue = Future<void>.value();
  StreamSubscription<String>? _refresh;
  bool get available =>
      !kIsWeb &&
      Firebase.apps.isNotEmpty &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _serialize(Future<void> Function() action) {
    _queue = _queue.then((_) async {
      try {
        await action();
      } catch (e) {
        debugPrint(
            'Dialoo push operation failed: ${e.runtimeType}; retry on resume.');
      }
    });
    return _queue;
  }

  Future<void> register(String language) {
    if (!available || _disposed) {
      debugPrint('Dialoo push unavailable.');
      return Future<void>.value();
    }
    _active = true;
    _language = language == 'hi' ? 'hi' : 'en';
    final generation = _generation;
    return _registration ??= _serialize(() async {
      if (!_isCurrent(generation)) return;
      final messaging = FirebaseMessaging.instance;
      var settings = await messaging.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.notDetermined ||
          (defaultTargetPlatform == TargetPlatform.android &&
              !_permissionRequested &&
              settings.authorizationStatus == AuthorizationStatus.denied)) {
        _permissionRequested = true;
        settings = await messaging.requestPermission();
      }
      debugPrint(
          'Dialoo push permission: ${settings.authorizationStatus.name}');
      if (!_isCurrent(generation) || settings.authorizationStatus == AuthorizationStatus.denied) return;
      _refresh ??= messaging.onTokenRefresh.listen((token) {
        unawaited(_serialize(() => _send(token, generation)));
      });
      final token = await messaging.getToken();
      debugPrint(
          'Dialoo FCM token present: ${token != null && token.isNotEmpty}');
      if (token != null) await _send(token, generation);
    }).whenComplete(() { if (generation == _generation) _registration = null; });
  }

  bool _isCurrent(int generation) => _active && !_disposed && generation == _generation;

  Future<void> _send(String token, int generation) async {
    if (!_isCurrent(generation) || token.isEmpty) return;
    final language = _language ?? 'en';
    if (_registered == token && _registeredLanguage == language) return;
    final operation = await _nextOperation();
    if (!_isCurrent(generation)) return;
    final cancel = CancelToken();
    _registrationCancel = cancel;
    final timing = developer.TimelineTask()..start('Dialoo FCM registration');
    try {
      await _api.post('/devices/push-installation',
          body: {
            ...operation,
            'token': token,
            'platform':
                defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID',
            'language': language,
          },
          cancel: cancel);
    } finally {
      timing.finish();
    }
    if (!_isCurrent(generation)) return;
    _registered = token;
    _registeredLanguage = language;
    debugPrint('Dialoo FCM registration succeeded.');
  }

  void deactivate() {
    _generation++;
    _registrationCancel?.cancel();
    _registrationCancel = null;
    _registration = null;
    _active = false;
    _registeredLanguage = null;
    unawaited(_refresh?.cancel());
    _refresh = null;
  }

  Future<void> unregister() {
    deactivate();
    final generation = _generation;
    final session = _api.tokens.generation;
    bool current() => generation == _generation && !_active && session == _api.tokens.generation;
    return _serialize(() async {
      if (!available || !current()) return;
      final operation = await _nextOperation();
      if (!current()) return;
      try {
        await _api.post('/devices/push-installation', body: operation);
      } finally {
        if (current()) {
          _registered = null;
          // Invalidate the installation token even if server removal failed.
          await FirebaseMessaging.instance.deleteToken();
        }
      }
    });
  }

  void dispose() {
    _disposed = true;
    deactivate();
  }
}
