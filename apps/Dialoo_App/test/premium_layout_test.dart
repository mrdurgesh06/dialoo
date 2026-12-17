import 'package:dialoo/app/theme/app_theme.dart';
import 'package:dialoo/core/network/json.dart';
import 'package:dialoo/core/providers.dart';
import 'package:dialoo/core/storage/token_store.dart';
import 'package:dialoo/core/widgets/common.dart';
import 'package:dialoo/features/addresses/location_controller.dart';
import 'package:dialoo/features/auth/presentation/login_screen.dart';
import 'package:dialoo/features/booking/active_bookings.dart';
import 'package:dialoo/features/booking/booking_data.dart';
import 'package:dialoo/features/booking/booking_screens.dart';
import 'package:dialoo/features/catalog/catalog_data.dart';
import 'package:dialoo/features/catalog/catalog_screens.dart';
import 'package:dialoo/features/customer/home_screen.dart';
import 'package:dialoo/features/notifications/notifications_data.dart';
import 'package:dialoo/features/notifications/notifications_screen.dart';
import 'package:dialoo/features/partner/partner_avatar.dart';
import 'package:dialoo/features/partner/partner_data.dart';
import 'package:dialoo/features/partner/partner_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('theme uses the bundled font for the selected language', () {
    final en = AppTheme.light();
    final hi = AppTheme.light(languageCode: 'hi');
    expect(en.appBarTheme.titleTextStyle?.fontFamily, 'Inter');
    expect(hi.appBarTheme.titleTextStyle?.fontFamily, 'NotoSansDevanagari');
    expect(hi.appBarTheme.titleTextStyle?.fontFamilyFallback, contains('Inter'));
    expect(hi.textTheme.bodyMedium!.height!, greaterThan(en.textTheme.bodyMedium!.height!));
  });

  for (final language in ['en', 'hi']) {
    testWidgets(
      'Customer home and service catalog fit at 320 dp in $language',
      (tester) async {
        await tester.view.resetForNarrowPhone();
        final prefs = await _preferences();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPrefsProvider.overrideWithValue(prefs),
              tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
              serviceLocationProvider.overrideWith(
                (ref) => _FixtureLocation(ref),
              ),
              categoriesProvider.overrideWith(
                (ref) => [
                  for (final (index, slug) in _serviceSlugs.indexed)
                    Category({
                      'id': index + 1,
                      'slug': slug,
                      'name': 'घरेलू सेवा और रखरखाव',
                      'is_featured': true,
                    }),
                ],
              ),
              bannersProvider.overrideWith(
                (ref) => [
                  const PromoBanner({
                    'title': 'First home service booking',
                    'presentation': {'titleHi': 'घरेलू सेवाओं पर पहली बुकिंग'},
                    'subtitle': 'यह ऑफ़र इस परीक्षण का उदाहरण है',
                    'coupon_code': 'TEST',
                  }),
                ],
              ),
              activeBookingsProvider.overrideWith(
                (ref) => _FixtureBookings(ref),
              ),
              unreadBadgeProvider.overrideWith((ref) => UnreadBadge(ref)),
            ],
            child: _app(language, const HomeScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final bannerTitle = find.text(language == 'hi'
            ? 'घरेलू सेवाओं पर पहली बुकिंग'
            : 'First home service booking');
        expect(bannerTitle, findsOneWidget);
        // Approved Home order: branding/address, search, banners, compact active booking, popular services.
        final tracking = find.byType(ActiveBookingSection, skipOffstage: false);
        expect(tracking, findsOneWidget);
        expect(tester.getTopLeft(bannerTitle).dy, lessThan(tester.getTopLeft(tracking).dy),
            reason: 'the active-booking card must stay below promotional banners');
        final popular = find.text(language == 'hi' ? 'लोकप्रिय सेवाएँ' : 'Popular services', skipOffstage: false);
        if (popular.evaluate().isNotEmpty) {
          expect(tester.getTopLeft(tracking).dy, lessThan(tester.getTopLeft(popular).dy));
        }
        final label = language == 'hi' ? 'सभी सेवाएँ' : 'All services';
        await tester.scrollUntilVisible(
          find.text(label),
          170,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text(label).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).first);
        await tester.pumpAndSettle();
        expect(find.text(label), findsOneWidget);
        expect(
          find.text(language == 'hi' ? 'घर की मरम्मत' : 'Home repair'),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Partner dashboard and long provider cards fit in $language', (
      tester,
    ) async {
      await tester.view.resetForNarrowPhone();
      final prefs = await _preferences();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPrefsProvider.overrideWithValue(prefs),
            tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
            partnerProfileProvider.overrideWith(
              (ref) => const PartnerProfile({
                'business_name': 'घरेलू इलेक्ट्रिकल और रखरखाव व्यवसाय',
                'category': 'Electrician',
                'available_now': false,
              }),
            ),
            partnerSummaryProvider.overrideWith(
              (ref) => const PartnerSummary({
                'earnings_today': 515.90,
                'earnings_total': 123456.75,
                'unpaid_total': 800,
                'new_requests': 2,
                'active_jobs': 1,
                'completed_jobs_count': 10,
                'average_rating': 4.7,
              }),
            ),
            partnerBookingsProvider.overrideWith((ref) => []),
          ],
          child: _app(language, const PartnerDashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final earnings = find.text('₹515.90');
      await tester.scrollUntilVisible(
        earnings,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(earnings, findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        _app(
          language,
          Scaffold(
            body: ListView(
              children: [
                PartnerCard(
                  p: const Partner({
                    'business_name': 'घरेलू इलेक्ट्रिकल और रखरखाव व्यवसाय',
                    'available_now': true,
                    'verified': true,
                    'price_from': 123456,
                    'average_rating': 4.7,
                    'review_count': 23456,
                    'distance_km': 12.5,
                  }),
                  onTap: () {},
                ),
                const PartnerAvatar(index: 5),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('4.7'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    // V2.3: the final payable comes from authorized server records, so completion confirms the
    // server total and never offers the Partner an editable amount.
    testWidgets('Partner completion confirms the server total without an editable amount in $language', (
      tester,
    ) async {
      await tester.view.resetForNarrowPhone();
      final prefs = await _preferences();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPrefsProvider.overrideWithValue(prefs),
            tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
            bookingDetailProvider.overrideWith(
              (ref, id) => Booking({
                'id': id,
                'booking_code': 'DIALOO-TEST-42',
                'status': 'IN_PROGRESS',
                'total_amount': 1234.5,
              }),
            ),
          ],
          child: _app(language, const PartnerJobDetailScreen(id: 42)),
        ),
      );
      await tester.pumpAndSettle();
      final complete = find.text(language == 'hi'
          ? 'काम पूरा हुआ'
          : 'Mark completed');
      await tester.scrollUntilVisible(
        complete,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(complete);
      await tester.tap(complete);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      expect(find.descendant(of: dialog, matching: find.text('₹1234.50')), findsOneWidget);
      expect(find.descendant(of: dialog, matching: find.byType(TextFormField)), findsNothing);
      await tester.tap(find.descendant(of: dialog, matching: find.byType(TextButton)));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Authentication, bookings and alerts fit in $language', (
      tester,
    ) async {
      await tester.view.resetForNarrowPhone();
      final prefs = await _preferences();
      const booking = Booking({
        'id': 42,
        'booking_code': 'DIALOO-TEST-42',
        'business_name': 'घरेलू इलेक्ट्रिकल और रखरखाव व्यवसाय',
        'service_name': 'घरेलू सेवा और रखरखाव',
        'service_address': 'बहुत लंबा पता, सहसवान, उत्तर प्रदेश',
        'status': 'COMPLETED',
        'payment_status': 'PAID',
        'total_amount': 123456.89,
        'created_at': '2026-11-23T01:02:00Z',
      });
      Future<void> show(Widget screen) async {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(screen.runtimeType),
            overrides: [
              sharedPrefsProvider.overrideWithValue(prefs),
              tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
              myBookingsProvider.overrideWith((ref) => [booking]),
              bookingDetailProvider(42).overrideWith((ref) => booking),
              notificationsProvider.overrideWith(
                (ref) => (
                  [
                    const AppNotification({
                      'id': 1,
                      'title': 'आपकी बुकिंग की पुष्टि कर दी गई है',
                      'body': 'पार्टनर को आपका अनुरोध भेज दिया गया है।',
                      'created_at': '2026-11-23T01:02:00Z',
                    }),
                  ],
                  1,
                ),
              ),
            ],
            child: _app(language, screen),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await show(const LoginScreen(role: 'provider'));
      final phoneField = find.byType(TextFormField);
      await tester.scrollUntilVisible(
        phoneField,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(phoneField, findsOneWidget);
      expect(tester.takeException(), isNull);
      await show(const BookingsScreen());
      expect(find.text('DIALOO-TEST-42'), findsOneWidget);
      await show(const BookingDetailScreen(id: 42));
      expect(find.text('DIALOO-TEST-42'), findsOneWidget);
      await show(const NotificationsScreen());
      expect(find.text('आपकी बुकिंग की पुष्टि कर दी गई है'), findsOneWidget);
    });
  }
}

const _serviceSlugs = [
  'electrician',
  'plumber',
  'carpenter',
  'house-cleaning',
  'car-repair',
  'beauty-parlour',
  'photographer',
  'ac-appliance-repair',
];

Future<SharedPreferences> _preferences() {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Widget _app(String language, Widget child) => MaterialApp(
  theme: AppTheme.light(),
  locale: Locale(language),
  supportedLocales: AppStrings.supported,
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: const TextScaler.linear(1.8)),
    child: child!,
  ),
  home: child,
);

extension on TestFlutterView {
  Future<void> resetForNarrowPhone() async {
    devicePixelRatio = 1;
    physicalSize = const Size(320, 680);
    addTearDown(resetDevicePixelRatio);
    addTearDown(resetPhysicalSize);
  }
}

class _FixtureLocation extends ServiceLocationController {
  _FixtureLocation(super.ref);
  @override
  Future<void> detect() async {}
}

class _FixtureBookings extends ActiveBookingsController {
  _FixtureBookings(super.ref) {
    state = const AsyncData(<JsonMap>[
      {
        'id': 12,
        'status': 'ON_THE_WAY',
        'service_name': 'Electrical repairs',
        'business_name': 'Dialoo test partner',
        'booking_code': 'TEST-12',
        'eta_minutes': 12,
      },
    ]);
  }
}
