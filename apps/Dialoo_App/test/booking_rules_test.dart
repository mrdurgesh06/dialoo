import 'package:dialoo/features/booking/booking_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('valid transitions', () {
    expect(BookingRules.canTransition('REQUESTED', 'ACCEPTED'), true);
    expect(BookingRules.canTransition('ACCEPTED', 'ON_THE_WAY'), true);
    expect(BookingRules.canTransition('ON_THE_WAY', 'IN_PROGRESS'), true);
    expect(BookingRules.canTransition('IN_PROGRESS', 'COMPLETED'), true);
  });
  test('invalid transitions', () {
    expect(BookingRules.canTransition('REQUESTED', 'COMPLETED'), false);
    expect(BookingRules.canTransition('COMPLETED', 'CANCELLED'), false);
    expect(BookingRules.canTransition('IN_PROGRESS', 'CANCELLED'), false);
  });
  test('customer cancel window', () {
    expect(BookingRules.customerCanCancel('REQUESTED'), true);
    expect(BookingRules.customerCanCancel('ON_THE_WAY'), true);
    expect(BookingRules.customerCanCancel('IN_PROGRESS'), false);
  });
  test('partner actions and terminal states', () {
    expect(BookingRules.partnerActions('REQUESTED'), ['ACCEPTED', 'REJECTED']);
    expect(BookingRules.partnerActions('COMPLETED'), isEmpty);
    expect(BookingRules.isTerminal('EXPIRED'), true);
  });
}
