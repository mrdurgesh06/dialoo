import 'package:dialoo/features/tracking/tracking_controllers.dart';
import 'package:dialoo/features/tracking/tracking_data.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
