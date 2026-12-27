import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';

class Category {
  const Category(this.raw);
  final JsonMap raw;
  int get id => toInt(raw['id']) ?? 0;
  String get name => toStr(raw['name']) ?? '';
  String get slug => toStr(raw['slug']) ?? '';
  String? get icon => toStr(raw['icon']);
  String? get description => toStr(raw['description']);
  bool get featured => toBool(raw['is_featured']);
  int? get etaMinutes => toInt(raw['eta_minutes']);
  int get providerCount => toInt(raw['provider_count']) ?? 0;
}

String serviceRateSuffix(JsonMap row, String hour, String unit, [String inspection = 'inspection only']) {
  return switch (row['pricing_type']) {
    'HOURLY' => ' / $hour',
    'INSPECTION_QUOTE' => ' · $inspection',
    'UNIT_BASED' => ' / ${row['unit_label'] ?? unit}',
    _ => '',
  };
}

class ServiceItem {
  const ServiceItem(this.raw);
  final JsonMap raw;
  int get id => toInt(raw['id']) ?? 0;
  String get name => toStr(raw['name']) ?? '';
  String? get description => toStr(raw['description']);
  num? get price => (raw['base_price'] ?? raw['price']) as num?;
  int? get durationMinutes => toInt(raw['duration_minutes']);
}

class PromoBanner {
  const PromoBanner(this.raw);
  final JsonMap raw;
  JsonMap get presentation => asMap(raw['presentation']);
  String? get imageUrl => toStr(raw['mobile_image_url']) ?? toStr(raw['desktop_image_url']) ?? toStr(raw['offline_artwork']);
  String get action => toStr(presentation['action']) ?? 'LEGACY';
  String? get target => toStr(presentation['target']);
  bool get imageOnly => presentation['mode'] == 'IMAGE_ONLY';
  String? get background => toStr(presentation['background']);
  String? get textColor => toStr(presentation['textColor']);
  String? get buttonColor => toStr(presentation['buttonColor']);
  String localizedTitle(bool hindi) =>
      (hindi ? toStr(presentation['titleHi']) : null) ?? title;
  String? localizedSubtitle(bool hindi) =>
      (hindi ? toStr(presentation['subtitleHi']) : null) ?? subtitle;
  String? localizedCta(bool hindi) =>
      (hindi ? toStr(presentation['ctaHi']) : null) ?? ctaLabel;
  String get title => toStr(raw['title']) ?? '';
  String? get subtitle => toStr(raw['subtitle']);
  String? get emoji => toStr(raw['emoji']);
  String? get ctaLabel => toStr(raw['cta_label']);
  String? get categorySlug => toStr(raw['target_category_slug']);
  String? get couponCode => toStr(raw['coupon_code']);

  /// `gradient` is a CSS-ish string on the web; the app only needs two brand-safe colours.
  String? get gradient => toStr(raw['gradient']);
}

class Partner {
  const Partner(this.raw);
  final JsonMap raw;
  int get id => toInt(raw['id']) ?? 0;
  List<JsonMap> get ratingDistribution => asMapList(raw['rating_distribution']);
  String get name => toStr(raw['business_name']) ?? toStr(raw['name']) ?? '';
  String? get providerName => toStr(raw['provider_name']);
  String? get description => toStr(raw['description']);
  String? get category => toStr(raw['category']);
  String? get categorySlug => toStr(raw['category_slug']);
  String? get city => toStr(raw['city']);
  String? get address => toStr(raw['address']);
  String? get avatarEmoji => toStr(raw['avatar_emoji']);
  double? get rating => toDouble(raw['average_rating']);
  int get reviewCount => toInt(raw['review_count']) ?? 0;
  bool get verified => toBool(raw['verified']);
  int get avatarIndex => toInt(raw['avatar_index']) ?? 0;
  bool get availableNow => toBool(raw['available_now']);
  bool get emergency => toBool(raw['emergency_available']);
  num? get selectedServicePrice => raw['selected_service_price'] as num?;
  num? get priceFrom => raw['price_from'] as num?;
  int get yearsExperience => toInt(raw['years_experience']) ?? 0;
  int get completedJobs => toInt(raw['completed_jobs_count']) ?? 0;
  int? get responseMinutes => toInt(raw['avg_response_minutes']);
  double? get distanceKm => toDouble(raw['distance_km']);
  List<ServiceItem> get services =>
      asMapList(raw['services']).map(ServiceItem.new).toList();
  List<JsonMap> get reviews => asMapList(raw['reviews']);
}

