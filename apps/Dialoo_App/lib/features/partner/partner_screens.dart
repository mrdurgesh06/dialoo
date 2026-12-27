import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/application/session_controller.dart';

import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../booking/additional_work.dart';
import '../booking/inspection_quotations.dart';
import '../booking/booking_complaints.dart';
import '../../app/theme/app_theme.dart';
import '../../core/localization/catalog_text.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/detail_parts.dart';
import '../addresses/location_controller.dart';
import '../booking/booking_data.dart';
import '../booking/booking_photo_gallery.dart';
import '../booking/booking_screens.dart' show fmtDate, callNumber, BookingStatusSteps;
import '../catalog/catalog_data.dart';
import '../notifications/notifications_data.dart';
import '../tracking/tracking_controllers.dart';
import '../tracking/tracking_data.dart';
import '../tracking/tracking_screen.dart' show LiveTrackMap;
import 'partner_data.dart';
import 'service_pricing_screen.dart';
import 'partner_avatar.dart';

/// Entry after login for a PROVIDER session: no profile -> apply; PENDING/REJECTED -> status; APPROVED -> dashboard.
class PartnerGate extends ConsumerWidget {
  const PartnerGate({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(partnerProfileProvider);
    return p.when(
      loading: () => const Scaffold(body: SkeletonList()),
      error: (e, _) => Scaffold(
        body: ErrorState(
          error: e,
          onRetry: () => ref.invalidate(partnerProfileProvider),
        ),
      ),
      data: (prof) {
        if (prof == null) return const PartnerApplyScreen();
        if (!prof.approved) return _PartnerPending(profile: prof);
        return child;
      },
    );
  }
}

class _PartnerPending extends ConsumerWidget {
  const _PartnerPending({required this.profile});
  final PartnerProfile profile;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rejected =
        profile.status == 'REJECTED' || profile.status == 'SUSPENDED';
    return Scaffold(
      appBar: AppBar(
        title: Text(profile.businessName),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).logout(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(partnerProfileProvider),
        child: ListView(
          children: [
            SizedBox(
              height: 480,
              child: EmptyState(
                icon: rejected ? Icons.block : Icons.hourglass_top_rounded,
                title: context.tr(
                  rejected ? 'p.rejected.title' : 'p.pending.title',
                ),
                subtitle: rejected
                    ? profile.status
                    : context.tr('p.pending.sub'),
                action: FilledButton.tonal(
                  onPressed: () => ref.invalidate(partnerProfileProvider),
                  child: Text(context.tr('retry')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PartnerApplyScreen extends ConsumerStatefulWidget {
  const PartnerApplyScreen({super.key});
  @override
  ConsumerState<PartnerApplyScreen> createState() => _PartnerApplyScreenState();
}

class _PartnerApplyScreenState extends ConsumerState<PartnerApplyScreen> {
  final _form = GlobalKey<FormState>();
  final _biz = TextEditingController();
  final _desc = TextEditingController();
  final _addr = TextEditingController();
  final _city = TextEditingController();
  final _price = TextEditingController();
  final _exp = TextEditingController(text: '0');
  int? _cat;
  final Set<int> _services = {};
  bool _emergency = false, _busy = false;
  double? _lat, _lng;

  @override
  void dispose() {
    for (final c in [_biz, _desc, _addr, _city, _price, _exp]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _useLocation() async {
    final r = await ref.read(locationServiceProvider).current();
    if (!r.ok) {
      if (mounted) showSnack(context, context.tr('loc.denied'), error: true);
      return;
    }
    _lat = r.position!.latitude;
    _lng = r.position!.longitude;
    try {
      final g = await ref.read(geoRepositoryProvider).reverse(_lat!, _lng!);
      if (g.address != null && _addr.text.isEmpty) _addr.text = g.address!;
      if (g.city != null && _city.text.isEmpty) _city.text = g.city!;
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_cat == null) {
      showSnack(context, context.tr('p.apply.category'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(partnerRepositoryProvider)
          .apply(
            PartnerApplication(
              businessName: _biz.text,
              categoryId: _cat!,
              description: _desc.text,
              address: _addr.text,
              city: _city.text,
              priceFrom: num.parse(_price.text),
              yearsExperience: int.parse(_exp.text),
              serviceIds: _services.toList(),
              emergency: _emergency,
              latitude: _lat,
              longitude: _lng,
            ),
          );
      ref.invalidate(partnerProfileProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = ref.watch(categoriesProvider);
    final svc = _cat == null
        ? null
        : cats.valueOrNull?.where((c) => c.id == _cat).firstOrNull;
    final services = svc == null
        ? const AsyncValue<List<ServiceItem>>.data([])
        : ref.watch(serviceListProvider(svc.slug));
    String? req(String? v) =>
        (v == null || v.trim().isEmpty) ? context.tr('v.required') : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('p.apply.title')),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).logout(),
          ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            TextFormField(
              controller: _biz,
              decoration: InputDecoration(
                labelText: context.tr('p.apply.business'),
              ),
              validator: req,
              maxLength: 160,
            ),
            const SizedBox(height: 8),
            cats.when(
              loading: () => const SkeletonBox(height: 52),
              error: (e, _) => ErrorState(
                error: e,
                onRetry: () => ref.invalidate(categoriesProvider),
              ),
              data: (list) => DropdownButtonFormField<int>(
                initialValue: _cat,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.tr('p.apply.category'),
                ),
                items: [
                  for (final c in list)
                    DropdownMenuItem(value: c.id, child: Text(context.catalog(c.raw, 'name') ?? '')),
                ],
                onChanged: (v) => setState(() {
                  _cat = v;
                  _services.clear();
                }),
              ),
            ),
            services.maybeWhen(
              data: (list) => Wrap(
                spacing: 8,
                children: [
                  for (final s in list)
                    FilterChip(
                      label: Text(context.catalog(s.raw, 'name') ?? ''),
                      selected: _services.contains(s.id),
                      onSelected: (v) => setState(
                        () => v ? _services.add(s.id) : _services.remove(s.id),
                      ),
                    ),
                ],
              ),
              orElse: () => const SizedBox.shrink(),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _desc,
              maxLines: 3,
              maxLength: 1000,
              decoration: InputDecoration(
                labelText: context.tr('p.apply.desc'),
              ),
            ),
            TextFormField(
              controller: _addr,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: context.tr('p.apply.address'),
              ),
              validator: req,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _city,
              decoration: InputDecoration(
                labelText: context.tr('p.apply.city'),
              ),
              validator: req,
            ),
            TextButton.icon(
              onPressed: _useLocation,
              icon: Icon(
                _lat == null ? Icons.my_location : Icons.check_circle,
                color: _lat == null ? null : Brand.green,
              ),
              label: Text(context.tr('p.apply.useLocation')),
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _price,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: context.tr('p.apply.price'),
                    ),
                    validator: (v) => (num.tryParse(v ?? '') ?? -1) < 0
                        ? context.tr('v.required')
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _exp,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: context.tr('p.apply.exp'),
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return (n == null || n < 0 || n > 70)
                          ? context.tr('v.required')
                          : null;
                    },
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _emergency,
              onChanged: (v) => setState(() => _emergency = v),
              title: Text(context.tr('p.apply.emergency')),
            ),
            const SizedBox(height: 8),
            BusyButton(
              label: context.tr('p.apply.submit'),
              busy: _busy,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class PartnerDashboardScreen extends ConsumerStatefulWidget {
  const PartnerDashboardScreen({super.key});
  @override
  ConsumerState<PartnerDashboardScreen> createState() =>
      _PartnerDashboardScreenState();
}

class _PartnerDashboardScreenState extends ConsumerState<PartnerDashboardScreen>
    with WidgetsBindingObserver {
  Timer? _presence;
  Timer? _refresh;
  bool _toggling = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startRefresh();
    _syncPresence();
  }

  void _refreshDashboard() {
    if (!mounted) return;
    if (!ref.read(partnerSummaryProvider).isLoading) {
      ref.invalidate(partnerSummaryProvider);
    }
    if (!ref.read(partnerBookingsProvider).isLoading) {
      ref.invalidate(partnerBookingsProvider);
    }
  }

  void _startRefresh() {
    _refresh?.cancel();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _refresh = Timer.periodic(const Duration(seconds: 30), (_) => _refreshDashboard());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _presence?.cancel();
    _refresh?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _startRefresh();
      _refreshDashboard();
      _syncPresence();
    } else {
      _refresh?.cancel();
      _presence?.cancel(); // foreground-only presence
    }
  }

  /// While online (and not on an active journey - the journey sharer covers that), send a low-frequency position for discovery.
  void _syncPresence() {
    _presence?.cancel();
    final prof = ref.read(partnerProfileProvider).valueOrNull;
    if (prof == null || !prof.availableNow) return;
    Future<void> tick() async {
      if (ref.read(partnerSharerProvider).active) return;
      final r = await ref.read(locationServiceProvider).current(precise: false);
      if (!mounted || !r.ok ||
          ref.read(partnerProfileProvider).valueOrNull?.availableNow != true ||
          ref.read(partnerSharerProvider).active) {
        return;
      }
      try {
        await ref
            .read(trackingRepositoryProvider)
            .presence(
              r.position!.latitude,
              r.position!.longitude,
              r.position!.accuracy,
            );
      } catch (_) {}
    }

    tick();
    _presence = Timer.periodic(const Duration(seconds: 45), (_) => tick());
  }

  Future<void> _toggle(bool on) async {
    if (_toggling) return;
    setState(() => _toggling = true);
    try {
      await ref.read(partnerRepositoryProvider).setAvailable(on);
      if (!mounted) return;
      ref.invalidate(partnerProfileProvider);
      await ref.read(partnerProfileProvider.future);
      if (mounted) _syncPresence();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prof = ref.watch(partnerProfileProvider).valueOrNull;
    final sum = ref.watch(partnerSummaryProvider);
    final jobs = ref.watch(partnerBookingsProvider);
    final unread = ref.watch(unreadBadgeProvider);
    final api = ref.watch(apiClientProvider);
    final online = prof?.availableNow ?? false;
    final userId = ref.watch(
      sessionProvider.select((session) => session.user?.id),
    );
    final avatar = userId == null
        ? 0
        : ref.watch(partnerAvatarProvider(userId));
    return Scaffold(
      body: Column(
        children: [
          ServerWakeBanner(listenable: api.wake),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(partnerSummaryProvider);
                ref.invalidate(partnerBookingsProvider);
                ref.invalidate(partnerProfileProvider);
              },
              child: CustomScrollView(
                slivers: [
                  SliverAppBar(
                    pinned: true,
                    title: Row(
                      children: [
                        Image.asset(
                          'assets/images/dialoo-logo-wide.webp',
                          width: 82,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            context.tr('p.dash'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      IconButton(
                        tooltip: context.tr('nav.alerts'),
                        onPressed: () => context.go('/p/alerts'),
                        icon: Badge(
                          isLabelVisible: unread > 0,
                          label: Text('$unread'),
                          child: const Icon(Icons.notifications_none_rounded),
                        ),
                      ),
                    ],
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverToBoxAdapter(
                      child: Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading: SharedPartnerImage(
                                url: prof?.raw['photo_url']?.toString(),
                                size: 48,
                                fallback: PartnerAvatar(index: avatar, size: 48),
                              ),
                              title: Text(
                                prof?.businessName ?? context.tr('p.dash'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              subtitle: prof == null
                                  ? null
                                  : Text([
                                      if (context.catalog(prof.raw, 'category') case final category?) category,
                                      if (prof.approved) context.tr('p.approved'),
                                    ].join(' · ')),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => context.go('/p/profile'),
                            ),
                            if (prof?.approved == true)
                              ListTile(
                                dense: true,
                                leading: const Icon(Icons.price_change_outlined),
                                title: Text(context.tr('p.servicePricing')),
                                trailing: const Icon(Icons.chevron_right_rounded),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(builder: (context) =>
                                    ServicePricingScreen(hindi: Localizations.localeOf(context).languageCode == 'hi')),
                                ),
                              ),
                            const Divider(height: 1),
                            SwitchListTile(
                              value: online,
                              onChanged: _toggling || prof == null
                                  ? null
                                  : _toggle,
                              title: Text(
                                context.tr(online ? 'p.online' : 'p.offline'),
                              ),
                              subtitle: Text(
                                context.tr(
                                  online ? 'p.onlineHint' : 'p.goOnline',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: sum.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: SkeletonBox(height: 160),
                      ),
                      error: (e, _) => ErrorState(
                        error: e,
                        onRetry: () => ref.invalidate(partnerSummaryProvider),
                      ),
                      data: (summary) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Card(child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(context.tr('p.serviceEarnings'), style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 6),
                            Wrap(spacing: 20, runSpacing: 6, children: [
                              if (summary.recordedServicePayments != null)
                                _SummaryValue('p.recordedPayments', rupees(summary.recordedServicePayments)),
                              _SummaryValue('p.unpaid', rupees(summary.unpaid)),
                              _SummaryValue('p.billedToday', rupees(summary.today)),
                            ]),
                            const Divider(),
                            Wrap(spacing: 20, runSpacing: 6, children: [
                              _SummaryValue('p.newRequests', '${summary.newRequests}'),
                              _SummaryValue('p.activeJobs', '${summary.activeJobs}'),
                              if (summary.pendingQuotations != null) _SummaryValue('p.pendingQuotes', '${summary.pendingQuotations}'),
                              if (summary.pendingAdjustments != null) _SummaryValue('p.pendingWork', '${summary.pendingAdjustments}'),
                            ]),
                          ]),
                        )),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => context.go('/p/jobs'),
                            icon: const Icon(Icons.work_outline),
                            label: Text(context.tr('p.openJobs')),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.go('/p/alerts'),
                            icon: const Icon(Icons.notifications_outlined),
                            label: Text(context.tr('nav.alerts')),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SectionTitle(
                      context.tr('p.openJobs'),
                      trailing: context.tr('home.seeAll'),
                      onTrailing: () => context.go('/p/jobs'),
                    ),
                  ),
                  jobs.when(
                    loading: () => const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: SkeletonBox(height: 90),
                      ),
                    ),
                    error: (e, _) => SliverToBoxAdapter(
                      child: SizedBox(
                        height: 200,
                        child: ErrorState(
                          error: e,
                          onRetry: () =>
                              ref.invalidate(partnerBookingsProvider),
                        ),
                      ),
                    ),
                    data: (list) {
                      final open = list
                          .where((b) => !b.isTerminal)
                          .take(5)
                          .toList();
                      return open.isEmpty
                          ? SliverToBoxAdapter(
                              child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.inbox_outlined, size: 36, color: Brand.blue),
                          const SizedBox(height: 12),
                          Text(context.tr('p.noJobs'), textAlign: TextAlign.center),
                        ]),
                      ),
                            )
                          : SliverList.separated(
                              itemCount: open.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, i) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: JobTile(b: open[i]),
                              ),
                            );
                    },
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: Theme.of(context).textTheme.titleMedium),
      Text(context.tr(label), style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class JobTile extends StatelessWidget {
  const JobTile({super.key, required this.b});
  final Booking b;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(Brand.radius),
    onTap: () => context.push('/p/job/${b.id}'),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Brand.radius),
        border: Border.all(color: Brand.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${b.customerName ?? ''} · ${context.catalog(b.raw, 'service_name') ?? context.catalog(b.raw, 'category') ?? ''}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          StatusChip(b.status),
          const SizedBox(height: 6),
          Text(
            b.serviceAddress,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              Text(
                b.code,
                style: const TextStyle(fontSize: 12, color: Brand.muted),
              ),
              if (b.urgency == 'URGENT')
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.bolt, color: Brand.red, size: 18),
                ),
              Text(
                rupees(b.total),
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class PartnerJobsScreen extends ConsumerWidget {
  const PartnerJobsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(partnerBookingsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.jobs'))),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(partnerBookingsProvider),
        ),
        data: (list) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(partnerBookingsProvider);
            await ref
                .read(partnerBookingsProvider.future)
                .catchError((_) => <Booking>[]);
          },
          child: list.isEmpty
              ? ListView(
                  children: [
                    SizedBox(
                      height: 420,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.inbox_outlined, size: 36, color: Brand.blue),
                          const SizedBox(height: 12),
                          Text(context.tr('p.noJobs'), textAlign: TextAlign.center),
                        ]),
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => JobTile(b: list[i]),
                ),
        ),
      ),
    );
  }
}

/// Partner job screen: accept/reject -> on the way (starts live location) -> arrived -> start (customer's 4-digit code) -> complete -> payment received.
class PartnerJobDetailScreen extends ConsumerStatefulWidget {
  const PartnerJobDetailScreen({super.key, required this.id});
  final int id;
  @override
  ConsumerState<PartnerJobDetailScreen> createState() =>
      _PartnerJobDetailScreenState();
}

class _PartnerJobDetailScreenState
    extends ConsumerState<PartnerJobDetailScreen> {
  bool _busy = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_busy) return;
      final b = ref.read(bookingDetailProvider(widget.id)).valueOrNull;
      if (b != null && !b.isTerminal) {
        ref.invalidate(bookingDetailProvider(widget.id));
      }
    });
    // Resume sharing if the partner re-opens a job that is already ON_THE_WAY (e.g. after the app was killed).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final b = await ref
          .read(bookingDetailProvider(widget.id).future)
          .catchError((_) => const Booking({}));
      if (mounted && b.status == 'ON_THE_WAY') {
        ref.read(partnerSharerProvider.notifier).start(b.id);
      }
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() f) async {
    if (!mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) {
        if (e is ApiException && e.message.startsWith('Wrong start code.')) {
          showSnack(context, context.tr('p.wrongStartCode'), error: true);
        } else if (e is ApiException && e.message.startsWith('Add a before-work photo')) {
          showSnack(context, context.tr('photo.beforeRequired'), error: true);
        } else if (e is ApiException && e.message.startsWith('Add an after-work photo')) {
          showSnack(context, context.tr('photo.afterRequired'), error: true);
        } else {
          showError(context, e);
        }
      }
    } finally {
      if (mounted) {
        ref.invalidate(bookingDetailProvider(widget.id));
        ref.invalidate(partnerBookingsProvider);
        ref.invalidate(partnerSummaryProvider);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _transition(Booking b, String to) => _run(() async {
    final repo = ref.read(bookingRepositoryProvider);
    String? code;
    String? reason;
    if (to == 'IN_PROGRESS') {
      code = await _ask(
        context.tr('p.startCode'),
        number: true,
        maxLen: 4,
        validator: Validators.startCode,
      );
      if (code == null) return;
    }
    if (to == 'COMPLETED') {
      if (!mounted) return;
      if (!await confirmDialog(
        context,
        title: context.tr('p.complete'),
        body: rupees(b.total),
      )) return;
    }
    if (to == 'REJECTED') {
      if (!mounted) return;
      if (!await confirmDialog(
        context,
        title: context.tr('p.reject'),
        danger: true,
      )) {
        return;
      }
      reason = 'Rejected by partner';
    }
    if (!mounted) return;
    try {
      await repo.setStatus(
        b.id,
        to,
        startCode: code,
        reason: reason,
      );
    } on ApiException catch (error) {
      if (!error.isConnectivityRelated) rethrow;
      // A reply can time out after the server commits. Read the booking
      // before showing failure, without sending a second status update.
      final latest = await repo.detail(b.id).then<Booking?>(
        (booking) => booking,
        onError: (Object _) => null,
      );
      if (latest?.status != to) rethrow;
    }
    if (!mounted) return;
    final sharer = ref.read(partnerSharerProvider.notifier);
    if (to == 'ON_THE_WAY') await sharer.start(b.id);
    if (to == 'IN_PROGRESS' || to == 'COMPLETED' || to == 'REJECTED') {
      await sharer.stop();
    }
  });

  Future<String?> _ask(
    String label, {
    bool number = false,
    bool decimal = false,
    int? maxLen,
    bool optional = false,
    String? Function(String?)? validator,
  }) async {
    final key = GlobalKey<FormState>();
    var input = '';
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(label),
        content: Form(
          key: key,
          child: TextFormField(
            onChanged: (value) => input = value,
            autofocus: true,
            keyboardType: number
                ? TextInputType.numberWithOptions(decimal: decimal)
                : TextInputType.text,
            maxLength: maxLen,
            validator: (v) {
              if (optional && (v == null || v.trim().isEmpty)) return null;
              final k = validator?.call(v);
              return k == null ? null : ctx.tr(k);
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.tr('cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(ctx, input.trim());
              }
            },
            child: Text(ctx.tr('confirm')),
          ),
        ],
      ),
    );
  }

  Future<void> _arrive(Booking b) => _run(() async {
    final repo = ref.read(trackingRepositoryProvider);
    try {
      await repo.arrive(b.id);
    } catch (e) {
      // Geofence refused (too far / poor GPS). Offer the explicit manual confirmation, which the server records as ARRIVED_MANUAL.
      if (!mounted) return;
      if (await confirmDialog(
        context,
        title: context.tr('p.arrived'),
        body: errorMessage(context, e),
      )) {
        await repo.arrive(b.id, manual: true);
      } else {
        rethrow;
      }
    }
    if (mounted) await ref.read(partnerSharerProvider.notifier).stop();
  });


  void _openNavigation(Booking b) => Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => _PartnerNavigationScreen(
      bookingId: b.id,
      destination: LatLng(b.latitude!, b.longitude!),
      address: b.serviceAddress,
      phone: b.contactPhone,
    ),
  ));

  void _showTimeline(Booking b) {
    final timeline = b.timeline;
    showTimelineSheet(context, [
      for (final t in timeline)
        (
          title: context.tr('st.${t['to_status']}'),
          subtitle: '${fmtDate(toUtc(t['created_at']), context)}${t['reason'] != null ? ' · ${t['reason']}' : ''}',
          current: identical(t, timeline.last) && b.status != 'COMPLETED',
        ),
    ]);
  }

  Future<void> _markPaid(Booking b) => _run(() async {
    final repo = ref.read(bookingRepositoryProvider);
    try {
      final method = await showDialog<String>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: Text(dialog.tr('work.paymentMethod')),
          children: [
            for (final option in ['CASH', 'UPI', 'BANK_TRANSFER', 'OTHER'])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, option),
                child: Text(dialog.tr('work.payment.$option')),
              ),
          ],
        ),
      );
      if (method == null || !mounted) return;
      await repo.markPaid(b.id, method: method);
    } on ApiException catch (error) {
      if (!error.isConnectivityRelated) rethrow;
      final latest = await repo.detail(b.id).then<Booking?>(
        (booking) => booking,
        onError: (Object _) => null,
      );
      if (latest?.paid != true) rethrow;
    }
  });

  /// Compact job detail: customer card with stepper and Call / Chat, live map + sharing state while on the way,
  /// address and total, then one grouped list (work photos, bill, timeline, complaints).
  Widget _jobList(BuildContext context, Booking b, SharerState share, bool arrived, bool inspectionPending) {
    final service = context.catalog(b.raw, 'service_name') ?? context.catalog(b.raw, 'category') ?? '';
    final (_, statusColor) = StatusChip.colors(b.status);
    final canCall = b.contactPhone != null;
    final canChat = BookingRules.chatOpen(b.status);
    final hasLocation = b.latitude != null && b.longitude != null;
    final photoStage = switch (b.status) {
      'ACCEPTED' || 'ON_THE_WAY' => 'BEFORE',
      'IN_PROGRESS' => 'AFTER',
      _ => null,
    };
    const gap = SizedBox(height: 10);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
      children: [
        DetailCard(
          child: Column(children: [
            Row(children: [
              const CircleAvatar(
                radius: 24,
                backgroundColor: Brand.blueSoft,
                child: Icon(Icons.person_outline, color: Brand.blue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.customerName ?? b.contactName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Brand.ink)),
                  Text('${service.isEmpty ? '' : '$service · '}${b.code}', maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 3),
                  StatusDotLabel(
                    label: arrived ? context.tr('trk.arrivedShort') : context.tr('st.${b.status}'),
                    color: arrived ? Brand.green : statusColor,
                  ),
                ]),
              ),
              if (canCall) ...[
                const SizedBox(width: 6),
                RoundIconAction(icon: Icons.call_outlined, tooltip: context.tr('bk.call'), onPressed: () => callNumber(context, b.contactPhone)),
              ],
              if (canChat) ...[
                const SizedBox(width: 8),
                RoundIconAction(icon: Icons.chat_bubble_outline, tooltip: context.tr('bk.chat'), onPressed: () => context.push('/p/job/${b.id}/chat')),
              ],
            ]),
            if (BookingStatusSteps.stages.contains(b.status)) ...[
              const SizedBox(height: 12),
              BookingStatusSteps(status: b.status, arrived: arrived,
                  inspectionOnly: (toInt(b.raw['inspection_only_completed']) ?? 0) > 0),
            ],
          ]),
        ),
        if (b.status == 'ON_THE_WAY') ...[
          gap,
          if (hasLocation) ...[
            _PartnerMapCard(bookingId: b.id, onExpand: () => _openNavigation(b)),
            const SizedBox(height: 8),
          ],
          _ShareCard(
            state: share,
            onRetry: () => ref.read(partnerSharerProvider.notifier).start(b.id),
          ),
          if (hasLocation) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _openNavigation(b),
              icon: const Icon(Icons.navigation_outlined, size: 19),
              label: Text(context.tr('trk.navigate')),
            ),
          ],
        ],
        gap,
        DetailCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _JobInfoRow(icon: Icons.location_on_outlined, text: b.serviceAddress),
            if (b.scheduledAt != null) _JobInfoRow(icon: Icons.event_outlined, text: fmtDate(b.scheduledAt, context)),
            if (b.partnerInstructions != null) _JobInfoRow(icon: Icons.sticky_note_2_outlined, text: b.partnerInstructions!),
            if (b.description != null) _JobInfoRow(icon: Icons.notes_rounded, text: b.description!),
            const Divider(height: 18),
            Row(children: [
              const Icon(Icons.receipt_long_outlined, size: 20, color: Brand.blue),
              const SizedBox(width: 10),
              Expanded(child: Text(context.tr('co.total'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
              const SizedBox(width: 8),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(rupees(b.finalAmount ?? b.total), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Brand.ink)),
                ),
              ),
            ]),
          ]),
        ),
        gap,
        ActionGroup(children: [
          if ((!inspectionPending || !arrived) && b.raw['snapshot_pricing_type'] == 'INSPECTION_QUOTE')
            InspectionQuotationsButton(booking: b, partner: true, tile: true),
          if (!b.isTerminal || b.status == 'COMPLETED')
            BookingPhotoGallery(key: ValueKey(b.id), bookingId: b.id, workStage: photoStage, compact: true),
          AdditionalWorkButton(booking: b, partner: true, tile: true),
          if (b.timeline.isNotEmpty) ActionTile(icon: Icons.history_rounded, label: context.tr('bk.timeline'), onTap: () => _showTimeline(b)),
          BookingComplaintsButton(bookingId: b.id, tile: true),
        ]),
        if (b.status == 'REQUESTED') ...[
          const SizedBox(height: 14),
          Center(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Brand.red,
                minimumSize: const Size(200, 44),
                side: const BorderSide(color: Color(0xFFF3B4B4), width: 1.2),
              ),
              onPressed: _busy ? null : () => _transition(b, 'REJECTED'),
              child: Text(context.tr('p.reject')),
            ),
          ),
        ],
        if (b.status == 'COMPLETED' && !b.paid) ...[
          const SizedBox(height: 14),
          BusyButton(
            label: context.tr('p.paymentReceived'),
            icon: Icons.payments_outlined,
            busy: _busy,
            onPressed: () => _markPaid(b),
          ),
        ],
      ],
    );
  }
  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bookingDetailProvider(widget.id));
    final share = ref.watch(partnerSharerProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(async.valueOrNull?.code ?? context.tr('bk.code')),
      ),
      // Keep the last loaded job (and its sharing card) on screen when a background refresh fails.
      body: async.when(
        skipError: async.hasValue,
        loading: () => const SkeletonList(count: 4, itemHeight: 110),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(bookingDetailProvider(widget.id)),
        ),
        data: (b) {
          final actions = BookingRules.partnerActions(b.status).where((action) =>
            action != 'IN_PROGRESS' || b.raw['snapshot_pricing_type'] != 'INSPECTION_QUOTE' ||
            (toInt(b.raw['inspection_repair_approved']) ?? 0) > 0);
          final arrived = b.status == 'ON_THE_WAY' && ref.watch(trackingFeedProvider(b.id)).arrived;
          final inspectionPending = b.status == 'ON_THE_WAY' && b.raw['snapshot_pricing_type'] == 'INSPECTION_QUOTE'
              && (toInt(b.raw['inspection_repair_approved']) ?? 0) == 0;
          final primary = actions.where((action) => action != 'REJECTED').firstOrNull;
          final Widget? sticky = b.status == 'ON_THE_WAY' && !arrived
              ? BusyButton(label: context.tr('p.arrived'), busy: _busy, onPressed: () => _arrive(b))
              : inspectionPending
                  ? InspectionQuotationsButton(booking: b, partner: true, primary: true)
                  : primary == null ? null : BusyButton(
                      label: context.tr(switch (primary) {
                        'ACCEPTED' => 'p.accept',
                        'ON_THE_WAY' => 'p.onTheWay',
                        'IN_PROGRESS' => 'p.start',
                        _ => 'p.complete',
                      }),
                      busy: _busy,
                      onPressed: () => _transition(b, primary),
                    );
          return Scaffold(
            bottomNavigationBar: sticky == null ? null : SafeArea(
              top: false, minimum: const EdgeInsets.fromLTRB(16, 6, 16, 8), child: sticky,
            ),
            body: _jobList(context, b, share, arrived, inspectionPending),
          );
        },
      ),
    );
  }
}

