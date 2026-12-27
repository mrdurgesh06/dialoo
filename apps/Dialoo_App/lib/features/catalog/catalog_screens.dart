import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../partner/partner_avatar.dart';
import '../../core/localization/catalog_text.dart';
import '../../core/media/feature_media.dart';
import '../profile/partner_portfolio.dart';
import '../profile/weekly_schedule.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../addresses/location_controller.dart';
import '../auth/application/session_controller.dart';
import '../auth/domain/app_user.dart';
import '../booking/booking_data.dart';
import 'catalog_data.dart';

class PartnerCard extends StatelessWidget {
  const PartnerCard({super.key, required this.p, this.onTap});
  final Partner p;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(Brand.radius),
    onTap: onTap ?? () => context.push('/c/provider/${p.id}'),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Brand.radius),
        border: Border.all(color: Brand.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SharedPartnerImage(url: p.raw['photo_url']?.toString(), size: 56, fallback: p.avatarIndex > 0 ? PartnerAvatar(index: p.avatarIndex, size: 56) : EmojiAvatar(p.avatarEmoji, size: 56)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (p.verified)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.verified_rounded,
                          size: 17,
                          color: Brand.blue,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${context.catalog(p.raw, 'category') ?? ''}${p.city == null ? '' : ' · ${p.city}'}',
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    RatingPill(rating: p.rating, count: p.reviewCount),
                    if (p.distanceKm != null)
                      Text(
                        '${p.distanceKm} km',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Brand.blue,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 5,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: p.availableNow
                            ? const Color(0xFFE8F8EF)
                            : const Color(0xFFF1F3F7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        context.tr(
                          p.availableNow ? 'prov.available' : 'prov.offline',
                        ),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: p.availableNow
                              ? const Color(0xFF0B6B3A)
                              : Brand.muted,
                        ),
                      ),
                    ),
                    if (p.selectedServicePrice != null || p.priceFrom != null)
                      // A Wrap child is already bounded by the card width, so long Hindi/rate text wraps here.
                      // (Flexible is only valid inside Row/Column and asserted here.)
                      Text(
                        p.selectedServicePrice != null
                            ? '${context.tr('prov.selectedRate')} · ${rupees(p.selectedServicePrice)}${serviceRateSuffix(p.raw, context.tr('pricing.hour'), context.tr('pricing.unit'), context.tr('inspection.fee'))}'
                            : '${context.tr('prov.from')} ${rupees(p.priceFrom)}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Partner list for a category (slug) or a text query, with filters, sorting and infinite scroll.
class PartnerListScreen extends ConsumerStatefulWidget {
  const PartnerListScreen({super.key, this.slug, this.title, this.q});
  final String? slug, title, q;
  @override
  ConsumerState<PartnerListScreen> createState() => _PartnerListScreenState();
}

class _PartnerListScreenState extends ConsumerState<PartnerListScreen> {
  late ProviderQuery _q;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final loc = ref.read(serviceLocationProvider).location;
    _q = ProviderQuery(
      categorySlug: widget.slug,
      q: widget.q,
      sort: loc != null ? 'nearest' : 'best',
      lat: loc?.lat,
      lng: loc?.lng,
    );
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        ref.read(providerListProvider(_q).notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(serviceLocationProvider.select((state) => (state.location?.lat, state.location?.lng)),
      (before, after) {
        if (before != after && mounted) {
          setState(() => _q = _q.atLocation(after.$1,after.$2));
          if (_scroll.hasClients) _scroll.jumpTo(0);
        }
      });
    final s = ref.watch(providerListProvider(_q));
    final slug = widget.slug;
    final services = slug == null ? null : ref.watch(serviceListProvider(slug)).valueOrNull;
    final sorts = const ['best', 'rating', 'price', 'nearest', 'fastest'];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? widget.q ?? context.tr('search')),
      ),
      body: Column(
        children: [
          if (services != null && services.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: DropdownButtonFormField<int>(
                initialValue: services.any((item) => item.id == _q.serviceId) ? _q.serviceId : 0,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('prov.compareService')),
                items: [
                  DropdownMenuItem(value: 0, child: Text(context.tr('prov.allServices'))),
                  for (final item in services)
                    DropdownMenuItem(value: item.id, child: Text(context.catalog(item.raw, 'name') ?? '', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (id) => setState(() => _q = _q.copy(service: id)),
              ),
            ),
          SizedBox(
            height: 34 + MediaQuery.textScalerOf(context).scale(22),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                FilterChip(
                  label: Text(context.tr('prov.filter.available')),
                  selected: _q.available,
                  onSelected: (v) => setState(() => _q = _q.copy(available: v)),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(context.tr('prov.filter.verified')),
                  selected: _q.verified,
                  onSelected: (v) => setState(() => _q = _q.copy(verified: v)),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(context.tr('prov.experienceFilter')),
                  selected: _q.minExperience != null,
                  onSelected: (value) => setState(() => _q = _q.copy(experience: value ? 5 : 0)),
                ),
                const SizedBox(width: 8),
                for (final k in sorts) ...[
                  ChoiceChip(
                    label: Text(context.tr('prov.sort.$k')),
                    selected: _q.sort == k,
                    onSelected: (_) => setState(() => _q = _q.copy(sort: k)),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: s.items.isEmpty && s.loading
                ? const SkeletonList(itemHeight: 120)
                : s.items.isEmpty && s.error != null
                ? ErrorState(
                    error: s.error!,
                    onRetry: () =>
                        ref.read(providerListProvider(_q).notifier).refresh(),
                  )
                : s.items.isEmpty
                ? EmptyState(
                    icon: Icons.search_off_rounded,
                    title: context.tr('prov.none'),
                  )
                : RefreshIndicator(
                    onRefresh: () =>
                        ref.read(providerListProvider(_q).notifier).refresh(),
                    child: ListView.separated(
                      controller: _scroll,
                      padding: const EdgeInsets.all(16),
                      itemCount: s.items.length + (s.loading ? 1 : 0),
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => i >= s.items.length
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(),
                              ),
                            )
                          : PartnerCard(
                              p: s.items[i],
                              onTap: _q.serviceId == null || !s.items[i].availableNow
                                  ? null
                                  : () => context.push('/c/checkout/${s.items[i].id}?service=${_q.serviceId}'),
                            ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _c = TextEditingController();
  Timer? _t;
  Map<String, dynamic>? _res;
  Object? _err;
  int _gen = 0;

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _on(String q) {
    _t?.cancel();
    final my = ++_gen;
    setState(() {
      _res = null;
      _err = null;
    });
    if (q.trim().length < 2) {
      return;
    }
    _t = Timer(const Duration(milliseconds: 400), () async {
      try {
        final r = await ref.read(catalogRepositoryProvider).suggest(q.trim());
        if (mounted && my == _gen) {
          setState(() {
            _res = r;
            _err = null;
          });
        }
      } catch (e) {
        if (mounted && my == _gen) setState(() => _err = e);
      }
    });
  }

  void _submit(String q) {
    if (q.trim().length >= 2) {
      context.push('/c/search/results?q=${Uri.encodeQueryComponent(q.trim())}');
    }
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> l(String k) => ((_res?[k] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final categories = l('categories');
    final services = l('services');
    final partners = l('providers');
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('search'))),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _c,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _on,
                onSubmitted: _submit,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: context.tr('home.search'),
                  suffixIcon: IconButton(
                    tooltip: context.tr('search.clear'),
                    onPressed: () {
                      _c.clear();
                      _on('');
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _err != null
                  ? ErrorState(error: _err!, onRetry: () => _on(_c.text))
                  : _res == null
                  ? (_c.text.trim().length < 2
                        ? EmptyState(
                            icon: Icons.search_rounded,
                            title: context.tr('search.prompt'),
                          )
                        : const SkeletonList(count: 3, itemHeight: 62))
                  : categories.isEmpty && services.isEmpty && partners.isEmpty
                  ? EmptyState(
                      icon: Icons.search_off_rounded,
                      title: context.tr('prov.none'),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        if (categories.isNotEmpty)
                          SectionTitle(context.tr('home.categories')),
                        for (final c in categories)
                          Card(
                            child: ListTile(
                              leading: CategoryIcon(
                                slug: c['slug'] as String?,
                                emoji: c['icon'] as String?,
                                size: 40,
                              ),
                              title: Text(context.catalog(c, 'name') ?? ''),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => context.push(
                                '/c/category/${c['slug']}',
                                extra: context.catalog(c, 'name'),
                              ),
                            ),
                          ),
                        if (services.isNotEmpty)
                          SectionTitle(context.tr('search.services')),
                        for (final service in services)
                          Card(
                            child: ListTile(
                              leading: CategoryIcon(
                                slug: service['category_slug'] as String?,
                                size: 40,
                              ),
                              title: Text(context.catalog(service, 'name') ?? ''),
                              subtitle: Text(rupees(service['base_price'])),
                              onTap: () => context.push(
                                '/c/category/${service['category_slug']}',
                              ),
                            ),
                          ),
                        if (partners.isNotEmpty)
                          SectionTitle(context.tr('search.partners')),
                        for (final partner in partners)
                          Card(
                            child: ListTile(
                              leading: SharedPartnerImage(
                                url: partner['photo_url']?.toString(),
                                size: 40,
                                fallback: (partner['avatar_index'] as num?) != null &&
                                        (partner['avatar_index'] as num) > 0
                                    ? PartnerAvatar(
                                        index: (partner['avatar_index'] as num).toInt(),
                                        size: 40,
                                      )
                                    : EmojiAvatar(partner['avatar_emoji']?.toString(), size: 40),
                              ),
                              title: Text('${partner['business_name']}'),
                              subtitle: Text(context.catalog(partner, 'category') ?? ''),
                              onTap: () =>
                                  context.push('/c/provider/${partner['id']}'),
                            ),
                          ),
                        const SizedBox(height: 16),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class PartnerDetailScreen extends ConsumerWidget {
  const PartnerDetailScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(providerDetailProvider(id));
    final session = ref.watch(sessionProvider);
    final favs = ref.watch(favouritesProvider).valueOrNull ?? const <int>[];
    final isFav = favs.contains(id);
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (session.isAuthed && session.actor == Actor.customer)
            IconButton(
              icon: Icon(
                isFav ? Icons.favorite : Icons.favorite_border,
                color: isFav ? Brand.red : null,
              ),
              onPressed: () async {
                try {
                  await ref
                      .read(bookingRepositoryProvider)
                      .setFavourite(id, !isFav);
                  ref.invalidate(favouritesProvider);
                } catch (e) {
                  if (context.mounted) showError(context, e);
                }
              },
            ),
        ],
      ),
      body: async.when(
        loading: () => const SkeletonList(count: 4, itemHeight: 110),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(providerDetailProvider(id)),
        ),
        data: (p) => Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      SharedPartnerImage(url: p.raw['photo_url']?.toString(), size: 76, fallback: p.avatarIndex > 0 ? PartnerAvatar(index: p.avatarIndex, size: 76) : EmojiAvatar(p.avatarEmoji, size: 76)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    p.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                ),
                                if (p.verified)
                                  const Padding(
                                    padding: EdgeInsets.only(left: 6),
                                    child: Icon(
                                      Icons.verified_rounded,
                                      color: Brand.blue,
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              '${context.catalog(p.raw, 'category') ?? ''}${p.city == null ? '' : ' · ${p.city}'}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 6),
                            RatingPill(rating: p.rating, count: p.reviewCount),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _Stat(
                        label: context.tr('prov.exp'),
                        value: '${p.yearsExperience}',
                      ),
                      _Stat(
                        label: context.tr('nav.jobs'),
                        value: '${p.completedJobs}',
                      ),
                      _Stat(
                        label: context.tr('prov.from'),
                        value: rupees(p.priceFrom),
                      ),
                    ],
                  ),
                  if (p.description != null) ...[
                    const SizedBox(height: 16),
                    Text(p.description!),
                  ],
                  SectionTitle(context.tr('prov.services')),
                  for (final s in p.services)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      // Not a ListTile: its trailing slot is unbounded, so a long rate ("₹123456 + inspection fee")
                      // or large text consumed the whole tile and the service list failed to lay out on 320 dp phones.
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: p.availableNow
                              ? () => context.push(
                                  '/c/checkout/${p.id}?service=${s.id}',
                                )
                              : null,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 56),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: LayoutBuilder(
                                builder: (context, box) => Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            context.catalog(s.raw, 'name') ?? '',
                                            style: const TextStyle(fontWeight: FontWeight.w700),
                                          ),
                                          if (s.durationMinutes != null)
                                            Text(
                                              '~${s.durationMinutes} ${context.tr('trk.min')}',
                                              style: Theme.of(context).textTheme.bodySmall,
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    ConstrainedBox(
                                      constraints: BoxConstraints(maxWidth: box.maxWidth * 0.42),
                                      child: Text(
                                        '${rupees(s.price)}${serviceRateSuffix(s.raw, context.tr('pricing.hour'), context.tr('pricing.unit'), context.tr('inspection.fee'))}',
                                        textAlign: TextAlign.end,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  WeeklySchedule(partnerId: p.id),
                  PublicPortfolio(partnerId: p.id, canBook: p.availableNow),
                  SectionTitle(context.tr('prov.reviews')),
                  Wrap(spacing: 10, children: [
                    for (final row in p.ratingDistribution) Text('${row['rating']} ★ · ${row['total']}'),
                  ]),
                  if (p.reviews.isEmpty)
                    Text(
                      context.tr('prov.noReviews'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  for (final r in p.reviews)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 12,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    context.tr('review.verified'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  RatingPill(
                                    rating: (r['rating'] as num?)?.toDouble(),
                                  ),
                                ],
                              ),
                              if (r['comment'] != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text('${r['comment']}'),
                                ),
                              FeatureAssetGallery(assets: r['media'], onRefresh: () => ref.refresh(providerDetailProvider(id).future)),
                              if (r['provider_response'] != null)
                                Container(
                                  margin: const EdgeInsets.only(top: 8),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Brand.blueSoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${r['provider_response']}',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: BusyButton(
                  label: context.tr(
                    p.availableNow ? 'prov.book' : 'prov.offline',
                  ),
                  onPressed: p.availableNow
                      ? () => context.push('/c/checkout/${p.id}')
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Brand.blueSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 17,
              color: Brand.blue,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: Brand.muted),
          ),
        ],
      ),
    ),
  );
}
