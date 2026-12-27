import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../auth/application/session_controller.dart';

/// Tunables served by GET /tracking/config (TrackingProperties on the server). Defaults match application.yml.
class TrackingConfig {
  const TrackingConfig(
      {this.gpsIntervalSeconds = 10,
      this.stationaryIntervalSeconds = 30,
      this.minDistanceMeters = 15,
      this.staleWarningSeconds = 30,
      this.unavailableSeconds = 90,
      this.arrivalRadiusMeters = 100,
      this.maxAccuracyMeters = 100,
      this.presenceIntervalSeconds = 30});
  final int gpsIntervalSeconds,
      stationaryIntervalSeconds,
      minDistanceMeters,
      staleWarningSeconds,
      unavailableSeconds,
      arrivalRadiusMeters,
      maxAccuracyMeters,
      presenceIntervalSeconds;
  factory TrackingConfig.fromJson(JsonMap j) => TrackingConfig(
        gpsIntervalSeconds: toInt(j['gpsIntervalSeconds']) ?? 10,
        stationaryIntervalSeconds: toInt(j['stationaryIntervalSeconds']) ?? 30,
        minDistanceMeters: toInt(j['minDistanceMeters']) ?? 15,
        staleWarningSeconds: toInt(j['staleWarningSeconds']) ?? 30,
        unavailableSeconds: toInt(j['unavailableSeconds']) ?? 90,
        arrivalRadiusMeters: toInt(j['arrivalRadiusMeters']) ?? 100,
        maxAccuracyMeters: toInt(j['maxAccuracyMeters']) ?? 100,
        presenceIntervalSeconds: toInt(j['presenceIntervalSeconds']) ?? 30,
      );
}

/// GET /bookings/{id}/tracking (TrackingSessionService.snapshot).
class TrackingSnapshot {
  const TrackingSnapshot(this.raw);
  final JsonMap raw;
  String get status => toStr(raw['status']) ?? '';
  String get role => toStr(raw['role']) ?? '';
  JsonMap get journey => asMap(raw['journey']);

  /// NONE | ACTIVE | ARRIVED | ENDED (server-defined). Anything but ACTIVE means "not sharing".
  String get journeyState => toStr(journey['state']) ?? 'NONE';
  int? get sessionId => toInt(journey['sessionId']);
  bool get active => journeyState == 'ACTIVE';
  bool get arrived => toBool(raw['arrived']) || journeyState == 'ARRIVED';
  bool get reached => toBool(raw['reached']);
  JsonMap get partner => asMap(raw['partner']);
  LatLng? get destination {
    final d = asMap(raw['destination']);
    final la = toDouble(d['lat']), lo = toDouble(d['lng']);
    return la == null || lo == null ? null : LatLng(la, lo);
  }

  String? get destinationAddress => toStr(asMap(raw['destination'])['address']);
  JsonMap? get provider =>
      raw['provider'] is Map ? asMap(raw['provider']) : null;
  String get connection => toStr(raw['connection']) ?? 'WAITING';
  int? get fallbackEta => toInt(raw['fallbackEtaMinutes']);
  int? get etaMinutes => toInt(raw['etaMinutes']);
  int? get remainingMeters => toInt(raw['remainingMeters']);
  List<LatLng> get route => parseRoute(raw['route']);
}

/// Route payload: {coordinates:[[lat,lng],...], distanceMeters, durationSeconds, source, computedAt}
List<LatLng> parseRoute(Object? route) {
  if (route is! Map) return const [];
  final c = route['coordinates'];
  if (c is! List) return const [];
  final out = <LatLng>[];
  for (final p in c) {
    if (p is List && p.length >= 2) {
      final a = toDouble(p[0]), b = toDouble(p[1]);
      if (a != null && b != null) out.add(LatLng(a, b));
    } else if (p is Map) {
      final a = toDouble(p['lat']), b = toDouble(p['lng']);
      if (a != null && b != null) out.add(LatLng(a, b));
    }
  }
  return out;
}

class LocationFix {
  const LocationFix(
      {required this.lat,
      required this.lng,
      this.accuracy,
      this.speed,
      this.heading,
      required this.timestampMs,
      required this.seq});
  final double lat, lng;
  final double? accuracy, speed, heading;
  final int timestampMs, seq;

