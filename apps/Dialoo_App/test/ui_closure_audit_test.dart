// V2.3 UI closure audit: renders Customer and Partner screens at 320 x 640 dp in English and Hindi at
// default, large (1.3x) and maximum (2.0x) text scale, with long Hindi names, large amounts and every active
// booking state. Any RenderFlex overflow, ParentDataWidget misuse or build exception fails the case.
// API calls are answered by an in-memory fixture adapter (never the network); unknown paths return 404 so
// failure states are rendered too. In Hindi, any English UI text not on the allow-list fails the case.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dialoo/app/theme/app_theme.dart';
import 'package:dialoo/core/network/api_client.dart';
import 'package:dialoo/core/network/connectivity_service.dart';
import 'package:dialoo/core/localization/strings.dart';
import 'package:dialoo/core/providers.dart';
import 'package:dialoo/core/storage/token_store.dart';
import 'package:dialoo/features/addresses/address_screens.dart';
import 'package:dialoo/features/auth/application/session_controller.dart';
import 'package:dialoo/features/auth/domain/app_user.dart';
import 'package:dialoo/features/auth/presentation/forgot_password_screen.dart';
import 'package:dialoo/features/auth/presentation/login_screen.dart';
import 'package:dialoo/features/auth/presentation/onboarding_screen.dart';
import 'package:dialoo/features/auth/presentation/register_screen.dart';
import 'package:dialoo/features/booking/booking_data.dart';
import 'package:dialoo/features/booking/booking_screens.dart';
import 'package:dialoo/features/booking/checkout_screen.dart';
import 'package:dialoo/features/catalog/catalog_data.dart';
import 'package:dialoo/features/catalog/catalog_screens.dart';
import 'package:dialoo/features/partner/partner_data.dart';
import 'package:dialoo/features/partner/partner_screens.dart';
import 'package:dialoo/features/partner/service_pricing_screen.dart';
import 'package:dialoo/features/profile/profile_screens.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _longName = 'घरेलू इलेक्ट्रिकल, प्लंबिंग और संपूर्ण रखरखाव सेवा केंद्र';
const _longAddress = 'मकान संख्या 1234, बहुत लंबी गली का नाम, पुराने मंदिर के पास, सहसवान, बदायूं, उत्तर प्रदेश - 243638';

Map<String, Object?> _booking(String status, {bool customer = true}) => {
      'id': 42,
      'booking_code': 'DIALOO-2026-000042',
      'status': status,
      'business_name': _longName,
      'customer_name': 'रामेश्वर प्रसाद श्रीवास्तव',
      'contact_name': 'रामेश्वर प्रसाद श्रीवास्तव',
      'contact_phone': '9876543210',
      'provider_phone': '9876500000',
      // V54 shape: English source of truth plus the Admin-entered Hindi display name.
      'service_name': 'Water tank deep cleaning and disinfection',
      'service_name_hi': 'पानी की टंकी की पूरी सफाई और कीटाणुशोधन',
      'category': 'Plumber',
      'category_hi': 'प्लंबर',
      'service_address': _longAddress,
      'description': 'रसोई के नल से लगातार पानी टपक रहा है और नीचे की पाइप में रिसाव है।',
      'partner_instructions': 'गेट पर घंटी काम नहीं करती, कृपया फ़ोन करें।',
      'scheduled_at': '2026-12-20T10:30:00Z',
      'created_at': '2026-12-13T06:02:00Z',
      'service_amount': 123456.5,
      'visit_fee': 999,
      'tax_amount': 22222.17,
      'discount_amount': 1500,
      'total_amount': 145177.67,
      'final_amount': status == 'COMPLETED' ? 145177.67 : null,
      'payment_status': 'UNPAID',
      'start_code': '4821',
      'urgency': 'URGENT',
      'eta_minutes': 37,
      'latitude': 28.0722,
      'longitude': 78.7506,
      'provider_id': 7,
      'avatar_index': 3,
      'snapshot_pricing_type': 'FIXED_PRICE',
      'viewerIsCustomer': customer,
      'timeline': [
        {'from_status': null, 'to_status': 'REQUESTED', 'created_at': '2026-12-13T06:02:00Z'},
        if (status != 'REQUESTED') {'from_status': 'REQUESTED', 'to_status': 'ACCEPTED', 'created_at': '2026-12-13T06:10:00Z'},
      ],
    };

