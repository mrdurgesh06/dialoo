import 'dart:developer' as developer;
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/json.dart';
import 'tracking_data.dart';

// ───────────────────────── Customer / partner live VIEW of one booking ─────────────────────────

class TrackingView {
  const TrackingView(
      {this.snap,
      this.live,
      this.route = const [],
      this.etaMinutes,
      this.remainingMeters,
      this.link = SocketLink.connecting,
      this.reached = false,
      this.ended = false,
      this.error,
      this.lastUpdate});
  final TrackingSnapshot? snap;
  final LatLng? live;
  final List<LatLng> route;
  final int? etaMinutes, remainingMeters;
  final SocketLink link;
  final bool reached, ended;
  final Object? error;
  final DateTime? lastUpdate;

  TrackingView copy(
          {TrackingSnapshot? snap,
          LatLng? live,
          List<LatLng>? route,
          int? etaMinutes,
          int? remainingMeters,
          SocketLink? link,
          bool? reached,
          bool? ended,
          Object? error,
          bool clearError = false,
          DateTime? lastUpdate}) =>
      TrackingView(
        snap: snap ?? this.snap,
        live: live ?? this.live,
        route: route ?? this.route,
        etaMinutes: etaMinutes ?? this.etaMinutes,
        remainingMeters: remainingMeters ?? this.remainingMeters,
        link: link ?? this.link,
        reached: reached ?? this.reached,
        ended: ended ?? this.ended,
        error: clearError ? null : (error ?? this.error),
        lastUpdate: lastUpdate ?? this.lastUpdate,
      );

  bool get arrived => snap?.arrived ?? false;
  bool get active => snap?.active ?? false;
}

/// WebSocket is primary; REST polling (6 s) runs ONLY while the socket is down. Full state is re-fetched on every reconnect.
class TrackingFeedController extends StateNotifier<TrackingView> {
  TrackingFeedController(this._repo, this._socket, this.bookingId)
      : super(const TrackingView()) {
    _init();
  }
  final TrackingRepository _repo;
  final TrackingSocket _socket;
  final int bookingId;
  int _seq = 0;
  int _fetchGeneration = 0;
  bool _fetching = false;
  Timer? _poll;
  StreamSubscription<SocketLink>? _linkSub;

  Future<void> _init() async {
    _socket.subscribeBooking(bookingId, _onMessage);
    _linkSub = _socket.link.listen((l) {
      if (!mounted) return;
      state = state.copy(link: l);
      if (l == SocketLink.connected) {
        _poll?.cancel();
        _poll = null;
        _fetch();
      } else {
        _startPolling();
      }
    });
    state = state.copy(link: _socket.state);
    if (!_socket.connected) _startPolling();
    final timing = developer.TimelineTask()..start('Dialoo tracking initialization');
    try {
      await Future.wait([_fetch(), _socket.ensureConnected()]);
    } finally {
      timing.finish();
    }
  }

  void _startPolling() {
    _poll ??= Timer.periodic(const Duration(seconds: 6), (_) {
      if (!_fetching && !state.ended) unawaited(_fetch());
    });
  }

  Future<void> _fetch() async {
    final generation = ++_fetchGeneration;
    _fetching = true;
    try {
      final s = await _repo.snapshot(bookingId);
      if (!mounted || generation != _fetchGeneration) return;
      var v = state.copy(
          snap: s, clearError: true, reached: s.reached || state.reached);
      final p = s.provider;
      if (p != null) {
        final seq = toInt(p['seq']) ?? 0;
        final la = toDouble(p['lat']), lo = toDouble(p['lng']);
        if ((seq > _seq || v.lastUpdate == null) && la != null && lo != null) {
          _seq = seq;
          final age = toInt(p['ageSeconds']);
          v = v.copy(live: LatLng(la, lo), lastUpdate: age == null
              ? (seq > 0 && v.lastUpdate == null ? DateTime.now() : v.lastUpdate)
              : DateTime.now().subtract(Duration(seconds: math.max(0, age))));
        }
      }
      final r = s.route;
      if (r.isNotEmpty) v = v.copy(route: r);
      v = v.copy(
          etaMinutes: s.etaMinutes ?? v.etaMinutes,
          remainingMeters: s.remainingMeters ?? v.remainingMeters);
      if (!s.active && s.journeyState == 'ENDED') v = v.copy(ended: true);
      state = v;
    } catch (e) {
      if (mounted && generation == _fetchGeneration) {
        state = state.copy(error: e);
      }
    } finally {
      if (generation == _fetchGeneration) _fetching = false;
    }
  }

