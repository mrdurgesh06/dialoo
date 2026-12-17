import 'dart:developer' as developer;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/localization/catalog_text.dart';
import '../../core/location/location_service.dart';
import '../../core/providers.dart';
import '../addresses/address_screens.dart' show PickedLocation;
import '../../core/widgets/common.dart';
import '../addresses/addresses_data.dart';
import '../addresses/location_controller.dart';
import '../auth/application/session_controller.dart';
import '../catalog/catalog_data.dart';
import '../../core/network/json.dart';
import '../booking/active_bookings.dart';
import '../notifications/notifications_data.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with WidgetsBindingObserver {
  Timer? _bannerRefresh;
  bool _markedUsable = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startBannerRefresh();
    Future.microtask(() async {
      if (!mounted) return;
      final c = ref.read(serviceLocationProvider.notifier);
      await c.restore();
      if (mounted && ref.read(serviceLocationProvider).location == null) {
        await c.detect();
      }
    });
  }

  void _startBannerRefresh() {
    _bannerRefresh?.cancel();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _bannerRefresh = Timer.periodic(const Duration(minutes: 3), (_) {
      if (mounted && !ref.read(bannersProvider).isLoading) {
        ref.invalidate(bannersProvider);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startBannerRefresh();
      if (!ref.read(bannersProvider).isLoading) ref.invalidate(bannersProvider);
    } else {
      _bannerRefresh?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bannerRefresh?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(categoriesProvider);
    ref.invalidate(bannersProvider);
    final timing = developer.TimelineTask()..start('Dialoo Home refresh');
    try {
      await Future.wait([
        ref.read(categoriesProvider.future).catchError((_) => <Category>[]),
        ref.read(bannersProvider.future).catchError((_) => <PromoBanner>[]),
      ]);
    } finally {
      timing.finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(serviceLocationProvider);
    final cats = ref.watch(categoriesProvider);
    final banners = ref.watch(bannersProvider);
    final api = ref.watch(apiClientProvider);
    final unread = ref.watch(unreadBadgeProvider);
    final l = loc.location;
    if (!_markedUsable && !cats.isLoading && !banners.isLoading) {
      _markedUsable = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) developer.Timeline.instantSync('Dialoo Home content ready');
      });
    }

    return Scaffold(
      body: Column(children: [
        ServerWakeBanner(listenable: api.wake),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(slivers: [
              SliverAppBar(
                pinned: true,
                backgroundColor: Colors.white,
                toolbarHeight: 74 + MediaQuery.textScalerOf(context).scale(16),
                titleSpacing: 16,
                title: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _locationSheet(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Image.asset('assets/images/dialoo-logo-wide.webp',
                              height: 27, fit: BoxFit.contain),
                          const SizedBox(height: 8),
                          Row(children: [
                            const Icon(Icons.location_on_rounded,
                                color: Brand.blue),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(children: [
                                      Flexible(
                                        child: Text(
                                          loc.busy && l == null
                                              ? context.tr('loading')
                                              : (l?.title ??
                                                  context
                                                      .tr('home.setLocation')),
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                      const Icon(
                                          Icons.keyboard_arrow_down_rounded),
                                    ]),
                                    if (l?.address != null)
                                      Text(l!.address!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 11.5,
                                              color: Brand.muted)),
                                  ]),
                            ),
                          ]),
                        ]),
                  ),
                ),
                actions: [
                  IconButton(
                    onPressed: () => context.go('/c/alerts'),
                    icon: Badge(
                        isLabelVisible: unread > 0,
                        label: Text('$unread'),
                        child: const Icon(Icons.notifications_none_rounded)),
                  ),
                ],
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: GestureDetector(
                    onTap: () => context.push('/c/search'),
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Brand.line, width: 1.5)),
                      child: Row(children: [
                        const Icon(Icons.search, color: Brand.muted),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text(context.tr('home.search'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Brand.muted)))
                      ]),
                    ),
                  ),
                ),
              ),
              if (l != null && l.serviceable == false)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: Brand.orangeSoft,
                        borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      const Icon(Icons.info_outline, color: Brand.orange),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(context.tr('home.noServiceArea'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600))),
                    ]),
                  ),
                ),
              if (loc.failure != null)
                SliverToBoxAdapter(
                    child: _PermissionBanner(
                        failure: loc.failure!,
                        onRetry: () => ref
                            .read(serviceLocationProvider.notifier)
                            .detect())),
              SliverToBoxAdapter(
                child: banners.maybeWhen(
                  data: (b) => b.isEmpty
                      ? const SizedBox.shrink()
                      : _BannerCarousel(banners: b),
                  orElse: () => const SizedBox.shrink(),
                ),
              ),
              const SliverToBoxAdapter(child: ActiveBookingSection()),
              SliverToBoxAdapter(
                  child: SectionTitle(
                      _homeLabel(
                          context, 'Popular services', 'लोकप्रिय सेवाएँ'),
                      trailing: context.tr('home.seeAll'),
                      onTrailing: () => _showAllServices(
                          context, cats.valueOrNull ?? const <Category>[]))),
              cats.when(
                loading: () => SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: List.generate(8,
                            (_) => const SkeletonBox(height: 96, width: 78))),
                  ),
                ),
                error: (e, _) => SliverToBoxAdapter(
                    child: SizedBox(
                        height: 260,
                        child: ErrorState(
                            error: e,
                            onRetry: () =>
                                ref.invalidate(categoriesProvider)))),
                data: (list) => list.isEmpty
                    ? SliverToBoxAdapter(
                        child:
                            EmptyState(title: context.tr('home.categoryNone')))
                    : SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        sliver: SliverGrid.builder(
                          gridDelegate:
                              SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent:
                                MediaQuery.textScalerOf(context).scale(90),
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 8,
                            mainAxisExtent:
                                76 + MediaQuery.textScalerOf(context).scale(37),
                          ),
                          itemCount: list.length > 7 ? 8 : list.length,
                          itemBuilder: (_, i) => i == 7
                              ? _AllServicesTile(
                                  onTap: () => _showAllServices(context, list))
                              : _CategoryTile(c: _popular(list)[i]),
                        ),
                      ),
              ),
              if (cats.valueOrNull?.isNotEmpty == true)
                SliverToBoxAdapter(
                    child: _CategoryGroups(categories: cats.valueOrNull!)),
              if (l != null) ...[
                SliverToBoxAdapter(
                    child: SectionTitle(context.tr('home.nearby'))),
                SliverToBoxAdapter(child: _NearbyStrip(lat: l.lat, lng: l.lng)),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ]),
          ),
        ),
      ]),
    );
  }

  void _locationSheet(BuildContext context) {
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const _LocationSheet());
  }
}