const _partner = {
  'id': 7,
  'business_name': _longName,
  'provider_name': 'रामेश्वर प्रसाद श्रीवास्तव',
  'description': 'पंद्रह वर्षों का अनुभव। बिजली, पानी, फिटिंग और मरम्मत के सभी काम एक ही जगह पर, भरोसेमंद और समय पर।',
  'category': 'Electrician',
  'category_hi': 'इलेक्ट्रीशियन',
  'city': 'सहसवान',
  'address': _longAddress,
  'average_rating': 4.7,
  'review_count': 23456,
  'verified': true,
  'avatar_index': 3,
  'available_now': true,
  'emergency_available': true,
  'price_from': 123456,
  'years_experience': 15,
  'completed_jobs_count': 98765,
  'avg_response_minutes': 12,
  'distance_km': 12.5,
  'rating_distribution': [
    {'rating': 5, 'total': 20000},
    {'rating': 4, 'total': 3000},
    {'rating': 1, 'total': 456},
  ],
  'services': [
    {'id': 13, 'name': 'Complete water tank cleaning and disinfection service', 'name_hi': 'पानी की टंकी की पूरी सफाई और कीटाणुशोधन सेवा', 'base_price': 123456, 'duration_minutes': 240, 'pricing_type': 'FIXED_PRICE'},
    {'id': 14, 'name': 'Inspection and itemised repair quotation for the complete kitchen plumbing', 'name_hi': 'पूरी रसोई की प्लंबिंग की जाँच और मदवार मरम्मत कोटेशन', 'price': 299, 'pricing_type': 'INSPECTION_QUOTE'},
  ],
  'reviews': [
    {'rating': 5, 'comment': 'बहुत अच्छा काम किया, समय पर आए और पूरी सफाई भी की। सबको सलाह दूंगा।', 'customer_name': 'सुनीता देवी', 'created_at': '2026-12-01T10:00:00Z'},
  ],
};

class _Session extends SessionController {
  _Session(super.ref, this.user);
  final AppUser user;
  @override
  Future<void> bootstrap() async {
    state = SessionState(status: SessionStatus.authenticated, user: user);
  }
}

/// Public catalog fixtures so comparison, search and profile render populated cards, not only error states.
class _Catalog extends CatalogRepository {
  _Catalog(super.api);
  static final _partners = [
    for (var i = 0; i < 4; i++)
      Partner({
        ..._partner,
        'id': 7 + i,
        'available_now': i.isEven,
        'selected_service_price': i == 0 ? 123456 : null,
        'pricing_type': i == 1 ? 'INSPECTION_QUOTE' : 'FIXED_PRICE',
      }),
  ];
  @override
  Future<List<Partner>> providers(ProviderQuery q, {int page = 0, int size = 20}) async => page == 0 ? _partners : const [];
  @override
  Future<Partner> provider(int id) async => const Partner(_partner);
  @override
  Future<List<Category>> categories() async => [
        for (final (i, slug) in ['electrician', 'plumber', 'carpenter', 'house-cleaning'].indexed)
          Category({'id': i + 1, 'slug': slug, 'name': 'घरेलू सेवा और संपूर्ण रखरखाव', 'is_featured': true}),
      ];
  @override
  Future<List<ServiceItem>> services(String slug, {String language = 'en'}) async => [
        for (final s in _partner['services'] as List) ServiceItem(Map<String, Object?>.from(s as Map)),
      ];
  @override
  Future<List<PromoBanner>> banners({String language = 'en'}) async => const [];
  @override
  Future<List<Map<String, Object?>>> coupons() async => [
        {'code': 'SAVEBIG2026', 'title': 'बड़ी बचत', 'description': 'पहली बुकिंग पर ₹500 तक की छूट', 'discount_type': 'FLAT', 'discount_value': 500},
      ];
  @override
  Future<Map<String, bool>> featureFlags() async => const {};
}

AppUser _user(Actor actor) => AppUser(
      id: actor == Actor.provider ? 2 : 1,
      fullName: 'रामेश्वर प्रसाद श्रीवास्तव',
      phone: '9876543210',
      email: 'very.long.customer.email.address@example.com',
      role: actor == Actor.provider ? 'PROVIDER' : 'CUSTOMER',
      actor: actor,
      language: 'hi',
    );

