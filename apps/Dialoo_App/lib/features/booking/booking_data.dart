import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../auth/application/session_controller.dart';
import '../auth/domain/app_user.dart';

/// Mirror of BookingService.NEXT / TERMINAL. The SERVER is the authority; this table only decides which buttons to show.
class BookingRules {
  BookingRules._();
  static const terminal = {'COMPLETED', 'REJECTED', 'CANCELLED', 'EXPIRED'};
  static const next = <String, Set<String>>{
    'REQUESTED': {'ACCEPTED', 'REJECTED', 'CANCELLED', 'EXPIRED'},
    'ACCEPTED': {'ON_THE_WAY', 'CANCELLED'},
    'ON_THE_WAY': {'IN_PROGRESS', 'CANCELLED'},
    'IN_PROGRESS': {'COMPLETED'},
  };

  static bool canTransition(String from, String to) => next[from]?.contains(to) ?? false;
  static bool isTerminal(String s) => terminal.contains(s);

  /// A customer may cancel until the work has started.
  static bool customerCanCancel(String s) => canTransition(s, 'CANCELLED');

  /// Statuses a partner may move this booking to (EXPIRED is automatic; CANCELLED from REQUESTED must be a Reject).
  static List<String> partnerActions(String s) {
    switch (s) {
      case 'REQUESTED':
        return const ['ACCEPTED', 'REJECTED'];
      case 'ACCEPTED':
        return const ['ON_THE_WAY'];
      case 'ON_THE_WAY':
        return const ['IN_PROGRESS'];
      case 'IN_PROGRESS':
        return const ['COMPLETED'];
      default:
        return const [];
    }
  }

  static bool chatOpen(String s) => !terminal.contains(s) || s == 'COMPLETED';
  static bool trackingRelevant(String s) => s == 'ON_THE_WAY';
}

class Booking {
  const Booking(this.raw);
  final JsonMap raw;

  int get id => toInt(raw['id']) ?? 0;
  String get code => toStr(raw['booking_code']) ?? '';
  String get status => toStr(raw['status']) ?? 'REQUESTED';
  String get serviceAddress => toStr(raw['service_address']) ?? '';
  String? get description => toStr(raw['description']);
  num? get total => raw['total_amount'] as num?;
  num? get finalAmount => raw['final_amount'] as num?;
  num? get serviceAmount => raw['service_amount'] as num?;
  num? get visitFee => raw['visit_fee'] as num?;
  num? get taxAmount => raw['tax_amount'] as num?;
  num? get discount => (raw['discount_amount'] ?? raw['discount']) as num?;
  String get paymentStatus => toStr(raw['payment_status']) ?? 'UNPAID';
  bool get paid => paymentStatus == 'PAID';
  DateTime? get scheduledAt => toUtc(raw['scheduled_at']);
  DateTime? get createdAt => toUtc(raw['created_at']);
  int? get etaMinutes => toInt(raw['eta_minutes']);
  int? get serviceId => toInt(raw['service_id']);
  int get avatarIndex => toInt(raw['avatar_index']) ?? 0;
  int get providerId => toInt(raw['provider_id']) ?? 0;
  String? get businessName => toStr(raw['business_name']);
  String? get avatarEmoji => toStr(raw['avatar_emoji']);
  String? get providerPhone => toStr(raw['provider_phone']);
  String? get contactName => toStr(raw['contact_name']);
  String? get contactPhone => toStr(raw['contact_phone']);
  String? get customerName => toStr(raw['customer_name']);
  String? get startCode => toStr(raw['start_code']);
  String? get category => toStr(raw['category']);
  String? get categoryIcon => toStr(raw['category_icon']);
  String? get serviceName => toStr(raw['service_name']);
  bool get reviewed => (toInt(raw['reviewed']) ?? 0) > 0;
  double? get latitude => toDouble(raw['latitude']);
  double? get longitude => toDouble(raw['longitude']);
  String? get urgency => toStr(raw['urgency']);
  String? get partnerInstructions => toStr(raw['partner_instructions']);
  String? get cancelReason => toStr(raw['cancel_reason']);
  bool get viewerIsCustomer => toBool(raw['viewerIsCustomer'], fallback: true);
  List<JsonMap> get timeline => asMapList(raw['timeline']);
  bool get isTerminal => BookingRules.isTerminal(status);
}

