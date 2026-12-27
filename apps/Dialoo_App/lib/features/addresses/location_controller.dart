import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart' as gc;

import '../../core/location/location_service.dart';
import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../auth/application/session_controller.dart';
import '../auth/domain/app_user.dart';
import 'addresses_data.dart';

/// GET /geo/reverse response (GeoController). Public; server uses its own Google key - none is shipped in the app.
class GeoPlace {
  const GeoPlace(this.raw);
  final JsonMap raw;
  double get lat => toDouble(raw['latitude']) ?? 0;
  double get lng => toDouble(raw['longitude']) ?? 0;
  String? get address => toStr(raw['address']);
  String? get locality => toStr(raw['locality']);
  String? get pincode => toStr(raw['pincode']);
  String? get city => toStr(raw['city']);
  String? get district => toStr(raw['district']);
  String? get state => toStr(raw['state']);
  String? get country => toStr(raw['country']);
  String? get placeId => toStr(raw['placeId']);
  int? get cityId => toInt(raw['cityId']);
  String? get cityName => toStr(raw['cityName']);
  bool get serviceable => toBool(raw['serviceable']);
}

/// GET /serviceability -> SERVICEABLE | OUTSIDE_COVERAGE | CATEGORY_UNAVAILABLE | NO_PARTNERS_AVAILABLE
class Serviceability {
  const Serviceability(this.status, this.serviceable, {this.cityName, this.online});
  final String status;
  final bool serviceable;
  final String? cityName;
  final int? online;
  factory Serviceability.fromJson(JsonMap j) => Serviceability(toStr(j['status']) ?? 'OUTSIDE_COVERAGE', toBool(j['serviceable']), cityName: toStr(j['cityName']), online: toInt(j['onlinePartners']));
}

class GeoRepository {
  GeoRepository(this._api);
  final ApiClient _api;

  Future<GeoPlace> reverse(double lat, double lng) async => GeoPlace(asMap(await _api.get('/geo/reverse', query: {'lat': lat, 'lng': lng}, auth: false)));
  Future<Serviceability> serviceability(double lat, double lng, {String? categorySlug}) async =>
      Serviceability.fromJson(asMap(await _api.get('/serviceability', query: {'lat': lat, 'lng': lng, 'categorySlug': categorySlug}, auth: false)));

  Future<JsonMap> selectedLocation() async => asMap(await _api.get('/me/service-location'));
  Future<void> saveSelected({required double lat, required double lng, required String source, int? cityId, int? savedAddressId, String? label, String? placeId}) =>
      _api.put('/me/service-location', body: {
        'latitude': lat,
        'longitude': lng,
        'precision': 'PIN',
        'source': source,
        if (cityId != null) 'cityId': cityId,
        if (savedAddressId != null) 'savedAddressId': savedAddressId,
        if (label != null) 'label': label,
        if (placeId != null) 'placeId': placeId,
      });
  Future<void> clearSelected() => _api.delete('/me/service-location');

  /// Address search. Uses the device geocoder (no API key needed); the result is only a map target - the backend still
  /// validates coverage via /serviceability and at booking time.
  Future<List<SearchHit>> search(String query) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    try {
      final locs = await gc.locationFromAddress('$q, India');
      final out = <SearchHit>[];
      for (final l in locs.take(5)) {
        String label = q;
        try {
          final p = (await gc.placemarkFromCoordinates(l.latitude, l.longitude)).firstOrNull;
          if (p != null) {
            label = [p.name, p.subLocality, p.locality, p.postalCode].where((e) => e != null && e.trim().isNotEmpty).toSet().join(', ');
          }
        } catch (_) {}
        out.add(SearchHit(l.latitude, l.longitude, label));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }
}

class SearchHit {
  const SearchHit(this.lat, this.lng, this.label);
  final double lat, lng;
  final String label;
}

final geoRepositoryProvider = Provider<GeoRepository>((ref) => GeoRepository(ref.watch(apiClientProvider)));
final locationServiceProvider = Provider<LocationService>((ref) => GeolocatorLocationService());

class ServiceLocation {
  const ServiceLocation({required this.lat, required this.lng, this.title, this.address, this.cityId, this.cityName, this.serviceable, required this.source, this.savedAddressId, this.place});
  final double lat, lng;
  final String? title; // e.g. "Civil Lines" or "Home"
  final String? address;
  final int? cityId;
  final String? cityName;
  final bool? serviceable;
  final String source; // GPS | SAVED | MAP | SEARCH | CITY
  final int? savedAddressId;
  final GeoPlace? place;
}

class ServiceLocationState {
  const ServiceLocationState({this.location, this.busy = false, this.failure, this.error});
  final ServiceLocation? location;
  final bool busy;
  final LocationFailure? failure;
  final Object? error;
  ServiceLocationState copy({ServiceLocation? location, bool? busy, LocationFailure? failure, Object? error, bool clearFailure = false, bool clearError = false}) => ServiceLocationState(
        location: location ?? this.location,
        busy: busy ?? this.busy,
        failure: clearFailure ? null : (failure ?? this.failure),
        error: clearError ? null : (error ?? this.error),
      );
}

/// The customer's confirmed browsing/booking location.
/// - Signed-in customers: persisted by the BACKEND (/me/service-location), exactly like the website.
/// - Guests: kept in memory only (location is never written to local storage).
class ServiceLocationController extends StateNotifier<ServiceLocationState> {
  ServiceLocationController(this._ref) : super(const ServiceLocationState());
  final Ref _ref;

