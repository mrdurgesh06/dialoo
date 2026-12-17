import 'package:flutter_test/flutter_test.dart';
import 'package:dialoo/core/push/push_service.dart';
import 'package:dialoo/features/auth/domain/app_user.dart';
import 'package:dialoo/features/booking/active_bookings.dart';

void main() {
  group('routeForPush', () {
    test(
        'customer travelling -> live tracking',
        () => expect(
            routeForPush({'bookingId': '7', 'targetScreen': 'LIVE_TRACKING'},
                Actor.customer),
            '/c/booking/7'));
    test(
        'arrival -> booking details (start code section)',
        () => expect(
            routeForPush(
                {'bookingId': '7', 'targetScreen': 'BOOKING_START_CODE'},
                Actor.customer),
            '/c/booking/7'));
    test(
        'partner request -> job',
        () => expect(
            routeForPush({'bookingId': '9', 'targetScreen': 'PARTNER_REQUEST'},
                Actor.provider),
            '/p/job/9'));
    test(
        'chat for partner',
        () => expect(
            routeForPush(
                {'bookingId': '9', 'targetScreen': 'CHAT'}, Actor.provider),
            '/p/job/9/chat'));
    test('no booking id -> alerts',
        () => expect(routeForPush({}, Actor.customer), '/c/alerts'));
  });
  group('active bookings', () {
    test('terminal bookings are dropped and arrived sorts first', () {
      final out = sortActive([
        {'id': 1, 'status': 'REQUESTED'},
        {'id': 2, 'status': 'COMPLETED'},
        {'id': 3, 'status': 'ON_THE_WAY', 'journey_state': 'ARRIVED'},
        {'id': 4, 'status': 'ON_THE_WAY', 'journey_state': 'ACTIVE'},
        {'id': 5, 'status': 'CANCELLED'},
      ]);
      expect(out.map((b) => b['id']).toList(), [3, 4, 1]);
    });
  });
}