class _ShareCard extends ConsumerStatefulWidget {
  const _ShareCard({required this.state, required this.onRetry});
  final SharerState state;
  final VoidCallback onRetry;
  @override
  ConsumerState<_ShareCard> createState() => _ShareCardState();
}

class _ShareCardState extends ConsumerState<_ShareCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Re-evaluates "last sent N s ago" and the not-sending warning even when no new fix arrives.
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final cfg = ref.watch(trackingConfigProvider).valueOrNull ?? const TrackingConfig();
    final now = DateTime.now();
    final status = sharingStatus(state, now, cfg);
    final problem = state.problem;
    final good = status == SharingStatus.sharing;
    final waiting = status == SharingStatus.waitingForGps;
    final last = state.lastFixAt;
    final title = switch (status) {
      SharingStatus.problem => problem == 'permission_denied'
          ? context.tr('loc.denied')
          : problem == 'services_off'
              ? context.tr('loc.disabled')
              : context.tr('err.generic'),
      SharingStatus.waitingForGps => context.tr('p.share.waitingGps'),
      SharingStatus.notSending => context.tr('p.share.notSending'),
      _ => context.tr('p.share.title'),
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: good || waiting ? const Color(0xFFE8F8EF) : Brand.orangeSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          waiting
              ? const SizedBox(
                  width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
              : Icon(
                  good ? Icons.my_location : Icons.location_off,
                  color: good ? Brand.green : Brand.orange,
                ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                if (good)
                  Text(
                    context.tr('p.share.sub'),
                    style: const TextStyle(fontSize: 12),
                  ),
                if (last != null && status != SharingStatus.problem)
                  Text(
                    '${context.tr('p.share.lastSent')}: ${_ago(context, now.difference(last).inSeconds)}',
                    style: const TextStyle(fontSize: 11, color: Brand.muted),
                  ),
                if (state.pending > 0)
                  Text(
                    '${state.pending} pending',
                    style: const TextStyle(fontSize: 11, color: Brand.muted),
                  ),
              ],
            ),
          ),
          if (status == SharingStatus.problem || status == SharingStatus.notSending)
            TextButton(
              onPressed: () async {
                if (problem == 'permission_denied') {
                  await Geolocator.openAppSettings();
                }
                widget.onRetry();
              },
              child: Text(context.tr('retry')),
            ),
        ],
      ),
    );
  }

  static String _ago(BuildContext context, int seconds) => seconds < 120
      ? '${math.max(0, seconds)} ${context.tr('trk.secondsAgo')}'
      : '${seconds ~/ 60} ${context.tr('trk.minutesAgo')}';
}

