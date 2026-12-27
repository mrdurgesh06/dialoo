import 'package:dialoo/features/partner/partner_avatar.dart';
import 'package:dialoo/features/booking/active_bookings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('compact Partner artwork falls back for missing and insecure URLs',
      (tester) async {
    for (final url in [null, 'http://example.invalid/photo.jpg', '/private/photo']) {
      await tester.pumpWidget(MaterialApp(
        home: SharedPartnerImage(
          url: url,
          size: 40,
          fallback: const Text('Partner fallback'),
        ),
      ));
      expect(find.text('Partner fallback'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    }
  });

  testWidgets('active booking passes the synchronized Partner artwork to the shared renderer',
      (tester) async {
    const photo = 'http://example.invalid/private.jpg';
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ActiveBookingCard(booking: {
          'status': 'ACCEPTED',
          'id': 12,
          'business_name': 'Dialoo Partner',
          'photo_url': photo,
          'avatar_index': 2,
        }),
      ),
    ));
    final artwork = tester.widget<SharedPartnerImage>(find.byType(SharedPartnerImage));
    expect(artwork.url, photo);
    expect(find.byType(PartnerAvatar), findsOneWidget);
  });
}