class _PermissionBanner extends ConsumerWidget {
  const _PermissionBanner({required this.failure, required this.onRetry});
  final LocationFailure failure;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.read(locationServiceProvider);
    final off = failure == LocationFailure.servicesOff;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Brand.blueSoft, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        const Icon(Icons.location_off_outlined, color: Brand.blue),
        const SizedBox(width: 10),
        Expanded(
            child: Text(context.tr(off ? 'loc.disabled' : 'loc.denied'),
                style: const TextStyle(fontSize: 13))),
        TextButton(
          onPressed: () async {
            if (failure == LocationFailure.deniedForever) {
              await svc.openAppSettings();
            } else if (off) {
              await svc.openLocationSettings();
            } else {
              onRetry();
            }
          },
          child: Text(failure == LocationFailure.deniedForever || off
              ? context.tr('loc.openSettings')
              : context.tr('retry')),
        ),
      ]),
    );
  }
}

class _BannerCarousel extends ConsumerStatefulWidget {
  const _BannerCarousel({required this.banners});
  final List<PromoBanner> banners;

  @override
  ConsumerState<_BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends ConsumerState<_BannerCarousel> {
  final _controller = PageController(viewportFraction: .94);
  int _selected = 0;
  Timer? _rotation;

  @override
  void initState() {
    super.initState();
    _rotation = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || widget.banners.length < 2 || !_controller.hasClients ||
          _controller.position.isScrollingNotifier.value ||
          MediaQuery.disableAnimationsOf(context) ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      _controller.animateToPage((_selected + 1) % widget.banners.length,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  Color color(String? css, Color fallback) {
    if (css == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(css)) return fallback;
    return Color(0xFF000000 | int.parse(css.substring(1), radix: 16));
  }

  Future<void> open(PromoBanner banner) async {
    final target = banner.target;
    switch (banner.action) {
      case 'SERVICE':
        if (target != null) {
          context.push(Uri(path: '/c/search/results', queryParameters: {'q': target}).toString());
        }
        return;
      case 'CATEGORY':
        if (target != null) context.push('/c/category/${Uri.encodeComponent(target)}');
        return;
      case 'COUPON':
        if (target != null) await copyCoupon(target);
        return;
      case 'EXTERNAL':
        final uri = Uri.tryParse(target ?? '');
        if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty &&
            uri.userInfo.isEmpty && (!uri.hasPort || uri.port == 443)) {
          try {
            if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
          } catch (_) {}
          if (mounted) showSnack(context, context.tr('err.generic'), error: true);
        }
        return;
      case 'OFFER':
        await showOffers();
        return;
      case 'LEGACY':
        if (banner.couponCode case final String coupon when coupon.isNotEmpty) {
          await copyCoupon(coupon);
        }
        final slug = banner.categorySlug;
        if (mounted && slug != null && slug.isNotEmpty) {
          context.push('/c/category/${Uri.encodeComponent(slug)}');
        }
        return;
    }
  }

  Future<void> copyCoupon(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) showSnack(context, '${context.tr('banner.copied')} $code');
  }

  Future<void> showOffers() async {
    final repo = ref.read(catalogRepositoryProvider);
    final offers = repo.coupons();
    final code = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: FutureBuilder<List<JsonMap>>(
          future: offers,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(20), child: Text(context.tr('err.generic')));
            }
            if (!snapshot.hasData) {
              return const SizedBox(
                height: 120, child: Center(child: CircularProgressIndicator()));
            }
            final coupons = snapshot.data!;
            return ListView(
              shrinkWrap: true,
              children: [
                ListTile(title: Text(context.tr('banner.offers'))),
                if (coupons.isEmpty) ListTile(title: Text(context.tr('banner.noOffers'))),
                for (final coupon in coupons)
                  ListTile(
                    title: Text(toStr(coupon['code']) ?? ''),
                    subtitle: Text(toStr(coupon['description']) ?? ''),
                    trailing: const Icon(Icons.copy_outlined),
                    onTap: () => Navigator.pop(sheet, toStr(coupon['code'])),
                  ),
              ],
            );
          },
        ),
      ),
    );
    if (mounted && code != null && code.isNotEmpty) await copyCoupon(code);
  }

  @override
  void didUpdateWidget(covariant _BannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selected >= widget.banners.length) {
      _selected = widget.banners.length - 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) {
          _controller.jumpToPage(_selected);
        }
      });
    }
  }

  @override
  void dispose() {
    _rotation?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(children: [
        SizedBox(
          height: 36 + scale.scale(125),
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.banners.length,
            onPageChanged: (index) => setState(() => _selected = index),
            itemBuilder: (context, i) {
              final banner = widget.banners[i];
              final hindi = Localizations.localeOf(context).languageCode == 'hi';
              final title = banner.localizedTitle(hindi);
              final subtitle = banner.localizedSubtitle(hindi);
              final label = banner.localizedCta(hindi) ?? banner.couponCode;
              final artwork = banner.imageUrl;
              final foreground = color(banner.textColor, Colors.white);
              final imageOnly = banner.imageOnly && artwork != null;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Material(
                  color: color(banner.background, Brand.blueDark),
                  borderRadius: BorderRadius.circular(22),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(fit: StackFit.expand, children: [
                    if (artwork != null && artwork.startsWith('data:image/'))
                      Image.memory(Uri.parse(artwork).data!.contentAsBytes(),
                        fit: BoxFit.cover, cacheWidth: 900, excludeFromSemantics: true,
                        errorBuilder: (_, __, ___) => Center(child: Text(title)))
                    else if (artwork != null)
                      Image.network(artwork, fit: BoxFit.cover, excludeFromSemantics: true,
                        errorBuilder: (_, __, ___) => Center(child: Text(title,
                          textAlign: TextAlign.center, style: TextStyle(color: foreground))))
                    else if (banner.background == null)
                      Image.asset('assets/images/premium-banner.webp',
                          fit: BoxFit.cover, alignment: Alignment.centerRight,
                          excludeFromSemantics: true),
                    if (!imageOnly && (artwork != null || banner.background == null))
                      const DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                      colors: [
                        Color(0xFF0B2E79),
                        Color(0xF00B2E79),
                        Color(0x000B2E79)
                      ],
                      stops: [0, .44, .86],
                    ))),
                    InkWell(
                      onTap: banner.action == 'NONE' ? null : () => open(banner),
                      child: imageOnly
                          ? Semantics(label: title, child: const SizedBox.expand())
                          : Padding(
                        padding: const EdgeInsets.all(16),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: scale.scale(14) > 20 ? .88 : .63,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                              color: foreground,
                                              height: 1.13)),
                                  if (subtitle?.isNotEmpty == true)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(subtitle!,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(color: foreground)),
                                    ),
                                  if (label != null && label.isNotEmpty)
                                    Container(
                                      margin: const EdgeInsets.only(top: 6),
                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                      decoration: BoxDecoration(
                                        color: color(banner.buttonColor, Colors.transparent),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: foreground, fontWeight: FontWeight.w800)),
                                    ),
                                ]),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
        if (widget.banners.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('${_selected + 1} / ${widget.banners.length}',
                style: Theme.of(context).textTheme.bodySmall),
          ),
      ]),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.c});
  final Category c;
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/c/category/${c.slug}', extra: context.catalog(c.raw, 'name')),
        child: Column(children: [
          LayoutBuilder(
            builder: (_, constraints) => CategoryIcon(
                slug: c.slug,
                emoji: c.icon,
                size: constraints.maxWidth.clamp(0.0, 68.0).toDouble()),
          ),
          const SizedBox(height: 6),
          Text(context.catalog(c.raw, 'name') ?? '',
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.15)),
        ]),
      );
}

