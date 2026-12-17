import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stores the JWT access token and the rotating refresh token. Passwords / OTPs are never stored.
abstract class TokenStore {
  int get generation;
  Future<String?> get accessToken;
  Future<String?> get refreshToken;
  Future<void> save({required String access, required String refresh, bool rotation = false});
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage])
      : _s = storage ?? const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));
  final FlutterSecureStorage _s;
  static const _a = 'dialoo.access';
  static const _r = 'dialoo.refresh';
  int _generation = 0;
  @override
  int get generation => _generation;
  String? _accessCache;
  String? _refreshCache;
  bool _loaded = false;

  Future<void>? _loading;
  Future<void> _writes = Future<void>.value();

  Future<void> _persist(Future<void> Function() write) {
    final operation = _writes.then((_) => write());
    _writes = operation.then<void>((_) {}, onError: (Object _) {});
    return operation;
  }

  Future<void> _load() {
    if (_loaded) return Future.value();
    return _loading ??= _readTokens().whenComplete(() => _loading = null);
  }

  Future<void> _readTokens() async {
    try {
      final stored = await Future.wait([_s.read(key: _a), _s.read(key: _r)]);
      if (_loaded) return; // A login or logout already replaced these values.
      _accessCache = stored[0];
      _refreshCache = stored[1];
    } catch (_) {
      if (_loaded) return;
      _accessCache = null;
      _refreshCache = null;
    }
    _loaded = true;
  }

  @override
  Future<String?> get accessToken async {
    await _load();
    return _accessCache;
  }

  @override
  Future<String?> get refreshToken async {
    await _load();
    return _refreshCache;
  }

  @override
  Future<void> save({required String access, required String refresh, bool rotation = false}) async {
    if (!rotation) _generation++;
    _accessCache = access;
    _refreshCache = refresh;
    _loaded = true;
    await _persist(() async {
      await _s.write(key: _a, value: access);
      await _s.write(key: _r, value: refresh);
    });
  }

  @override
  Future<void> clear() async {
    _generation++;
    _accessCache = null;
    _refreshCache = null;
    _loaded = true;
    try {
      await _persist(() async {
        await _s.delete(key: _a);
        await _s.delete(key: _r);
      });
    } catch (_) {}
  }
}

/// Used by tests.
class MemoryTokenStore implements TokenStore {
  int _generation = 0;
  @override
  int get generation => _generation;
  String? _a;
  String? _r;
  @override
  Future<String?> get accessToken async => _a;
  @override
  Future<String?> get refreshToken async => _r;
  @override
  Future<void> save({required String access, required String refresh, bool rotation = false}) async {
    if (!rotation) _generation++;
    _a = access;
    _r = refresh;
  }

  @override
  Future<void> clear() async {
    _generation++;
    _a = null;
    _r = null;
  }
}