class NearbyPartner {
  const NearbyPartner(this.raw);
  final JsonMap raw;
  int get id => toInt(raw['id']) ?? 0;
  String get name => toStr(raw['name']) ?? '';
  String? get category => toStr(raw['category']);
  double? get rating => toDouble(raw['rating']);
  int get reviewCount => toInt(raw['reviewCount']) ?? 0;
  bool get verified => toBool(raw['verified']);
  String? get avatarEmoji => toStr(raw['avatarEmoji']);
  double? get distanceKm => toDouble(raw['distanceKm']);
  int? get approxMinutes => toInt(raw['approxTravelMinutes']);
}

@immutable
class ProviderQuery {
  const ProviderQuery(
      {this.categorySlug,
      this.q,
      this.sort = 'best',
      this.available = false,
      this.verified = false,
      this.serviceId,
      this.minExperience,
      this.lat,
      this.lng});
  final String? categorySlug, q;
  final String sort;
  final bool available, verified;
  final int? serviceId, minExperience;
  final double? lat, lng;

  ProviderQuery copy(
          {String? sort, bool? available, bool? verified, String? q, int? service, int? experience}) =>
      ProviderQuery(
          categorySlug: categorySlug,
          q: q ?? this.q,
          sort: sort ?? this.sort,
          available: available ?? this.available,
          verified: verified ?? this.verified,
          serviceId: service == 0 ? null : service ?? serviceId,
          minExperience: experience == 0 ? null : experience ?? minExperience,
          lat: lat,
          lng: lng);

  ProviderQuery atLocation(double? latitude, double? longitude) => ProviderQuery(
    categorySlug:categorySlug, q:q, sort:sort, available:available, verified:verified,
    serviceId:serviceId, minExperience:minExperience, lat:latitude, lng:longitude,
  );

  @override
  bool operator ==(Object other) =>
      other is ProviderQuery &&
      other.categorySlug == categorySlug &&
      other.q == q &&
      other.sort == sort &&
      other.available == available &&
      other.verified == verified &&
      other.serviceId == serviceId &&
      other.minExperience == minExperience &&
      other.lat == lat &&
      other.lng == lng;
  @override
  int get hashCode =>
      Object.hash(categorySlug, q, sort, available, verified, lat, lng, serviceId, minExperience);
}

class CatalogRepository {
  CatalogRepository(this._api, [this._prefs]);
  final SharedPreferences? Function()? _prefs;
  static const _categoryCache = 'dialoo.public.categories.v1';
  final ApiClient _api;

  Future<List<Category>> categories() async {
    SharedPreferences? prefs;
    try { prefs = _prefs?.call(); } catch (_) { /* Optional offline cache. */ }
    try {
      final rows = asMapList(await _api.get('/categories',auth:false));
      final encoded = jsonEncode({'savedAt':DateTime.now().millisecondsSinceEpoch,'rows':rows});
      if (prefs != null && encoded.length <= 128000) {
        unawaited(prefs.setString(_categoryCache,encoded).then<void>((_) {}, onError: (Object _) {}));
      }
      return rows.map(Category.new).toList();
    } catch (_) {
      final stored = prefs?.getString(_categoryCache);
      if (stored == null) rethrow;
      try {
        final data = asMap(jsonDecode(stored));
        final saved = toInt(data['savedAt']);
        final age = saved == null ? -1 : DateTime.now().millisecondsSinceEpoch - saved;
        if (age >= 0 && age <= const Duration(hours:24).inMilliseconds) {
          return asMapList(data['rows']).map(Category.new).toList();
        }
      } catch (_) {
        // An invalid cache must not mask the catalog request error.
      }
      rethrow;
    }
  }

  Future<List<ServiceItem>> services(String slug, {String language = 'en'}) async {
    SharedPreferences? prefs;
    try { prefs = _prefs?.call(); } catch (_) {}
    final key = 'dialoo.public.services.app.v1.${language == 'hi' ? 'hi' : 'en'}';
    try {
      final rows = asMapList(await _api.get('/categories/$slug/services', auth: false));
      // Persist a single category per language and omit stale prices.
      final metadata = rows.take(100).map((row) => {
        'id': row['id'], 'name': row['name'], 'description': row['description'],
      }).toList();
      final encoded = jsonEncode({
        'slug': slug, 'savedAt': DateTime.now().millisecondsSinceEpoch, 'rows': metadata,
      });
      if (prefs != null && encoded.length <= 96000) {
        unawaited(prefs.setString(key, encoded).then<void>((_) {}, onError: (Object _) {}));
      }
      return rows.map(ServiceItem.new).toList();
    } catch (_) {
      try {
        final stored = prefs?.getString(key);
        if (stored != null && stored.length <= 96000) {
          final data = asMap(jsonDecode(stored));
          final saved = toInt(data['savedAt']);
          final age = saved == null ? -1 : DateTime.now().millisecondsSinceEpoch - saved;
          if (data['slug'] == slug && age >= 0 &&
              age <= const Duration(hours: 24).inMilliseconds && data['rows'] is List) {
            return asMapList(data['rows']).map(ServiceItem.new).toList();
          }
        }
      } catch (_) {
        if (prefs != null) {
          unawaited(prefs.remove(key).then<void>((_) {}, onError: (Object _) {}));
        }
      }
      rethrow;
    }
  }