/// Nearby available partners: customer sessions use /partners/nearby (distance + ETA, no coordinates);
/// guests fall back to the public /providers list sorted by distance.
class _NearbyStrip extends ConsumerWidget {
  const _NearbyStrip({required this.lat, required this.lng});
  final double lat, lng;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ProviderQuery(
        sort: 'nearest',
        available: true,
        lat: double.parse(lat.toStringAsFixed(3)),
        lng: double.parse(lng.toStringAsFixed(3)));
    final s = ref.watch(providerListProvider(q));
    if (s.items.isEmpty && s.loading) {
      return const SizedBox(
          height: 120, child: Center(child: CircularProgressIndicator()));
    }
    if (s.items.isEmpty && s.error != null) {
      return ErrorState(
          error: s.error!,
          onRetry: ref.read(providerListProvider(q).notifier).refresh);
    }
    if (s.items.isEmpty) {
      return Padding(
          padding: const EdgeInsets.all(16),
          child: Text(context.tr('prov.none'),
              style: Theme.of(context).textTheme.bodySmall));
    }
    return SizedBox(
      height: 100 + MediaQuery.textScalerOf(context).scale(38),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: s.items.length.clamp(0, 10),
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final p = s.items[i];
          return InkWell(
            borderRadius: BorderRadius.circular(Brand.radius),
            onTap: () => context.push('/c/provider/${p.id}'),
            child: Container(
              width: 190,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(Brand.radius),
                  border: Border.all(color: Brand.line)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      CategoryIcon(
                          slug: p.categorySlug, emoji: p.avatarEmoji, size: 48),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(p.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 13)))
                    ]),
                    const Spacer(),
                    Text(context.catalog(p.raw, 'category') ?? '',
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Wrap(spacing: 8, runSpacing: 2, children: [
                      RatingPill(rating: p.rating, count: p.reviewCount),
                      if (p.distanceKm != null)
                        Text('${p.distanceKm} km',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Brand.blue)),
                    ]),
                  ]),
            ),
          );
        },
      ),
    );
  }
}

