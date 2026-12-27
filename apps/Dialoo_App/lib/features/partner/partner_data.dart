import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../auth/application/session_controller.dart';
import '../auth/domain/app_user.dart';
import '../booking/booking_data.dart';

class PartnerProfile {
  const PartnerProfile(this.raw);
  final JsonMap raw;
  int get id => toInt(raw['id']) ?? 0;
  int? get avatarIndex => toInt(raw['avatar_index']);
  String get businessName => toStr(raw['business_name']) ?? '';
  /// PENDING | APPROVED | REJECTED | SUSPENDED ...
  String get status => toStr(raw['status']) ?? 'PENDING';
  bool get approved => status == 'APPROVED';
  bool get availableNow => toBool(raw['available_now']);
  String? get category => toStr(raw['category']);
  String? get description => toStr(raw['description']);
  String? get address => toStr(raw['address']);
  num? get priceFrom => raw['price_from'] as num?;
  bool get emergency => toBool(raw['emergency_available']);
  double? get rating => toDouble(raw['average_rating']);
  int get reviewCount => toInt(raw['review_count']) ?? 0;
  String? get publicId => toStr(raw['public_id']);
}

class PartnerSummary {
  const PartnerSummary(this.raw);
  final JsonMap raw;
  int get newRequests => toInt(raw['new_requests']) ?? 0;
  int get activeJobs => toInt(raw['active_jobs']) ?? 0;
  num? get recordedServicePayments => raw['recorded_service_payments'] as num?;
  int? get pendingQuotations => toInt(raw['pending_quotations']);
  int? get pendingAdjustments => toInt(raw['pending_adjustments']);
  num get today => (raw['earnings_today'] as num?) ?? 0;
  num get total => (raw['earnings_total'] as num?) ?? 0;
  num get unpaid => (raw['unpaid_total'] as num?) ?? 0;
  int get completed => toInt(raw['completed_jobs_count']) ?? 0;
  double? get rating => toDouble(raw['average_rating']);
}

class PartnerApplication {
  PartnerApplication({required this.businessName, required this.categoryId, this.description, required this.address, required this.city, required this.priceFrom, required this.yearsExperience, this.serviceIds = const [], this.emergency = false, this.latitude, this.longitude});
  final String businessName, address, city;
  final String? description;
  final int categoryId, yearsExperience;
  final num priceFrom;
  final List<int> serviceIds;
  final bool emergency;
  final double? latitude, longitude;
  JsonMap toJson() => {
        'businessName': businessName.trim(),
        'categoryId': categoryId,
        if (description != null && description!.trim().isNotEmpty) 'description': description!.trim(),
        'address': address.trim(),
        'city': city.trim(),
        'priceFrom': priceFrom,
        'yearsExperience': yearsExperience,
        'serviceIds': serviceIds,
        'emergencyAvailable': emergency,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      };
}

class PartnerRepository {
  PartnerRepository(this._api);
  final ApiClient _api;

  /// Returns null when the account has no partner application yet (backend answers 400 "No provider application exists...").
  Future<PartnerProfile?> me() async {
    try {
      return PartnerProfile(asMap(await _api.get('/provider/me')));
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.badRequest && e.message.toLowerCase().contains('no provider application')) return null;
      rethrow;
    }
  }

  Future<void> apply(PartnerApplication a) => _api.post('/providers/apply', body: a.toJson());
  Future<PartnerSummary> summary() async => PartnerSummary(asMap(await _api.get('/provider/summary')));
  Future<List<Booking>> bookings({String? status}) async => asMapList(await _api.get('/provider/bookings', query: {'status': status})).map(Booking.new).toList();
  Future<bool> setAvailable(bool on) async => toBool(asMap(await _api.patch('/provider/availability', body: {'availableNow': on}))['availableNow']);
  Future<PartnerProfile> updateProfile({String? description, num? priceFrom, String? address, bool? emergency, int? avatarIndex}) async => PartnerProfile(asMap(await _api.patch('/provider/me', body: {
        if (description != null) 'description': description,
        if (priceFrom != null) 'priceFrom': priceFrom,
        if (address != null) 'address': address,
        if (emergency != null) 'emergencyAvailable': emergency,
        if (avatarIndex != null) 'avatarIndex': avatarIndex,
      })));
  Future<String> presenceState() async => toStr(asMap(await _api.get('/provider/location/status'))['state']) ?? 'OFFLINE';
  Future<JsonMap> subscription() async => asMap(await _api.get('/provider/subscription'));
  Future<List<JsonMap>> plans() async => asMapList(await _api.get('/subscription-plans', auth: false));
  Future<JsonMap> choosePlan(int planId) async => asMap(await _api.post('/provider/subscription', body: {'planId': planId}));
}

final partnerRepositoryProvider = Provider<PartnerRepository>((ref) => PartnerRepository(ref.watch(apiClientProvider)));

bool _isPartner(Ref ref) {
  final s = ref.watch(sessionProvider);
  return s.isAuthed && s.actor == Actor.provider;
}

final partnerProfileProvider = FutureProvider.autoDispose<PartnerProfile?>((ref) async {
  if (!_isPartner(ref)) return null;
  return ref.watch(partnerRepositoryProvider).me();
});

final partnerSummaryProvider = FutureProvider.autoDispose<PartnerSummary>((ref) {
  ref.watch(sessionProvider.select((s) => s.user?.id));
  return ref.watch(partnerRepositoryProvider).summary();
});

final partnerBookingsProvider = FutureProvider.autoDispose<List<Booking>>((ref) {
  ref.watch(sessionProvider.select((s) => s.user?.id));
  return ref.watch(partnerRepositoryProvider).bookings();
});