  GeoRepository get _geo => _ref.read(geoRepositoryProvider);
  bool get _persist {
    final s = _ref.read(sessionProvider);
    return s.isAuthed && s.actor == Actor.customer;
  }

  Future<void> restore() async {
    if (state.location != null || !_persist) return;
    try {
      final j = await _geo.selectedLocation();
      final lat = toDouble(j['latitude']), lng = toDouble(j['longitude']);
      if (lat == null || lng == null) return;
      await _apply(lat, lng, source: toStr(j['source']) ?? 'MAP', title: toStr(j['label']), savedAddressId: toInt(j['savedAddressId']), persist: false);
    } catch (_) {
      // Non-fatal: the user can pick a location manually.
    }
  }

  Future<void> detect() async {
    state = state.copy(busy: true, clearFailure: true, clearError: true);
    final r = await _ref.read(locationServiceProvider).current();
    if (!r.ok) {
      state = state.copy(busy: false, failure: r.failure);
      return;
    }
    await _apply(r.position!.latitude, r.position!.longitude, source: 'GPS');
  }

  Future<void> pick(double lat, double lng, {String source = 'MAP', String? title}) => _apply(lat, lng, source: source, title: title);

  Future<void> useSaved(SavedAddress a) async {
    if (a.latitude == null || a.longitude == null) return;
    await _apply(a.latitude!, a.longitude!, source: 'SAVED', title: a.customLabel ?? a.label, savedAddressId: a.id, fallbackAddress: a.fullText);
  }

  Future<void> _apply(double lat, double lng, {required String source, String? title, int? savedAddressId, bool persist = true, String? fallbackAddress}) async {
    state = state.copy(busy: true, clearFailure: true, clearError: true);
    try {
      final place = await _geo.reverse(lat, lng);
      final loc = ServiceLocation(
        lat: lat,
        lng: lng,
        title: title ?? place.locality ?? place.cityName,
        address: place.address ?? fallbackAddress,
        cityId: place.cityId,
        cityName: place.cityName,
        serviceable: place.serviceable,
        source: source,
        savedAddressId: savedAddressId,
        place: place,
      );
      state = ServiceLocationState(location: loc);
      if (persist && _persist && place.serviceable) {
        try {
          await _geo.saveSelected(lat: lat, lng: lng, source: source, cityId: place.cityId, savedAddressId: savedAddressId, label: title == null || title.length > 40 ? null : title, placeId: place.placeId);
        } catch (_) {}
      }
    } catch (e) {
      // Reverse geocoding failed (network/server). Keep the coordinates so browsing still works.
      state = ServiceLocationState(location: ServiceLocation(lat: lat, lng: lng, title: title, address: fallbackAddress, source: source, savedAddressId: savedAddressId), error: e);
    }
  }

  /// Called on logout / account switch so no address data leaks between accounts.
  void clear() => state = const ServiceLocationState();
}

final serviceLocationProvider = StateNotifierProvider<ServiceLocationController, ServiceLocationState>((ref) {
  final c = ServiceLocationController(ref);
  // Drop everything whenever the signed-in user changes.
  ref.listen<int?>(sessionProvider.select((s) => s.user?.id), (prev, next) {
    if (prev != next) c.clear();
  });
  return c;
});