  final _bannerWrites = <String, int>{};

  bool _publicArtwork(Object? value) {
    if (value is! String || value.length > 350000 ||
        !RegExp(r'^data:image/(png|webp|jpeg);base64,[A-Za-z0-9+/]+=*$').hasMatch(value)) return false;
    try {
      return Uri.parse(value).data!.contentAsBytes().isNotEmpty;
    } on FormatException {
      return false;
    }
  }

  Future<List<PromoBanner>> banners({String language = 'en'}) async {
    SharedPreferences? prefs;
    try { prefs = _prefs?.call(); } catch (_) {}
    final key = 'dialoo.public.banners.app.v2.${language == 'hi' ? 'hi' : 'en'}';
    try {
      final rows = asMapList(await _api.get('/banners', query: {'platform': 'APP'}, auth: false));
      final publicText = rows
          .take(30).map((row) => {
            for (final name in ['id','title','subtitle','emoji','gradient','cta_label','expires_at_utc'])
              if (row[name] is String || row[name] is num) name: row[name],
            'presentation': {
              for (final name in ['titleHi','subtitleHi','ctaHi','background','textColor','buttonColor','mode'])
                if (asMap(row['presentation'])[name] is String) name: asMap(row['presentation'])[name],
              'action': 'NONE',
            },
          }).toList();
      if (prefs != null) {
        final selected = prefs;
        final generation = (_bannerWrites[key] ?? 0) + 1;
        _bannerWrites[key] = generation;
        unawaited(() async {
          try {
            int count = 0;
            for (var i = 0; i < publicText.length && count < 2; i++) {
              final row = rows[i];
              if (asMap(row['presentation'])['publicArtwork'] != true) continue;
              final variant = row['mobile_artwork_version'] != null ? 'mobile' : 'desktop';
              final version = row['${variant}_artwork_version'];
              final id = toInt(row['id']);
              if (version is! String || id == null) continue;
              count++;
              try {
                final cached = asMap(await _api.get('/banners/$id/public-artwork/$variant',
                    query: {'platform': 'APP'}, auth: false));
                if (cached['version'] == version && _publicArtwork(cached['data'])) {
                  publicText[i]['offline_artwork'] = cached['data'];
                  publicText[i]['offline_artwork_version'] = version;
                }
              } catch (_) { /* Public text is still available. */ }
            }
            final display = publicText.where((row) =>
                asMap(row['presentation'])['mode'] != 'IMAGE_ONLY' || row.containsKey('offline_artwork'));
            final data = jsonEncode({'savedAt': DateTime.now().millisecondsSinceEpoch, 'rows': display.toList()});
            if (_bannerWrites[key] != generation) return;
            if (data.length <= 820000) await selected.setString(key, data);
            else await selected.remove(key);
          } catch (_) { /* Optional public cache. */ }
        }());
      }
      return rows.map(PromoBanner.new).toList();
    } catch (_) {
      try {
        final raw = prefs?.getString(key);
        if (raw != null && raw.length > 820000) throw const FormatException('Oversized cache');
        final data=asMap(jsonDecode(raw ?? '{}'));
        final saved=toInt(data['savedAt']);
        final now=DateTime.now();
        final age=saved==null ? -1 : now.millisecondsSinceEpoch-saved;
        if (age>=0 && age<=const Duration(minutes:5).inMilliseconds) {
          return asMapList(data['rows']).where((row) {
            if (!_publicArtwork(row['offline_artwork'])) row.remove('offline_artwork');
            row.remove('mobile_image_url');
            row.remove('desktop_image_url');
            row['presentation'] = {...asMap(row['presentation']), 'action': 'NONE'};
            final expiry=toUtc(row['expires_at_utc']);
            return row['expires_at_utc']==null || (expiry!=null && now.isBefore(expiry));
          }).map(PromoBanner.new).toList();
        }
      } catch (_) {
        if (prefs != null) {
          unawaited(prefs.remove(key).then<void>((_) {}, onError: (Object _) {}));
        }
      }
      rethrow;
    }
  }
  Future<List<JsonMap>> coupons() async =>
      asMapList(await _api.get('/coupons/available', auth: false));
  Future<JsonMap> suggest(String q) async =>
      asMap(await _api.get('/search/suggest', query: {'q': q}, auth: false));

