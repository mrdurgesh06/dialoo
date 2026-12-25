import 'package:dialoo/features/tracking/tracking_controllers.dart';
import 'package:dialoo/features/tracking/tracking_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() {
  const cfg = TrackingConfig();
  final now = DateTime.utc(2026, 1, 1, 12);
  test('first fix is always sent', () => expect(shouldSendFix(now: now, lastSent: null, speed: 0, cfg: cfg), true));
  test('moving: respects gps interval', () {
    expect(shouldSendFix(now: now, lastSent: now.subtract(const Duration(seconds: 3)), speed: 8, cfg: cfg), false);
    expect(shouldSendFix(now: now, lastSent: now.subtract(const Duration(seconds: 10)), speed: 8, cfg: cfg), true);
  });
  test('stationary: slower interval', () {
    expect(shouldSendFix(now: now, lastSent: now.subtract(const Duration(seconds: 12)), speed: 0, cfg: cfg), false);
    expect(shouldSendFix(now: now, lastSent: now.subtract(const Duration(seconds: 30)), speed: 0.2, cfg: cfg), true);
  });
  test('parseRoute handles arrays, maps and garbage', () {
    expect(parseRoute({'coordinates': [[28.1, 78.2], [28.2, 78.3]]}).length, 2);
    expect(parseRoute({'coordinates': [{'lat': 1, 'lng': 2}]}).length, 1);
    expect(parseRoute(null), isEmpty);
    expect(parseRoute({'coordinates': 'x'}), isEmpty);
  });

  group('stationary heartbeat stays inside the delayed window', () {
    test('default config: stationary partner sends every 15 s, not 30 s', () {
      expect(shouldSendFix(now: now, lastSent: now.subtract(const Duration(seconds: 15)), speed: 0, cfg: cfg), true);
      expect(shouldSendFix(now: now, lastSent: now.subtract(const Duration(seconds: 10)), speed: 0, cfg: cfg), false);
    });
    test('a longer stale window keeps the configured stationary interval', () {
      const relaxed = TrackingConfig(staleWarningSeconds: 120, stationaryIntervalSeconds: 30);
      expect(shouldSendFix(now: now, lastSent: now.subtract(const Duration(seconds: 20)), speed: 0, cfg: relaxed), false);
      expect(shouldSendFix(now: now, lastSent: now.subtract(const Duration(seconds: 30)), speed: 0, cfg: relaxed), true);
    });
  });

  group('location freshness', () {
    const p = LatLng(28.1, 78.2);
    test('no fix is none, not live', () {
      expect(locationFreshness(live: null, ageSeconds: 3, cfg: cfg), LocationFreshness.none);
      expect(locationFreshness(live: p, ageSeconds: null, cfg: cfg), LocationFreshness.none);
    });
    test('thresholds follow the server config', () {
      expect(locationFreshness(live: p, ageSeconds: 30, cfg: cfg), LocationFreshness.live);
      expect(locationFreshness(live: p, ageSeconds: 31, cfg: cfg), LocationFreshness.delayed);
      expect(locationFreshness(live: p, ageSeconds: 91, cfg: cfg), LocationFreshness.unavailable);
    });
  });

  group('distance and ETA display', () {
    test('short distances are metres, never 0.0 km', () {
      expect(formatRemainingDistance(0), '10 m');
      expect(formatRemainingDistance(44), '40 m');
      expect(formatRemainingDistance(996), '1.0 km');
      expect(formatRemainingDistance(1000), '1.0 km');
      expect(formatRemainingDistance(4260), '4.3 km');
    });
    test('inside the arrival radius the UI says arriving, not "1 min"', () {
      expect(isArrivingNow(60, cfg), true);
      expect(isArrivingNow(101, cfg), false);
      expect(isArrivingNow(null, cfg), false);
    });

    TrackingView view({required int age, int? meters = 3200, String state = 'ACTIVE'}) => TrackingView(
        snap: TrackingSnapshot({'journey': {'state': state}}),
        live: const LatLng(28.1, 78.2),
        remainingMeters: meters,
        etaMinutes: meters == null ? null : 7,
        lastUpdate: now.subtract(Duration(seconds: age)));

    test('progress is shown for live and delayed fixes only', () {
      expect(view(age: 5).showProgress(now, cfg), true);
      expect(view(age: 60).showProgress(now, cfg), true);
      expect(view(age: 120).showProgress(now, cfg), false, reason: 'unavailable fix must not show a distance');
    });
    test('no route maths means no progress', () {
      expect(view(age: 5, meters: null).showProgress(now, cfg), false);
    });
    test('journey not active shows no progress', () {
      expect(view(age: 5, state: 'ENDED').showProgress(now, cfg), false);
    });
    test('clearProgress replaces old values with the new (possibly null) ones', () {
      final v = view(age: 5).copy(clearProgress: true, etaMinutes: null, remainingMeters: null);
      expect(v.remainingMeters, isNull);
      expect(v.etaMinutes, isNull);
      expect(view(age: 5).copy(etaMinutes: null).etaMinutes, 7, reason: 'plain copy keeps values');
    });
    test('clearLive drops position, route, progress and time', () {
      final v = view(age: 5).copy(route: const [LatLng(1, 1), LatLng(2, 2)]).copy(clearLive: true);
      expect(v.live, isNull);
      expect(v.route, isEmpty);
      expect(v.remainingMeters, isNull);
      expect(v.lastUpdate, isNull);
    });
  });

  group('partner sharing indicator', () {
    test('active without any delivered fix is waiting for GPS', () {
      expect(sharingStatus(const SharerState(bookingId: 1, active: true), now, cfg), SharingStatus.waitingForGps);
    });
    test('recent delivery is sharing', () {
      expect(sharingStatus(SharerState(bookingId: 1, active: true, lastFixAt: now.subtract(const Duration(seconds: 8))), now, cfg),
          SharingStatus.sharing);
    });
    test('failing delivery or an old last send is not-sending', () {
      expect(sharingStatus(SharerState(bookingId: 1, active: true, lastFixAt: now, deliveryFailing: true), now, cfg),
          SharingStatus.notSending);
      expect(sharingStatus(SharerState(bookingId: 1, active: true, lastFixAt: now.subtract(const Duration(seconds: 45))), now, cfg),
          SharingStatus.notSending);
    });
    test('problems and inactive state', () {
      expect(sharingStatus(const SharerState(bookingId: 1, problem: 'services_off'), now, cfg), SharingStatus.problem);
      expect(sharingStatus(const SharerState(), now, cfg), SharingStatus.off);
    });
  });
}