class _LocationSheet extends ConsumerWidget {
  const _LocationSheet();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final saved = ref.watch(savedAddressesProvider);
    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .75),
        child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              ListTile(
                leading: const Icon(Icons.my_location, color: Brand.blue),
                title: Text(context.tr('loc.current'),
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                onTap: () {
                  Navigator.pop(context);
                  ref.read(serviceLocationProvider.notifier).detect();
                },
              ),
              ListTile(
                leading: const Icon(Icons.map_outlined, color: Brand.blue),
                title: Text(context.tr('loc.map'),
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                onTap: () async {
                  Navigator.pop(context);
                  final r =
                      await context.push<PickedLocation>('/c/address/pick');
                  if (r != null) {
                    await ref
                        .read(serviceLocationProvider.notifier)
                        .pick(r.lat, r.lng, source: 'MAP');
                  }
                },
              ),
              if (session.isAuthed) ...[
                const Divider(),
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(context.tr('loc.saved'),
                        style: Theme.of(context).textTheme.titleMedium)),
                saved.when(
                  loading: () => const Padding(
                      padding: EdgeInsets.all(16),
                      child: LinearProgressIndicator()),
                  error: (e, _) => Text(errorMessage(context, e)),
                  data: (list) => Column(children: [
                    for (final a in list.where((a) => a.latitude != null))
                      ListTile(
                        leading: Icon(a.label == 'HOME'
                            ? Icons.home_outlined
                            : a.label == 'OFFICE'
                                ? Icons.work_outline
                                : Icons.place_outlined),
                        title: Text(a.customLabel ??
                            context.tr('addr.label.${a.label}')),
                        subtitle: Text(a.fullText,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        onTap: () {
                          Navigator.pop(context);
                          ref
                              .read(serviceLocationProvider.notifier)
                              .useSaved(a);
                        },
                      ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        context.push('/c/addresses');
                      },
                      icon: const Icon(Icons.edit_location_alt_outlined),
                      label: Text(context.tr('prof.addresses')),
                    ),
                  ]),
                ),
              ],
            ]),
      ),
    );
  }
}