  /// LocationUpdate record: identical payload for the STOMP frame and the HTTPS fallback.
  JsonMap toJson({int? bookingId, int? sessionId}) => {
        if (bookingId != null) 'bookingId': bookingId,
        if (sessionId != null) 'trackingSessionId': sessionId,
        'latitude': lat,
        'longitude': lng,
        if (accuracy != null) 'accuracy': accuracy,
        if (speed != null) 'speed': speed,
        if (heading != null) 'heading': heading,
        'timestamp': timestampMs,
        'sequenceNumber': seq,
      };
}

class TrackingRepository {
  TrackingRepository(this._api);
  final ApiClient _api;

  TrackingConfig? _cachedConfig;
  DateTime? _configExpires;

  Future<TrackingConfig> config() async {
    final cached = _cachedConfig;
    if (cached != null && _configExpires?.isAfter(DateTime.now()) == true) return cached;
    try {
      final value = TrackingConfig.fromJson(asMap(await _api.get('/tracking/config')));
      _cachedConfig = value;
      _configExpires = DateTime.now().add(const Duration(minutes: 5));
      return value;
    } catch (_) {
      return const TrackingConfig();
    }
  }

  Future<TrackingSnapshot> snapshot(int bookingId) async =>
      TrackingSnapshot(asMap(await _api.get('/bookings/$bookingId/tracking')));
  Future<TrackingSnapshot> start(int bookingId) async =>
      TrackingSnapshot(asMap(await _api
          .post('/bookings/$bookingId/tracking/start', idempotent: true)));
  Future<JsonMap> arrive(int bookingId, {bool manual = false}) async =>
      asMap(await _api.post('/bookings/$bookingId/tracking/arrive',
          query: {if (manual) 'manual': true}, idempotent: true));
  Future<void> stop(int bookingId) =>
      _api.post('/bookings/$bookingId/tracking/stop', idempotent: true);

  /// Partner GPS fix over HTTPS (fallback transport). Server de-duplicates by sequence number, so a re-send is harmless.
  Future<JsonMap> ping(int bookingId, LocationFix f, {int? sessionId}) async =>
      asMap(await _api.post('/bookings/$bookingId/tracking/location',
          body: f.toJson(bookingId: bookingId, sessionId: sessionId),
          idempotent: true));

  /// Online partner with no active journey: coarse presence for "nearby partners".
  Future<void> presence(double lat, double lng, double? accuracy) =>
      _api.post('/provider/location',
          body: {
            'latitude': lat,
            'longitude': lng,
            if (accuracy != null) 'accuracy': accuracy
          },
          idempotent: true);
}

final trackingRepositoryProvider = Provider<TrackingRepository>(
    (ref) => TrackingRepository(ref.watch(apiClientProvider)));
final trackingConfigProvider = FutureProvider<TrackingConfig>(
    (ref) => ref.watch(trackingRepositoryProvider).config());

enum SocketLink { connecting, connected, reconnecting, down }

/// STOMP-over-WebSocket client for the EXISTING /ws/tracking endpoint (WebSocketConfig.java). No new protocol is introduced.
///  - CONNECT carries "Authorization: Bearer {jwt}" (StompAuthInterceptor).
///  - SUBSCRIBE /topic/bookings/{id}/tracking, SEND /app/tracking/location (partner only), acks on /user/queue/tracking.
/// A fresh client (with a freshly refreshed JWT) is built on every reconnect, because STOMP headers are fixed per client.
class TrackingSocket {
  TrackingSocket(this._api);
  final ApiClient _api;
  StompClient? _client;
  bool _wantConnected = false;
  Timer? _retry;
  int _attempt = 0;
  int _connectionGeneration = 0;
  final _link = StreamController<SocketLink>.broadcast();
  final Map<String, void Function(JsonMap)> _subs = {};
  final Map<String, StompUnsubscribe> _active = {};
  SocketLink _state = SocketLink.down;

  Stream<SocketLink> get link => _link.stream;
  SocketLink get state => _state;
  bool get connected =>
      _state == SocketLink.connected && (_client?.connected ?? false);

  void _set(SocketLink s) {
    if (_state == s) return;
    _state = s;
    if (!_link.isClosed) _link.add(s);
  }

  Future<void> connect() async {
    if (_wantConnected) return;
    _wantConnected = true;
    await _open();
  }

