import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../features/addresses/address_screens.dart';
import '../../features/auth/application/session_controller.dart';
import '../../features/auth/domain/app_user.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/terms_screen.dart';
import '../../features/booking/booking_screens.dart';
import '../../features/booking/checkout_screen.dart';
import '../../features/catalog/catalog_screens.dart';
import '../../features/customer/home_screen.dart';
import '../../features/extras/extras_screens.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/partner/partner_screens.dart';
import '../../features/profile/profile_screens.dart';
import '../../features/tracking/tracking_screen.dart';
import '../shell/shells.dart';

const _authPaths = ['/login', '/register', '/forgot'];
const _guestAllowed = [
  '/c/home',
  '/c/profile',
  '/c/category',
  '/c/search',
  '/c/provider'
];

/// Pure routing rule (unit-tested). Returns the redirect target or null to stay.
String? computeRedirect(
    {required String location,
    required SessionStatus status,
    required Actor? actor,
    required bool onboarded}) {
  final path = Uri.parse(location).path;
  if (status == SessionStatus.loading || status == SessionStatus.unavailable) {
    return path == '/splash' ? null : '/splash';
  }
  if (status == SessionStatus.authenticated && actor != null) {
    final home = actor == Actor.provider ? '/p/home' : '/c/home';
    if (path == '/' ||
        path == '/splash' ||
        path == '/onboarding' ||
        _authPaths.contains(path)) {
      return home;
    }
    if (actor == Actor.provider && path.startsWith('/c/')) return '/p/home';
    if (actor == Actor.customer && path.startsWith('/p/')) return '/c/home';
    return null;
  }
  // unauthenticated
  if (path == '/' || path == '/splash') {
    return onboarded ? '/c/home' : '/onboarding';
  }
  if (path.startsWith('/p/')) return '/login?role=provider';
  if (path.startsWith('/c/') && !_guestAllowed.any(path.startsWith)) {
    return '/login?role=customer';
  }
  return null;
}

class _SessionRefresh extends ChangeNotifier {
  _SessionRefresh(Ref ref) {
    ref.listen<SessionState>(sessionProvider, (_, __) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _SessionRefresh(ref);
  final prefs = ref.watch(sharedPrefsProvider);
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final s = ref.read(sessionProvider);
      return computeRedirect(
          location: state.uri.toString(),
          status: s.status,
          actor: s.actor,
          onboarded: prefs.getBool(PrefsKeys.onboarded) ?? false);
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(
          path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      GoRoute(
          path: '/login',
          builder: (_, s) => LoginScreen(role: s.uri.queryParameters['role'])),
      GoRoute(
          path: '/register',
          builder: (_, s) =>
              RegisterScreen(role: s.uri.queryParameters['role'])),
      GoRoute(
          path: '/forgot', builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(path: '/terms', builder: (_, __) => const TermsScreen()),

      // ───── Customer ─────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => CustomerShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/c/home', builder: (_, __) => const HomeScreen())
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/c/bookings', builder: (_, __) => const BookingsScreen())
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/c/alerts',
                builder: (_, __) => const NotificationsScreen())
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/c/profile', builder: (_, __) => const ProfileScreen())
          ]),
        ],
      ),
      GoRoute(
          path: '/c/category/:slug',
          builder: (_, s) => PartnerListScreen(
              slug: s.pathParameters['slug'], title: s.extra as String?)),
      GoRoute(path: '/c/search', builder: (_, __) => const SearchScreen()),
      GoRoute(
          path: '/c/search/results',
          builder: (_, s) => PartnerListScreen(q: s.uri.queryParameters['q'])),
      GoRoute(
          path: '/c/provider/:id',
          builder: (_, s) =>
              PartnerDetailScreen(id: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/c/checkout/:providerId',
          builder: (_, s) => CheckoutScreen(
              key: ValueKey(s.uri),
              providerId: int.parse(s.pathParameters['providerId']!),
              serviceId: int.tryParse(s.uri.queryParameters['service'] ?? ''))),
      GoRoute(
          path: '/c/booking/:id',
          builder: (_, s) =>
              BookingDetailScreen(id: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/c/booking/:id/chat',
          builder: (_, s) =>
              ChatScreen(bookingId: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/c/booking/:id/track',
          builder: (_, s) => LiveTrackingScreen(
              bookingId: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/c/addresses', builder: (_, __) => const AddressesScreen()),
      GoRoute(
          path: '/c/address/pick', builder: (_, __) => const MapPickerScreen()),
      GoRoute(
          path: '/c/address/edit',
          builder: (_, s) => AddressEditScreen(
              args: (s.extra as AddressEditArgs?) ?? const AddressEditArgs())),
      GoRoute(
          path: '/c/favourites', builder: (_, __) => const FavouritesScreen()),
      GoRoute(
          path: '/c/emergency', builder: (_, __) => const EmergencyScreen()),
      GoRoute(path: '/c/rentals', builder: (_, __) => const RentalsScreen()),
      GoRoute(path: '/c/projects', builder: (_, __) => const ProjectsScreen()),

      // ───── Partner ─────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) =>
            PartnerGate(child: PartnerShell(shell: shell)),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/p/home',
                builder: (_, __) => const PartnerDashboardScreen())
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/p/jobs', builder: (_, __) => const PartnerJobsScreen())
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/p/alerts',
                builder: (_, __) => const NotificationsScreen())
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/p/profile',
                builder: (_, __) => const ProfileScreen(partner: true))
          ]),
        ],
      ),
      GoRoute(path: '/p/apply', builder: (_, __) => const PartnerApplyScreen()),
      GoRoute(
          path: '/p/job/:id',
          builder: (_, s) =>
              PartnerJobDetailScreen(id: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/p/job/:id/chat',
          builder: (_, s) =>
              ChatScreen(bookingId: int.parse(s.pathParameters['id']!))),
      GoRoute(
          path: '/p/subscription',
          builder: (_, __) => const PartnerSubscriptionScreen()),
    ],
    errorBuilder: (_, s) => Scaffold(body: Center(child: Text('${s.error}'))),
  );
  ref.onDispose(() {
    refresh.dispose();
    router.dispose();
  });
  return router;
});