  void _onMessage(JsonMap m) {
    if (!mounted) return;
    switch (m['type']) {
      case 'location':
        final seq = toInt(m['seq']) ?? 0;
        if (seq <= _seq) return; // duplicate / out-of-order frame
        final la = toDouble(m['lat']), lo = toDouble(m['lng']);
        if (la == null || lo == null) return;
        _seq = seq;
        state = state.copy(
            live: LatLng(la, lo),
            lastUpdate: DateTime.now(),
            etaMinutes: toInt(m['etaMinutes']),
            remainingMeters: toInt(m['remainingMeters']));
        break;
      case 'route':
        state = state.copy(
            route: parseRoute(m['route']),
            etaMinutes: toInt(m['etaMinutes']),
            remainingMeters: toInt(m['remainingMeters']));
        break;
      case 'reached':
        state = state.copy(reached: true);
        break;
      case 'arrived':
      case 'ended':
      case 'started':
        _fetch();
        break;
    }
  }

  Future<void> refresh() => _fetch();

  @override
  void dispose() {
    _poll?.cancel();
    _linkSub?.cancel();
    _socket.unsubscribeBooking(bookingId);
    super.dispose();
  }
}

final trackingFeedProvider = StateNotifierProvider.autoDispose
    .family<TrackingFeedController, TrackingView, int>((ref, id) {
  final socket = ref.watch(trackingSocketProvider);
  final c =
      TrackingFeedController(ref.watch(trackingRepositoryProvider), socket, id);
  return c;
});

// ───────────────────────── Partner live location SHARING ─────────────────────────

class SharerState {
  const SharerState(
      {this.bookingId,
      this.active = false,
      this.lastFixAt,
      this.pending = 0,
      this.problem});
  final int? bookingId;
  final bool active;
  final DateTime? lastFixAt;
  final int pending;
  final String?
      problem; // permission_denied | services_off | session_ended | error
}

/// Pure helper so the throttling rule is unit-testable: moving -> gps interval, stationary -> slower interval.
bool shouldSendFix(
    {required DateTime now,
    required DateTime? lastSent,
    required double? speed,
    required TrackingConfig cfg}) {
  if (lastSent == null) return true;
  final stationary = (speed ?? 0) < 1.0;
  final gap = Duration(
      seconds:
          stationary ? cfg.stationaryIntervalSeconds : cfg.gpsIntervalSeconds);
  return now.difference(lastSent) >= gap - const Duration(milliseconds: 500);
}

/// Streams the partner's GPS while a booking is ON_THE_WAY.
///  Android: Geolocator foreground service + persistent notification. iOS: background location updates (UIBackgroundModes=location).
///  Transport: STOMP frame when connected, otherwise HTTPS fallback; failed fixes are buffered (max 20, max 100 s old) and flushed in order.
class PartnerLocationSharer extends StateNotifier<SharerState> {
  PartnerLocationSharer(this._repo, this._socket) : super(const SharerState());
  final TrackingRepository _repo;
  final TrackingSocket _socket;

  StreamSubscription<Position>? _sub;
  TrackingConfig _cfg = const TrackingConfig();
  int? _sessionId;
  int _lastSeq = 0;
  DateTime? _lastSent;
  final List<LocationFix> _buffer = [];
  int _generation = 0;
  int? _startingBookingId;
  int? _flushingGeneration;

  bool _isCurrent(int generation) => mounted && _generation == generation;

  Future<void> start(int bookingId) async {
    if (!mounted || _startingBookingId == bookingId ||
        (state.active && state.bookingId == bookingId)) {
      return;
    }
    final stopped = stop();
    final generation = _generation;
    _startingBookingId = bookingId;
    try {
      await stopped;
      if (_isCurrent(generation)) await _start(bookingId, generation);
    } catch (_) {
      if (_isCurrent(generation)) {
        state = SharerState(bookingId: bookingId, problem: 'error');
      }
    } finally {
      if (_isCurrent(generation)) _startingBookingId = null;
    }
  }