String _homeLabel(BuildContext c, String en, String hi) =>
    Localizations.localeOf(c).languageCode == 'hi' ? hi : en;
List<Category> _popular(List<Category> list) =>
    [...list.where((c) => c.featured), ...list.where((c) => !c.featured)];
const _groups = <(String, String, List<String>)>[
  (
    'Home repair',
    'घर की मरम्मत',
    [
      'electrician',
      'plumber',
      'carpenter',
      'painter',
      'home-maintenance',
      'mason-labour',
      'tiles-flooring',
      'waterproofing',
      'welder-fabrication',
      'glass-aluminium',
      'locksmith',
      'solar-panel'
    ]
  ),
  (
    'Cleaning & maintenance',
    'सफाई और रखरखाव',
    [
      'house-cleaning',
      'laundry',
      'pest-control',
      'sofa-carpet-cleaning',
      'gardener'
    ]
  ),
  (
    'Automobile',
    'वाहन सेवाएँ',
    [
      'car-repair',
      'bike-repair',
      'car-wash',
      'tyre-shop',
      'driver-on-demand',
      'agri-equipment'
    ]
  ),
  (
    'Beauty & wellness',
    'सौंदर्य और स्वास्थ्य',
    [
      'beauty-parlour',
      'barber',
      'mehndi-artist',
      'yoga-fitness',
      'nurse-elder-care'
    ]
  ),
  (
    'Electronics & appliances',
    'इलेक्ट्रॉनिक्स',
    [
      'ac-appliance-repair',
      'mobile-laptop-repair',
      'computer-networking',
      'cctv-security',
      'ro-water-purifier',
      'inverter-generator'
    ]
  ),
  (
    'Lifestyle & events',
    'जीवनशैली और आयोजन',
    [
      'photographer',
      'event-tent-decor',
      'dj-sound',
      'cook-chef',
      'tailor',
      'interior-designer',
      'music-dance-classes',
      'tutor',
      'pet-care',
      'packers-movers',
      'local-shops'
    ]
  ),
];
const _groupArt = [
  'repair',
  'cleaning',
  'auto',
  'wellness',
  'electronics',
  'lifestyle'
];