  Future<List<Partner>> providers(ProviderQuery q,
      {int page = 0, int size = 20}) async {
    final res = await _api.get('/providers', auth: false, query: {
      'categorySlug': q.categorySlug,
      'serviceId': q.serviceId,
      'minExperience': q.minExperience,
      'q': q.q,
      'sort': (q.sort == 'nearest' && (q.lat == null || q.lng == null))
          ? 'best'
          : q.sort,
      if (q.available) 'available': true,
      if (q.verified) 'verified': true,
      'lat': q.lat,
      'lng': q.lng,
      'page': page,
      'size': size,
    });
    return asMapList(res).map(Partner.new).toList();
  }

  Future<Partner> provider(int id) async =>
      Partner(asMap(await _api.get('/providers/$id', auth: false)));

  /// Customer-only (ACTOR_CUSTOMER). Never returns partner coordinates, only distance + ETA.
  Future<List<NearbyPartner>> nearby(double lat, double lng,
      {String? categorySlug, double? radiusKm}) async {
    final m = asMap(await _api.get('/partners/nearby', query: {
      'lat': lat,
      'lng': lng,
      'categorySlug': categorySlug,
      'radiusKm': radiusKm
    }));
    return asMapList(m['partners']).map(NearbyPartner.new).toList();
  }

  Future<Map<String, bool>> featureFlags() async =>
      asMap(await _api.get('/feature-flags', auth: false))
          .map((k, v) => MapEntry(k, toBool(v)));
}

final catalogRepositoryProvider = Provider<CatalogRepository>(
    (ref) => CatalogRepository(ref.watch(apiClientProvider), () => ref.read(sharedPrefsProvider)));

final categoriesProvider = FutureProvider<List<Category>>(
    (ref) => ref.watch(catalogRepositoryProvider).categories());
final bannersProvider = FutureProvider<List<PromoBanner>>(
    (ref) => ref.watch(catalogRepositoryProvider).banners(language: ref.watch(localeProvider).languageCode));
final featureFlagsProvider = FutureProvider<Map<String, bool>>((ref) async {
  try {
    return await ref.watch(catalogRepositoryProvider).featureFlags();
  } catch (_) {
    return const {};
  }
});

final providerDetailProvider = FutureProvider.autoDispose.family<Partner, int>(
    (ref, id) => ref.watch(catalogRepositoryProvider).provider(id));
final serviceListProvider = FutureProvider.autoDispose
    .family<List<ServiceItem>, String>(
        (ref, slug) => ref.watch(catalogRepositoryProvider).services(slug, language: ref.watch(localeProvider).languageCode));

/// Paginated provider list with infinite scroll.
class PagedProviders {
  const PagedProviders(
      {this.items = const [],
      this.loading = false,
      this.done = false,
      this.error,
      this.page = 0});
  final List<Partner> items;
  final bool loading, done;
  final Object? error;
  final int page;
}

class ProviderListController extends StateNotifier<PagedProviders> {
  ProviderListController(this._repo, this.query)
      : super(const PagedProviders()) {
    loadMore();
  }
  final CatalogRepository _repo;
  final ProviderQuery query;
  static const _size = 20;
  int _generation = 0;

  Future<void> loadMore() async {
    if (state.loading || state.done) return;
    final generation = _generation;
    state = PagedProviders(items: state.items, loading: true, page: state.page);
    try {
      final next = await _repo.providers(query, page: state.page, size: _size);
      if (!mounted || generation != _generation) return;
      state = PagedProviders(
          items: [...state.items, ...next],
          page: state.page + 1,
          done: next.length < _size);
    } catch (e) {
      if (!mounted || generation != _generation) return;
      state = PagedProviders(
          items: state.items, error: e, page: state.page, done: true);
    }
  }

  Future<void> refresh() async {
    _generation++;
    state = const PagedProviders();
    await loadMore();
  }
}

final providerListProvider = StateNotifierProvider.autoDispose
    .family<ProviderListController, PagedProviders, ProviderQuery>(
  (ref, q) => ProviderListController(ref.watch(catalogRepositoryProvider), q),
);