class CreateBookingRequest {
  CreateBookingRequest({
    required this.providerId,
    this.serviceId,
    required this.serviceAddress,
    this.description,
    this.scheduledAt,
    this.urgent = false,
    this.couponCode,
    this.quoteToken,
    this.requestedMinutes,
    this.requestedQuantity,
    this.contactName,
    this.contactPhone,
    this.latitude,
    this.longitude,
    this.label,
    this.landmark,
    this.locality,
    this.city,
    this.district,
    this.state,
    this.pincode,
    this.partnerInstructions,
    this.forSomeoneElse = false,
    this.sourceAddressId,
    this.photoDraftIds = const [],
  });
  final int providerId;
  final int? serviceId;
  final String serviceAddress;
  final String? quoteToken;
  final int? requestedMinutes;
  final String? requestedQuantity;
  final String? description, couponCode, contactName, contactPhone, label, landmark, locality, city, district, state, pincode, partnerInstructions;
  final DateTime? scheduledAt; // local time
  final bool urgent, forSomeoneElse;
  final double? latitude, longitude;
  final int? sourceAddressId;
  final List<String> photoDraftIds;

  static String _localIso(DateTime d) {
    String p(int n, [int w = 2]) => n.toString().padLeft(w, '0');
    return '${p(d.year, 4)}-${p(d.month)}-${p(d.day)}T${p(d.hour)}:${p(d.minute)}:${p(d.second)}';
  }

  /// scheduledAt uses an ISO *local* date-time without zone (BookingService.parseDate).
  JsonMap toJson() {
    final m = <String, dynamic>{
      'providerId': providerId,
      'serviceId': serviceId,
      'serviceAddress': serviceAddress.trim(),
      'description': description,
      'scheduledAt': scheduledAt == null ? null : _localIso(scheduledAt!),
      'urgency': urgent ? 'URGENT' : 'NORMAL',
      'couponCode': couponCode,
      'quoteToken': quoteToken,
      'requestedMinutes': requestedMinutes,
      'requestedQuantity': requestedQuantity,
      'contactName': contactName,
      'contactPhone': contactPhone,
      'latitude': latitude,
      'longitude': longitude,
      'label': label,
      'landmark': landmark,
      'locality': locality,
      'city': city,
      'district': district,
      'state': state,
      'pincode': pincode,
      'partnerInstructions': partnerInstructions,
      'forSomeoneElse': forSomeoneElse,
      'sourceAddressId': sourceAddressId,
      if (photoDraftIds.isNotEmpty) 'photoDraftIds': photoDraftIds,
    };
    m.removeWhere((k, v) => v == null || (v is String && v.trim().isEmpty));
    return m;
  }
}

class PricePreview {
  const PricePreview(this.raw);
  final JsonMap raw;
  String? get quoteToken => toStr(raw['quoteToken']);
  int? get quoteValidSeconds => toInt(raw['quoteValidSeconds']);
  String? get taxTreatment => toStr(raw['taxTreatment']);
  JsonMap get locationPolicy => asMap(raw['locationPolicy']);
  JsonMap get inspectionPolicy => asMap(raw['inspectionPolicy']);
  JsonMap get pricingBasis => asMap(raw['pricingBasis']);
  num get service => (raw['serviceAmount'] as num?) ?? 0;
  num get visitFee => (raw['visitFee'] as num?) ?? 0;
  num get tax => (raw['taxAmount'] as num?) ?? 0;
  num get discount => (raw['discount'] as num?) ?? 0;
  num get total => (raw['total'] as num?) ?? 0;
  bool get couponApplied => toBool(raw['couponApplied']);
  String get couponMessage => toStr(raw['couponMessage']) ?? '';
}

class ChatMessage {
  const ChatMessage(this.raw);
  final JsonMap raw;
  int get id => toInt(raw['id']) ?? 0;
  String get body => toStr(raw['body']) ?? '';
  bool get mine => toBool(raw['mine']);
  String? get sender => toStr(raw['sender_name']);
  DateTime? get at => toUtc(raw['created_at']);
}

class BookingPhotoView {
  const BookingPhotoView(this.url, this.purpose, this.uploadedAt, this.contentType, {this.thumbnailUrl});
  final Uri url;
  final String purpose;
  final DateTime? uploadedAt;
  final String? contentType;
  final Uri? thumbnailUrl;
  bool get video => contentType == 'video/mp4';
}

class BookingRepository {
  BookingRepository(this._api);
  final ApiClient _api;

  Future<PricePreview> preview({required int providerId, int? serviceId, String? coupon, int? requestedMinutes, String? requestedQuantity, double? latitude, double? longitude}) async =>
      PricePreview(asMap(await _api.post('/checkout/preview', body: {'providerId': providerId, if (serviceId != null) 'serviceId': serviceId, if (coupon != null && coupon.isNotEmpty) 'couponCode': coupon, if (requestedMinutes != null) 'requestedMinutes': requestedMinutes, if (requestedQuantity != null) 'requestedQuantity': requestedQuantity, if (latitude != null) 'latitude': latitude, if (longitude != null) 'longitude': longitude}, idempotent: true)));

  Future<JsonMap> bookingAttachmentLimits() async {
    final config = asMap(await _api.get('/me/booking-photo-drafts/config'));
    return toBool(config['enabled']) ? config : {};
  }

