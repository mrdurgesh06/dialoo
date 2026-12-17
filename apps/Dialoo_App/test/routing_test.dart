import 'package:dialoo/app/router/app_router.dart';
import 'package:dialoo/features/auth/application/session_controller.dart';
import 'package:dialoo/features/auth/domain/app_user.dart';
import 'package:flutter_test/flutter_test.dart';

String? r(String loc, SessionStatus s, Actor? a, {bool onboarded = true}) => computeRedirect(location: loc, status: s, actor: a, onboarded: onboarded);

void main() {
  test('loading/unavailable parks on splash', () {
    expect(r('/c/home', SessionStatus.loading, null), '/splash');
    expect(r('/splash', SessionStatus.unavailable, null), isNull);
  });
  test('authenticated customer/partner land on their own side', () {
    expect(r('/splash', SessionStatus.authenticated, Actor.customer), '/c/home');
    expect(r('/login', SessionStatus.authenticated, Actor.provider), '/p/home');
    expect(r('/p/jobs', SessionStatus.authenticated, Actor.customer), '/c/home');
    expect(r('/c/bookings', SessionStatus.authenticated, Actor.provider), '/p/home');
    expect(r('/c/bookings', SessionStatus.authenticated, Actor.customer), isNull);
  });
  test('guest: browse allowed, protected routes go to login', () {
    expect(r('/c/home', SessionStatus.unauthenticated, null), isNull);
    expect(r('/c/provider/3', SessionStatus.unauthenticated, null), isNull);
    expect(r('/c/bookings', SessionStatus.unauthenticated, null), '/login?role=customer');
    expect(r('/p/home', SessionStatus.unauthenticated, null), '/login?role=provider');
  });
  test('first launch goes to onboarding, later launches to home', () {
    expect(r('/splash', SessionStatus.unauthenticated, null, onboarded: false), '/onboarding');
    expect(r('/splash', SessionStatus.unauthenticated, null), '/c/home');
  });
}