  Future<void> _open() async {
    if (!_wantConnected) return;
    final generation = ++_connectionGeneration;
    bool current() => _wantConnected && generation == _connectionGeneration;
    void retry() { if (current()) _scheduleRetry(); }
    _set(_attempt == 0 ? SocketLink.connecting : SocketLink.reconnecting);
    try {
      // Any authenticated call guarantees a valid (refreshed if needed) access token before the CONNECT frame.
      await _api.get('/tracking/config');
      if (!current()) return;
      final token = await _api.tokens.accessToken;
      if (!current()) return;
      if (token == null) throw StateError('no token');
      _client?.deactivate();
      _active.clear();
      _client = StompClient(
        config: StompConfig(
          url: AppConfig.wsUrl,
          stompConnectHeaders: {'Authorization': 'Bearer $token'},
          heartbeatIncoming: const Duration(seconds: 10),
          heartbeatOutgoing: const Duration(seconds: 10),
          connectionTimeout: const Duration(seconds: 20),
          reconnectDelay:
              Duration.zero, // we manage reconnects (fresh token each time)
          onConnect: (_) {
            if (!current()) return;
            _retry?.cancel();
            _attempt = 0;
            _set(SocketLink.connected);
            _resubscribe();
          },
          onStompError: (_) => retry(),
          onWebSocketError: (_) => retry(),
          onWebSocketDone: () => retry(),
          onDisconnect: (_) => retry(),
        ),
      )..activate();
    } catch (_) {
      retry();
    }
  }

  void _scheduleRetry() {
    if (!_wantConnected || (_retry?.isActive ?? false)) return;
    _set(SocketLink.reconnecting);
    final secs = [2, 4, 8, 15, 30][_attempt.clamp(0, 4)];
    _attempt++;
    _retry = Timer(Duration(seconds: secs), _open);
  }

  /// Connects once if nobody has yet (Home screen needs the user queue even when no tracking screen is open).
  Future<void> ensureConnected() async {
    if (_wantConnected) return;
    await connect();
  }

  /// Generic destination subscription (e.g. /user/queue/bookings). Restored automatically after every reconnect.
  void subscribeDestination(String dest, void Function(JsonMap) onMessage) {
    _subs[dest] = onMessage;
    if (connected) _subscribe(dest);
  }

  void unsubscribeDestination(String dest) {
    _subs.remove(dest);
    final u = _active.remove(dest);
    try {
      u?.call();
    } catch (_) {}
  }

  void subscribeBooking(int bookingId, void Function(JsonMap) onMessage) {
    final dest = '/topic/bookings/$bookingId/tracking';
    _subs[dest] = onMessage;
    if (connected) _subscribe(dest);
  }

  void unsubscribeBooking(int bookingId) {
    final dest = '/topic/bookings/$bookingId/tracking';
    _subs.remove(dest);
    final u = _active.remove(dest);
    try {
      u?.call();
    } catch (_) {}
  }

  void _subscribe(String dest) {
    final cb = _subs[dest];
    final c = _client;
    if (cb == null || c == null || _active.containsKey(dest)) return;
    _active[dest] = c.subscribe(
      destination: dest,
      callback: (frame) {
        final b = frame.body;
        if (b == null) return;
        try {
          final decoded = jsonDecode(b);
          if (decoded is Map) cb(Map<String, dynamic>.from(decoded));
        } catch (_) {}
      },
    );
  }

  void _resubscribe() {
    _active.clear();
    for (final d in _subs.keys.toList()) {
      _subscribe(d);
    }
  }

  /// Partner location frame. Returns false when the socket is not usable so the caller falls back to HTTPS.
  bool sendLocation(int bookingId, int? sessionId, LocationFix f) {
    final c = _client;
    if (!connected || c == null) return false;
    try {
      c.send(
          destination: '/app/tracking/location',
          body:
              jsonEncode(f.toJson(bookingId: bookingId, sessionId: sessionId)));
      return true;
    } catch (_) {
      return false;
    }
  }

  void disconnect() {
    _wantConnected = false;
    _connectionGeneration++;
    _retry?.cancel();
    try {
      _client?.deactivate();
    } catch (_) {}
    _client = null;
    _active.clear();
    _set(SocketLink.down);
  }

  void dispose() {
    disconnect();
    _link.close();
  }
}

final trackingSocketProvider = Provider<TrackingSocket>((ref) {
  ref.watch(sessionProvider.select((session) => (session.user?.id, session.actor, session.isAuthed)));
  final s = TrackingSocket(ref.watch(apiClientProvider));
  ref.onDispose(s.dispose);
  return s;
});