Widget _app(String language, double scale, Widget child) => MaterialApp(
      theme: AppTheme.light(languageCode: language),
      locale: Locale(language),
      supportedLocales: AppStrings.supported,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: child,
    );

typedef _Case = ({String name, Actor? actor, Widget Function(String language) screen});

final List<_Case> _cases = [
  (name: 'Onboarding', actor: null, screen: (_) => const OnboardingScreen()),
  (name: 'Customer login', actor: null, screen: (_) => const LoginScreen()),
  (name: 'Register', actor: null, screen: (_) => const RegisterScreen()),
  (name: 'Forgot password', actor: null, screen: (_) => const ForgotPasswordScreen()),
  (name: 'Search', actor: Actor.customer, screen: (_) => const SearchScreen()),
  (name: 'Partner comparison', actor: Actor.customer, screen: (_) => const PartnerListScreen(slug: 'plumber', title: 'घरेलू प्लंबिंग और मरम्मत सेवाएं')),
  (name: 'Partner profile', actor: Actor.customer, screen: (_) => const PartnerDetailScreen(id: 7)),
  (name: 'Checkout', actor: Actor.customer, screen: (_) => const CheckoutScreen(providerId: 7, serviceId: 13)),
  (name: 'Customer profile', actor: Actor.customer, screen: (_) => const ProfileScreen()),
  (name: 'Favourites', actor: Actor.customer, screen: (_) => const FavouritesScreen()),
  (name: 'Addresses', actor: Actor.customer, screen: (_) => const AddressesScreen()),
  for (final status in ['REQUESTED', 'ACCEPTED', 'ON_THE_WAY', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED'])
    (name: 'Customer booking $status', actor: Actor.customer, screen: (_) => const BookingDetailScreen(id: 42)),
  (name: 'Partner jobs', actor: Actor.provider, screen: (_) => const PartnerJobsScreen()),
  for (final status in ['REQUESTED', 'ACCEPTED', 'ON_THE_WAY', 'IN_PROGRESS', 'COMPLETED'])
    (name: 'Partner job $status', actor: Actor.provider, screen: (_) => const PartnerJobDetailScreen(id: 42)),
  (name: 'Partner profile settings', actor: Actor.provider, screen: (_) => const ProfileScreen(partner: true)),
  (name: 'Service pricing', actor: Actor.provider, screen: (language) => ServicePricingScreen(hindi: language == 'hi')),
  (name: 'Partner dashboard', actor: Actor.provider, screen: (_) => const PartnerDashboardScreen()),
  (name: 'Partner subscription', actor: Actor.provider, screen: (_) => const PartnerSubscriptionScreen()),
  (name: 'Partner application', actor: Actor.provider, screen: (_) => const PartnerApplyScreen()),
];

/// Real-shaped API responses for screens that read through [apiClientProvider] instead of an overridable provider.
/// Anything else gets the server's 404 body, so unknown calls still render a failure state rather than hang.
final Map<String, Object> _fixtureApi = {
  '/provider/summary': {
    'new_requests': 3, 'active_jobs': 2, 'recorded_service_payments': 1234567.5, 'pending_quotations': 1,
    'pending_adjustments': 1, 'earnings_today': 98765.5, 'earnings_total': 12345678.9, 'unpaid_total': 45678,
    'completed_jobs_count': 1234, 'average_rating': 4.8,
  },
  '/provider/location/status': {'state': 'OFFLINE'},
  '/provider/subscription': {
    'id': 1, 'status': 'ACTIVE', 'current_period_end': '2027-01-12T10:00:00', 'plan': 'Free Partner Plan', 'plan_hi': 'निःशुल्क पार्टनर योजना',
    'price': 0, 'features': 'Unlimited bookings, profile listing', 'features_hi': 'असीमित बुकिंग, प्रोफ़ाइल सूची',
  },
  '/subscription-plans': [
    {'id': 1, 'name': 'Free Partner Plan', 'name_hi': 'निःशुल्क पार्टनर योजना', 'price': 0, 'billing_period': 'MONTHLY', 'features': 'Unlimited bookings, profile listing', 'features_hi': 'असीमित बुकिंग, प्रोफ़ाइल सूची'},
  ],
  '/provider/schedule': [
    for (var day = 1; day <= 7; day++) {'weekday': day, 'opens': '09:00', 'closes': '18:00'},
  ],
  '/provider/portfolio': [
    {
      'id': 1, 'title': 'पूरे तीन मंज़िला मकान की नई वायरिंग और मुख्य वितरण बोर्ड का बदलाव', 'category': 'Home electrical', 'category_hi': 'घरेलू इलेक्ट्रिकल',
      'completed_on': '2026-11-01', 'description': _longAddress, 'media': <Object>[], 'moderation': 'APPROVED',
    },
  ],
  '/provider/reviews': [
    {'id': 1, 'rating': 5, 'comment': 'बहुत अच्छा और समय पर काम। ' * 4, 'provider_response': 'धन्यवाद!', 'media': <Object>[]},
  ],
  '/provider/service-pricing': [
    {'id': 1, 'name': 'Ceiling fan fitting and old fan repair', 'name_hi': 'छत का पंखा लगाना और पुराने पंखे की मरम्मत', 'price': 123456, 'enabled': true, 'bookable': true},
    {'id': 2, 'name': 'Whole house wiring check', 'name_hi': 'पूरे घर की वायरिंग की जाँच', 'price': 499, 'enabled': true, 'bookable': false, 'pricing_type': 'HOURLY'},
    {'id': 3, 'name': 'Inverter installation', 'name_hi': 'इन्वर्टर लगाना', 'price': 799, 'enabled': false, 'bookable': false},
  ],
};

class _FixtureAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final body = options.method == 'GET' ? _fixtureApi[options.uri.path] : null;
    // Mirrors the server: Hindi requests get the reviewed catalogue text (api i18n/errors-hi.json) as localizedError.
    final hindi = '${options.headers['Accept-Language']}'.startsWith('hi');
    final missing = {'error': 'Record not found', if (hindi) 'localizedError': 'जानकारी नहीं मिली।'};
    return ResponseBody.fromString(jsonEncode(body ?? missing), body == null ? 404 : 200,
        headers: {Headers.contentTypeHeader: ['application/json; charset=utf-8']});
  }

  @override
  void close({bool force = false}) {}
}