  Future<void> _start(int bookingId, int generation) async {
    final perm = await _ensurePermission();
    if (!_isCurrent(generation)) return;
    if (perm != null) {
      state = SharerState(bookingId: bookingId, problem: perm);
      return;
    }
    try {
      final config = await _repo.config();
      if (!_isCurrent(generation)) return;
      final snap = await _repo.start(bookingId);
      if (!_isCurrent(generation)) return;
      _cfg = config;
      _sessionId = snap.sessionId;
    } catch (e) {
      if (!_isCurrent(generation)) return;
      state = SharerState(
          bookingId: bookingId,
          problem: (e is ApiException && e.kind == ApiErrorKind.badRequest)
              ? 'session_ended'
              : 'error');
      return;
    }
    unawaited(_socket.connect());
    final settings = defaultTargetPlatformIsIOS()
        ? AppleSettings(
            accuracy: LocationAccuracy.high,
            activityType: ActivityType.automotiveNavigation,
            distanceFilter: 0,
            pauseLocationUpdatesAutomatically: false,
            showBackgroundLocationIndicator: true,
            allowBackgroundLocationUpdates: true,
          )
        : AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 0,
            intervalDuration: Duration(seconds: _cfg.gpsIntervalSeconds),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Dialoo',
              notificationText:
                  'Sharing your live location for an active booking',
              notificationChannelName: 'Live location',
              enableWakeLock: true,
              setOngoing: true,
            ),
          );
    _sub = Geolocator.getPositionStream(locationSettings: settings).listen(
      (p) {
        if (_isCurrent(generation)) _onPosition(bookingId, p);
      },
      onError: (_) {
        if (_isCurrent(generation)) {
          state = SharerState(bookingId: bookingId, problem: 'services_off');
        }
      },
      cancelOnError: true,
    );
    state = SharerState(bookingId: bookingId, active: true);
  }

  /// Returns a problem code or null when tracking is allowed.
  Future<String?> _ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return 'services_off';
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      return 'permission_denied';
    }
    // Background ("always") access is requested best-effort so tracking survives the screen turning off; foreground-only still works.
    try {
      if (p == LocationPermission.whileInUse) {
        await Permission.locationAlways.request();
      }
    } catch (_) {}
    return null;
  }

  void _onPosition(int bookingId, Position p) {
    final now = DateTime.now();
    if (p.accuracy > _cfg.maxAccuracyMeters) {
      return; // server rejects these anyway (max-accuracy-meters)
    }
    if (!shouldSendFix(
        now: now, lastSent: _lastSent, speed: p.speed, cfg: _cfg)) {
      return;
    }
    _lastSent = now;
    // Monotonic millisecond counter: survives app restarts (server requires strictly growing sequence numbers).
    _lastSeq = math.max(_lastSeq + 1, now.millisecondsSinceEpoch);
    final fix = LocationFix(
        lat: p.latitude,
        lng: p.longitude,
        accuracy: p.accuracy,
        speed: p.speed < 0 ? 0 : p.speed,
        heading: p.heading < 0 ? null : p.heading,
        timestampMs: p.timestamp.millisecondsSinceEpoch,
        seq: _lastSeq);
    _buffer.add(fix);
    if (_buffer.length > 20) _buffer.removeAt(0);
    unawaited(_flush(bookingId, _generation));
  }

  Future<void> _flush(int bookingId, int generation) async {
    if (_flushingGeneration == generation) return;
    _flushingGeneration = generation;
    try {
      while (_buffer.isNotEmpty && _isCurrent(generation)) {
        final f = _buffer.first;
        if (DateTime.now().millisecondsSinceEpoch - f.timestampMs > 100000) {
          _buffer.removeAt(
              0); // too old: the server would reject it (max-fix-age 120 s)
          continue;
        }
        if (_socket.sendLocation(bookingId, _sessionId, f)) {
          _buffer.removeAt(0);
          continue;
        }
        try {
          final r = await _repo.ping(bookingId, f, sessionId: _sessionId);
          if (!_isCurrent(generation)) return;
          _buffer.remove(f);
          if (r['result'] == 'RATE_LIMITED') break;
        } on ApiException catch (e) {
          if (!_isCurrent(generation)) return;
          if (e.kind == ApiErrorKind.forbidden ||
              e.message == 'Booking not found or journey not active' ||
              e.message == 'This tracking session has ended. Restart sharing.') {
            final stopped = stop();
            final stoppedGeneration = _generation;
            await stopped;
            if (_isCurrent(stoppedGeneration)) {
              state =
                  SharerState(bookingId: bookingId, problem: 'session_ended');
            }
            return;
          }
          if (e.kind == ApiErrorKind.badRequest) {
            _buffer.remove(f);
            continue;
          }
          break; // network trouble: keep the buffer and retry with the next fix
        }
      }
      if (_isCurrent(generation)) {
        state = SharerState(
            bookingId: bookingId,
            active: state.active,
            lastFixAt: DateTime.now(),
            pending: _buffer.length);
      }
    } finally {
      if (_flushingGeneration == generation) _flushingGeneration = null;
    }
  }

  Future<void> stop() async {
    ++_generation;
    _startingBookingId = null;
    final subscription = _sub;
    _sub = null;
    _buffer.clear();
    _lastSent = null;
    _sessionId = null;
    if (mounted && state.active) {
      state = SharerState(bookingId: state.bookingId);
    }
    await subscription?.cancel();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

bool defaultTargetPlatformIsIOS() =>
    defaultTargetPlatform == TargetPlatform.iOS;

final partnerSharerProvider =
    StateNotifierProvider<PartnerLocationSharer, SharerState>((ref) =>
        PartnerLocationSharer(ref.watch(trackingRepositoryProvider),
            ref.watch(trackingSocketProvider)));