class _JobInfoRow extends StatelessWidget {
  const _JobInfoRow({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 20, color: Brand.blue),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 14, color: Brand.ink))),
    ]),
  );
}

/// Partner's live map: own position (as the server received it), customer pin and route, with the remaining
/// distance / ETA as a pill when the last fix is recent. The expand button opens the navigation screen.
class _PartnerMapCard extends ConsumerWidget {
  const _PartnerMapCard({required this.bookingId, required this.onExpand});
  final int bookingId;
  final VoidCallback onExpand;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(trackingFeedProvider(bookingId));
    final cfg = ref.watch(trackingConfigProvider).valueOrNull ?? const TrackingConfig();
    final showProgress = v.showProgress(DateTime.now(), cfg);
    return Container(
      height: 200,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.line),
      ),
      child: Stack(children: [
        Positioned.fill(
          child: LiveTrackMap(
            destination: v.snap?.destination,
            partner: v.live,
            route: v.route,
            onExpand: onExpand,
            topInset: showProgress ? 44 : 0,
          ),
        ),
        if (showProgress)
          Positioned(
            top: 8,
            right: 8,
            child: MapPill(
              child: Text(
                [
                  formatRemainingDistance(v.remainingMeters!),
                  if (isArrivingNow(v.remainingMeters, cfg)) context.tr('trk.arrivingNow')
                  else if (v.etaMinutes != null) '${v.etaMinutes} ${context.tr('trk.min')}',
                ].join('  •  '),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Localized label for a server code such as ACTIVE or MONTHLY; an unknown code is shown as sent.
String _subscriptionCode(BuildContext context, String prefix, Object? code) {
  final value = toStr(code);
  if (value == null || value.isEmpty) return '—';
  final label = context.tr('$prefix$value');
  return label == '$prefix$value' ? value : label;
}

class PartnerSubscriptionScreen extends ConsumerStatefulWidget {
  const PartnerSubscriptionScreen({super.key});
  @override
  ConsumerState<PartnerSubscriptionScreen> createState() =>
      _PartnerSubscriptionScreenState();
}

class _PartnerSubscriptionScreenState
    extends ConsumerState<PartnerSubscriptionScreen> {
  late Future<List<dynamic>> _f = _load();
  bool _busy = false;
  Future<List<dynamic>> _load() => Future.wait([
    ref.read(partnerRepositoryProvider).subscription(),
    ref.read(partnerRepositoryProvider).plans(),
  ]);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('p.sub.title'))),
    body: FutureBuilder<List<dynamic>>(
      future: _f,
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorState(
            error: snap.error!,
            onRetry: () => setState(() => _f = _load()),
          );
        }
        if (!snap.hasData) {
          return const SkeletonList(count: 3, itemHeight: 120);
        }
        final cur = snap.data![0] as Map<String, dynamic>;
        final plans = snap.data![1] as List<Map<String, dynamic>>;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (cur['plan'] != null)
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.workspace_premium,
                    color: Brand.amber,
                  ),
                  title: Text(context.catalog(cur, 'plan') ?? ''),
                  subtitle: Text(_subscriptionCode(context, 'p.sub.status.', cur['status'])),
                ),
              ),
            SectionTitle(context.tr('p.sub.choose')),
            for (final p in plans)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 16,
                          runSpacing: 6,
                          children: [
                            Text(
                              context.catalog(p, 'name') ?? '',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '${rupees(p['price'])} / ${_subscriptionCode(context, 'p.sub.period.', p['billing_period'])}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        if (p['features'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              context.catalog(p, 'features') ?? '',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        const SizedBox(height: 10),
                        BusyButton(
                          label: context.tr('p.sub.choose'),
                          busy: _busy,
                          onPressed: () async {
                            setState(() => _busy = true);
                            try {
                              final r = await ref
                                  .read(partnerRepositoryProvider)
                                  .choosePlan((p['id'] as num).toInt());
                              if (context.mounted) {
                                showSnack(
                                  context,
                                  // The server's message is English; the outcome is the same whatever it says.
                                  context.tr(r['status'] == 'DISABLED' ? 'p.sub.disabled' : 'p.sub.activated'),
                                );
                                setState(() => _f = _load());
                              }
                            } catch (e) {
                              if (context.mounted) showError(context, e);
                            } finally {
                              if (mounted) setState(() => _busy = false);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _PartnerNavigationScreen extends ConsumerWidget {
  const _PartnerNavigationScreen({
    required this.bookingId,
    required this.destination,
    required this.address,
    required this.phone,
  });

  final int bookingId;
  final LatLng destination;
  final String address;
  final String? phone;

  Future<void> _openMaps(BuildContext context) async {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${destination.latitude},${destination.longitude}',
      'travelmode': 'driving',
      'dir_action': 'navigate',
    });
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Display the same localized message if the OS rejects the launch.
    }
    if (context.mounted) showSnack(context, context.tr('trk.mapsFailed'), error: true);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracking = ref.watch(trackingFeedProvider(bookingId));
    final cfg = ref.watch(trackingConfigProvider).valueOrNull ?? const TrackingConfig();
    final booking = ref.watch(bookingDetailProvider(bookingId)).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('trk.navigate'))),
      body: LayoutBuilder(
        builder: (context, bounds) => Column(
          children: [
            Expanded(
              child: LiveTrackMap(
                destination: tracking.snap?.destination ?? destination,
                partner: tracking.live,
                route: tracking.route,
              ),
            ),
            SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: bounds.maxHeight * .45),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Icon(Icons.location_on_outlined, size: 20, color: Brand.blue),
                        const SizedBox(width: 8),
                        Expanded(child: Text(address, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Brand.ink))),
                      ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(
                          child: tracking.arrived
                              ? StatusDotLabel(label: context.tr('trk.atCustomer'), color: Brand.green)
                              : StatusDotLabel(
                                  label: context.tr(switch (tracking.link) {
                                    SocketLink.connected => 'trk.liveConnection',
                                    SocketLink.connecting => 'trk.connecting',
                                    _ => 'trk.refreshingConnection',
                                  }),
                                  color: tracking.link == SocketLink.connected ? Brand.green : Brand.orange,
                                ),
                        ),
                        if (!tracking.arrived && tracking.showProgress(DateTime.now(), cfg))
                          Flexible(child: Text(
                            [
                              formatRemainingDistance(tracking.remainingMeters!),
                              if (isArrivingNow(tracking.remainingMeters, cfg)) context.tr('trk.arrivingNow')
                              else if (tracking.etaMinutes != null) '${tracking.etaMinutes} ${context.tr('trk.min')}',
                            ].join('  •  '),
                            style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.blue),
                            textAlign: TextAlign.end,
                          )),
                      ]),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        icon: const Icon(Icons.directions, size: 20),
                        label: Text(context.tr('trk.openMaps')),
                        onPressed: () => _openMaps(context),
                      ),
                      if (phone != null || (booking != null && BookingRules.chatOpen(booking.status))) ...[
                        const SizedBox(height: 8),
                        Row(children: [
                          if (phone != null)
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.call_outlined, size: 18),
                                label: Text(context.tr('bk.call'), overflow: TextOverflow.ellipsis),
                                onPressed: () => callNumber(context, phone),
                              ),
                            ),
                          if (phone != null && booking != null && BookingRules.chatOpen(booking.status))
                            const SizedBox(width: 8),
                          if (booking != null && BookingRules.chatOpen(booking.status))
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                                label: Text(context.tr('bk.chat'), overflow: TextOverflow.ellipsis),
                                onPressed: () => context.push('/p/job/$bookingId/chat'),
                              ),
                            ),
                        ]),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