  Future<String> uploadPhoto(
      String name, List<int> bytes, String contentType, CancelToken cancel) async {
    final data = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes,
          filename: name, contentType: DioMediaType.parse(contentType)),
    });
    final response = asMap(await _api.post('/me/booking-photo-drafts',
        body: data, cancel: cancel));
    final id = toStr(response['id']);
    if (id == null || id.isEmpty) throw StateError('Missing photo draft ID');
    return id;
  }

  Future<void> discardPhoto(String id) => _api.delete('/me/booking-photo-drafts/$id');

  Future<bool> workPhotoUploadEnabled() async {
    return toBool(asMap(await _api.get('/provider/work-photos/config'))['enabled']);
  }

  Future<void> uploadWorkPhoto(
      int id, String purpose, String name, List<int> bytes, String mime) async {
    final body = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes,
          filename: name, contentType: DioMediaType.parse(mime)),
    });
    await _api.post('/provider/bookings/$id/work-photos/$purpose', body: body);
  }

  Future<List<BookingPhotoView>> bookingPhotos(int id) async {
    final rows = asMapList(await _api.get('/bookings/$id/photos'));
    return [
      for (final row in rows)
        if (Uri.tryParse(toStr(row['url']) ?? '') case final Uri url
            when url.scheme == 'https' && url.host.isNotEmpty)
          BookingPhotoView(url, toStr(row['purpose']) ?? 'ATTACHMENT',
              toUtc(row['uploadedAt']), toStr(row['contentType']),
              thumbnailUrl: Uri.tryParse(toStr(row['thumbnailUrl']) ?? '')),
    ];
  }

  /// NOT idempotent and NOT retried automatically: a duplicate would create a second booking.
  Future<Booking> create(CreateBookingRequest r) async => Booking(asMap(await _api.post('/bookings', body: r.toJson())));

  Future<List<Booking>> mine({int page = 0, int size = 30}) async => asMapList(await _api.get('/bookings', query: {'page': page, 'size': size})).map(Booking.new).toList();
  Future<Booking> detail(int id) async => Booking(asMap(await _api.get('/bookings/$id')));

  Future<Booking> setStatus(int id, String status, {String? reason, String? startCode, num? finalAmount}) async => Booking(asMap(await _api.patch('/bookings/$id/status', body: {
        'status': status,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        if (startCode != null && startCode.isNotEmpty) 'startCode': startCode,
        if (finalAmount != null) 'finalAmount': finalAmount,
      })));

  Future<void> markPaid(int id, {String? method}) => _api.post('/bookings/$id/payment-received', body: method == null ? null : {'method': method});

  Future<List<ChatMessage>> messages(int id) async => asMapList(await _api.get('/bookings/$id/messages')).map(ChatMessage.new).toList().reversed.toList();
  Future<void> sendMessage(int id, String body) => _api.post('/bookings/$id/messages', body: {'body': body.trim()});

  Future<void> review({required int bookingId, required int rating, String? comment}) =>
      _api.post('/reviews', body: {'bookingId': bookingId, 'rating': rating, if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim()});
  Future<void> replyToReview(int reviewId, String text) => _api.post('/reviews/$reviewId/reply', body: {'response': text});

  Future<void> setFavourite(int providerId, bool on) => on ? _api.post('/me/favourites/$providerId', idempotent: true) : _api.delete('/me/favourites/$providerId');
  Future<List<int>> favourites() async => (await _api.get('/me/favourites') as List).map((e) => toInt(e) ?? 0).toList();
}

final bookingRepositoryProvider = Provider<BookingRepository>((ref) => BookingRepository(ref.watch(apiClientProvider)));

/// Provider families watch the signed-in user's id so a different account never sees cached data.
int? _uid(Ref ref) => ref.watch(sessionProvider.select((s) => s.user?.id));

final myBookingsProvider = FutureProvider.autoDispose<List<Booking>>((ref) async {
  _uid(ref);
  final s = ref.read(sessionProvider);
  if (!s.isAuthed || s.actor != Actor.customer) return const [];
  return ref.watch(bookingRepositoryProvider).mine();
});

final bookingDetailProvider = FutureProvider.autoDispose.family<Booking, int>((ref, id) {
  _uid(ref);
  return ref.watch(bookingRepositoryProvider).detail(id);
});

final bookingMessagesProvider = FutureProvider.autoDispose.family<List<ChatMessage>, int>((ref, id) => ref.watch(bookingRepositoryProvider).messages(id));

final favouritesProvider = FutureProvider.autoDispose<List<int>>((ref) async {
  _uid(ref);
  final s = ref.read(sessionProvider);
  if (!s.isAuthed || s.actor != Actor.customer) return const [];
  return ref.watch(bookingRepositoryProvider).favourites();
});
