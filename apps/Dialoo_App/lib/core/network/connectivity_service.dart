import 'package:connectivity_plus/connectivity_plus.dart';

/// Thin wrapper so tests can fake the OS network state.
/// IMPORTANT: this only says whether the phone has *a* network. It is never proof that the backend is reachable.
abstract class ConnectivityService {
  Future<bool> hasNetwork();
  Stream<bool> get onChanged;
}

class PlatformConnectivityService implements ConnectivityService {
  PlatformConnectivityService([Connectivity? c]) : _c = c ?? Connectivity();
  final Connectivity _c;
  Future<bool>? _pending;

  static bool _any(List<ConnectivityResult> r) => r.any((e) => e != ConnectivityResult.none);

  @override
  Future<bool> hasNetwork() => _pending ??= _check().whenComplete(() => _pending = null);

  Future<bool> _check() async {
    try {
      return _any(await _c.checkConnectivity());
    } catch (_) {
      return true; // if the platform check itself fails, do not claim "offline"
    }
  }

  @override
  Stream<bool> get onChanged => _c.onConnectivityChanged.map(_any).distinct();
}

class AlwaysOnlineConnectivity implements ConnectivityService {
  AlwaysOnlineConnectivity({this.online = true});
  bool online;
  @override
  Future<bool> hasNetwork() async => online;
  @override
  Stream<bool> get onChanged => const Stream.empty();
}