String? _statusOf(String name) {
  for (final s in ['REQUESTED', 'ACCEPTED', 'ON_THE_WAY', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED']) {
    if (name.endsWith(s)) return s;
  }
  return null;
}

void main() {
  for (final language in ['en', 'hi']) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final c in _cases) {
        testWidgets('${c.name} fits 320 dp, $language, text x$scale', (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(320, 640);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          SharedPreferences.setMockInitialValues({'pref.language': language, 'pref.onboarded': true});
          final prefs = await SharedPreferences.getInstance();
          final status = _statusOf(c.name) ?? 'IN_PROGRESS';
          final partnerView = c.actor == Actor.provider;
          final booking = Booking(_booking(status, customer: !partnerView));
          await tester.pumpWidget(ProviderScope(
            overrides: [
              sharedPrefsProvider.overrideWithValue(prefs),
              tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
              apiClientProvider.overrideWith((ref) {
                final client = ApiClient(
                  tokens: ref.watch(tokenStoreProvider),
                  connectivity: AlwaysOnlineConnectivity(),
                  baseUrl: 'https://fixture.test',
                  dio: Dio()..httpClientAdapter = _FixtureAdapter(),
                  language: () => language,
                  retryDelays: const [],
                );
                ref.onDispose(client.dispose);
                return client;
              }),
              if (c.actor != null) sessionProvider.overrideWith((ref) => _Session(ref, _user(c.actor!))),
              catalogRepositoryProvider.overrideWith((ref) => _Catalog(ref.watch(apiClientProvider))),
              bookingDetailProvider.overrideWith((ref, id) async => booking),
              myBookingsProvider.overrideWith((ref) async => [booking]),
              favouritesProvider.overrideWith((ref) async => const [7]),
              providerDetailProvider.overrideWith((ref, id) async => const Partner(_partner)),
              partnerBookingsProvider.overrideWith((ref) async => [
                    for (final s in ['REQUESTED', 'ACCEPTED', 'ON_THE_WAY', 'IN_PROGRESS', 'COMPLETED']) Booking(_booking(s, customer: false)),
                  ]),
              partnerProfileProvider.overrideWith((ref) async => const PartnerProfile({
                    'id': 7,
                    'business_name': _longName,
                    'status': 'APPROVED',
                    'available_now': true,
                    'category': 'Electrician',
                    'category_hi': 'इलेक्ट्रीशियन',
                    'description': 'पंद्रह वर्षों का अनुभव।',
                    'address': _longAddress,
                    'avatar_index': 3,
                  })),
            ],
            child: _app(language, scale, c.screen(language)),
          ));
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 250));
          }
          expect(tester.takeException(), isNull);
          const populated = ['Partner comparison', 'Partner profile', 'Checkout', 'Customer booking', 'Partner job '];
          if (populated.any(c.name.startsWith)) {
            final shown = find.textContaining('घरेलू इलेक्ट्रिकल', findRichText: true).evaluate().isNotEmpty ||
                find.textContaining('रामेश्वर', findRichText: true).evaluate().isNotEmpty;
            expect(shown, isTrue, reason: '${c.name} rendered without its fixture data');
          }
          // Screens fed by the fixture API must show fixture content, not an error or empty state.
          // Catalogue names are English in the fixture with a Hindi `_hi` value, so each language must show its own text.
          final apiFixtureText = {
            'Service pricing': language == 'hi' ? 'छत का पंखा' : 'Ceiling fan fitting',
            'Partner subscription': language == 'hi' ? 'निःशुल्क पार्टनर योजना' : 'Free Partner Plan',
            'Partner dashboard': '1234',
            'Partner profile settings': 'पूरे तीन मंज़िला',
          };
          final expected = apiFixtureText[c.name];
          var fixtureSeen = false;
          final leaks = <String>{};
          void inspect() {
            if (expected != null && find.textContaining(expected, findRichText: true, skipOffstage: false).evaluate().isNotEmpty) {
              fixtureSeen = true;
            }
            if (language == 'hi') leaks.addAll(_latinUiText(tester));
          }

          inspect();
          // Step every vertical scrollable through its whole extent, one viewport at a time, so lazily built
          // lower sections (actions, totals, timeline, portfolio) are laid out and inspected too.
          for (final scrollable in find.byType(Scrollable).evaluate().toList()) {
            if (!scrollable.mounted) continue; // an earlier scroll can rebuild a lazily built list
            final position = ((scrollable as StatefulElement).state as ScrollableState).position;
            if (position.axis != Axis.vertical || position.maxScrollExtent <= 0) continue;
            for (var steps = 0; steps < 40 && scrollable.mounted && position.pixels < position.maxScrollExtent; steps++) {
              position.jumpTo((position.pixels + position.viewportDimension * 0.8).clamp(0.0, position.maxScrollExtent));
              await tester.pump(const Duration(milliseconds: 100));
              inspect();
            }
          }
          expect(tester.takeException(), isNull);
          if (expected != null) expect(fixtureSeen, isTrue, reason: '${c.name} did not render its fixture API data');
          // Key parity is not localization: nothing the app itself writes may appear in English in Hindi mode.
          expect(leaks, isEmpty, reason: 'English UI text rendered in Hindi on ${c.name}');
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }
  }
}

/// Fixture values, codes, brand and technical terms that are legitimately Latin in Hindi mode.
final _latinAllowed = RegExp(
    r'English|DIALOO|Dialoo|[\w.]+@[\w.]+|SAVEBIG|UPI|OTP|GST|PDF|ETA|km\b|https?:');

/// Visible strings in the current tree that contain an English word of 3+ letters and are not allow-listed.
Set<String> _latinUiText(WidgetTester tester) {
  final out = <String>{};
  for (final element in find.byWidgetPredicate((w) => w is Text || w is RichText).evaluate()) {
    final w = element.widget;
    final text = w is Text ? (w.data ?? w.textSpan?.toPlainText() ?? '') : (w as RichText).text.toPlainText();
    final stripped = text.replaceAll(_latinAllowed, '');
    if (RegExp(r'[A-Za-z]{3,}').hasMatch(stripped)) out.add(text.replaceAll('\n', ' '));
  }
  return out;
}