void _showAllServices(BuildContext context, List<Category> list, {int? group}) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (context) {
      final remaining =
          list.where((item) => !_groups.any((g) => g.$3.contains(item.slug)));
      final sections = [
        for (var i = 0; i < _groups.length; i++)
          if (group == null || group == i)
            (
              i,
              list.where((item) => _groups[i].$3.contains(item.slug)).toList()
            ),
      ];
      return Scaffold(
        appBar: AppBar(
            title: Text(group == null
                ? _homeLabel(context, 'All services', 'सभी सेवाएँ')
                : _homeLabel(context, _groups[group].$1, _groups[group].$2))),
        body: list.isEmpty
            ? EmptyState(title: context.tr('home.categoryNone'))
            : ListView(padding: const EdgeInsets.all(16), children: [
                for (final (i, items) in sections)
                  if (items.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(Brand.radius),
                      child: Image.asset(
                          'assets/category-covers/${_groupArt[i]}.webp',
                          height: 112,
                          fit: BoxFit.cover,
                          excludeFromSemantics: true),
                    ),
                    const SizedBox(height: 10),
                    Text(_homeLabel(context, _groups[i].$1, _groups[i].$2),
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    for (final item in items) _ServiceListTile(item: item),
                    const SizedBox(height: 20),
                  ],
                if (group == null)
                  for (final item in remaining) _ServiceListTile(item: item),
              ]),
      );
    },
  ));
}

class _ServiceListTile extends StatelessWidget {
  const _ServiceListTile({required this.item});
  final Category item;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Card(
            child: ListTile(
          leading: CategoryIcon(slug: item.slug, emoji: item.icon, size: 44),
          title: Text(context.catalog(item.raw, 'name') ?? ''),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () =>
              context.push('/c/category/${item.slug}', extra: context.catalog(item.raw, 'name')),
        )),
      );
}

class _AllServicesTile extends StatelessWidget {
  const _AllServicesTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
                color: Brand.blueSoft, borderRadius: BorderRadius.circular(18)),
            child: const Icon(Icons.grid_view_rounded,
                color: Brand.blue, size: 30),
          ),
          const SizedBox(height: 6),
          Text(_homeLabel(context, 'All services', 'सभी सेवाएँ'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      );
}

class _CategoryGroups extends StatelessWidget {
  const _CategoryGroups({required this.categories});
  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final groups = [
      for (var i = 0; i < _groups.length; i++)
        if (categories.any((category) => _groups[i].$3.contains(category.slug)))
          i,
    ];
    if (groups.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionTitle(_homeLabel(context, 'Service categories', 'सेवा श्रेणियाँ')),
      SizedBox(
        height: 104 + MediaQuery.textScalerOf(context).scale(52),
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: groups.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final i = groups[index];
            final g = _groups[i];
            return SizedBox(
              width: 166,
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _showAllServices(context, categories, group: i),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Image.asset(
                            'assets/category-covers/${_groupArt[i]}.webp',
                            height: 94,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true),
                        Expanded(
                            child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(children: [
                            Expanded(
                                child: Text(_homeLabel(context, g.$1, g.$2),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800))),
                            const Icon(Icons.chevron_right_rounded,
                                color: Brand.blue),
                          ]),
                        )),
                      ]),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }
}
