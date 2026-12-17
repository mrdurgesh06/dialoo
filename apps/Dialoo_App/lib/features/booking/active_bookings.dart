import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/localization/catalog_text.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../auth/application/session_controller.dart';
import '../auth/domain/app_user.dart';
import '../tracking/tracking_data.dart';
import '../tracking/tracking_controllers.dart';
import 'booking_screens.dart' show callNumber;
import '../partner/partner_avatar.dart';

/// Logical lifecycle used by the UI. The backend enum is unchanged; "ARRIVED" comes from the tracking session
/// (the booking itself stays ON_THE_WAY until the start code is verified).
enum BookingStage { requested, accepted, onTheWay, arrived, inProgress }

BookingStage? stageOf(JsonMap b) {
  switch (toStr(b['status'])) {
    case 'REQUESTED':
      return BookingStage.requested;
    case 'ACCEPTED':
      return BookingStage.accepted;
    case 'ON_THE_WAY':
      return toStr(b['journey_state']) == 'ARRIVED'
          ? BookingStage.arrived
          : BookingStage.onTheWay;
    case 'IN_PROGRESS':
      return BookingStage.inProgress;
    default:
      return null; // completed / cancelled / rejected / expired are never "active"
  }
}

/// Most urgent first: arrived (customer must share the start code), on the way, in progress, accepted, requested.
List<JsonMap> sortActive(List<JsonMap> items) {
  const order = {
    BookingStage.arrived: 0,
    BookingStage.onTheWay: 1,
    BookingStage.inProgress: 2,
    BookingStage.accepted: 3,
    BookingStage.requested: 4
  };
  final live = items.where((b) => stageOf(b) != null).toList();
  live.sort((a, b) => order[stageOf(a)]!.compareTo(order[stageOf(b)]!));
  return live;
}

String stageKey(BookingStage s) => switch (s) {
      BookingStage.requested => 'st.requested',
      BookingStage.accepted => 'st.accepted',
      BookingStage.onTheWay => 'st.onTheWay',
      BookingStage.arrived => 'st.arrived',
      BookingStage.inProgress => 'st.inProgress',
    };

/// Keeps the customer's active bookings current without a manual refresh:
///  - WebSocket user queue (/user/queue/bookings) -> refetch (debounced),
///  - refetch on every (re)connect and when the app returns to the foreground,
///  - slow 30 s REST fallback ONLY while the socket is down (never alongside a live socket).
/// FCM pushes also call refresh() (see PushService).
class ActiveBookingsController extends StateNotifier<AsyncValue<List<JsonMap>>>
    with WidgetsBindingObserver {
  ActiveBookingsController(this._ref) : super(const AsyncValue.loading()) {
    final s = _ref.read(sessionProvider);
    if (!s.isAuthed || s.actor != Actor.customer) {
      state = const AsyncValue.data([]);
      return;
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _socket = _ref.read(trackingSocketProvider);
    _connected = _socket!.connected;
    _startFallback();
    _socket!.subscribeDestination(_queue, (_) => _debounced());
    _linkSub = _socket!.link.listen((l) {
      if (!mounted) return;
      _connected = l == SocketLink.connected;
      if (_connected) {
        _poll?.cancel();
        _poll = null;
        refresh();
      } else {
        _startFallback();
      }
    });
    refresh();
    _socket!.ensureConnected();
  }

  static const _queue = '/user/queue/bookings';
  final Ref _ref;
  TrackingSocket? _socket;
  StreamSubscription<SocketLink>? _linkSub;
  Timer? _poll, _debounce;
  bool _foreground = true;
  bool _connected = false;
  bool _refreshing = false;
  bool _refreshAgain = false;

  void _startFallback() {
    if (_foreground && !_connected) {
      _poll ??= Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    }
  }

  void _debounced() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), refresh);
  }

  Future<void> refresh() async {
    if (!mounted || !_foreground) return;
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _refreshAgain = false;
        try {
          final rows = asMapList(await _ref.read(apiClientProvider).get('/bookings/active'));
          if (mounted && _foreground) state = AsyncValue.data(sortActive(rows));
        } catch (e, st) {
          if (mounted && _foreground && !state.hasValue) state = AsyncValue.error(e, st);
        }
      } while (mounted && _foreground && _refreshAgain);
    } finally {
      _refreshing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _startFallback();
      refresh();
    } else {
      _poll?.cancel();
      _poll = null;
      _debounce?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _debounce?.cancel();
    _linkSub?.cancel();
    _socket?.unsubscribeDestination(_queue);
    super.dispose();
  }
}

final activeBookingsProvider =
    StateNotifierProvider<ActiveBookingsController, AsyncValue<List<JsonMap>>>(
        (ref) {
  ref.watch(sessionProvider.select((s) => (s.user?.id, s.actor, s.isAuthed)));
  return ActiveBookingsController(ref);
});

/// Home-page section. Renders nothing when there is no active booking (or while the first load has no data yet and failed).
class ActiveBookingSection extends ConsumerStatefulWidget {
  const ActiveBookingSection({super.key});
  @override
  ConsumerState<ActiveBookingSection> createState() =>
      _ActiveBookingSectionState();
}

class _ActiveBookingSectionState extends ConsumerState<ActiveBookingSection> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final items =
        ref.watch(activeBookingsProvider).valueOrNull ?? const <JsonMap>[];
    if (items.isEmpty) return const SizedBox.shrink();
    final index = _index.clamp(0, items.length - 1);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionTitle(
        context.tr(items.length > 1 ? 'ab.titleMany' : 'ab.title'),
        trailing: items.length > 1 ? context.tr('ab.viewAll') : null,
        onTrailing: () => context.go('/c/bookings'),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ActiveBookingCard(booking: items[index]),
      ),
      if (items.length > 1)
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
            tooltip: context.tr('ab.previous'),
            onPressed:
                index == 0 ? null : () => setState(() => _index = index - 1),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Flexible(child: Text('${index + 1} / ${items.length}')),
          IconButton(
            tooltip: context.tr('next'),
            onPressed: index + 1 == items.length
                ? null
                : () => setState(() => _index = index + 1),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ]),
    ]);
  }
}

class ActiveBookingCard extends ConsumerWidget {
  const ActiveBookingCard({super.key, required this.booking});
  final JsonMap booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = toInt(booking['id']) ?? 0;
    final initial = stageOf(booking) ?? BookingStage.requested;
    final feed = initial == BookingStage.onTheWay && id > 0 ? ref.watch(trackingFeedProvider(id)) : null;
    final stage = feed?.arrived == true ? BookingStage.arrived : initial;
    final lastUpdate = feed?.lastUpdate;
    final fresh = lastUpdate != null && DateTime.now().difference(lastUpdate) < const Duration(seconds: 90);
    final showTravel = fresh && feed?.arrived != true && feed?.ended != true;
    final eta = showTravel ? feed?.etaMinutes : null;
    final metres = showTravel ? feed?.remainingMeters : null;
    final phone = toStr(booking['provider_phone']);
    final service = context.catalog(booking, 'service_name') ?? context.catalog(booking, 'category') ?? '';
    final partner = toStr(booking['business_name']) ?? context.tr('ab.partnerFallback');
    final avatar = toInt(booking['avatar_index']) ?? 0;
    final status = context.tr(stageKey(stage));
    final travel = [
      if (eta != null) '$eta ${context.tr('ab.min')}',
      if (metres != null) '${(metres / 1000).toStringAsFixed(1)} ${context.tr('ab.km')}',
    ].join(' · ');
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => context.push('/c/booking/$id'),
        borderRadius: BorderRadius.circular(Brand.radius),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              SharedPartnerImage(
                url: toStr(booking['photo_url']), size: 42,
                fallback: avatar > 0 ? PartnerAvatar(index: avatar, size: 42)
                    : CategoryIcon(slug: toStr(booking['category_slug']), emoji: toStr(booking['avatar_emoji']), size: 42),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(service, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(partner, maxLines: 1, overflow: TextOverflow.ellipsis),
              ])),
              IconButton(tooltip: context.tr('ab.details'), onPressed: () => context.push('/c/booking/$id'),
                icon: const Icon(Icons.chevron_right_rounded)),
            ]),
            Row(children: [
              Expanded(child: Text(travel.isEmpty ? status : '$status · $travel',
                style: TextStyle(color: stage == BookingStage.arrived ? Brand.green : Brand.blue, fontWeight: FontWeight.w700))),
              if (phone != null) IconButton(tooltip: context.tr('bk.call'), icon: const Icon(Icons.call_outlined),
                onPressed: () => callNumber(context, phone)),
              if (stage != BookingStage.requested)
                IconButton(tooltip: context.tr('ab.chat'), icon: const Icon(Icons.chat_bubble_outline),
                  onPressed: () => context.push('/c/booking/$id/chat')),
            ]),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (stage.index + 1) / (BookingStage.values.length + 1), minHeight: 4,
                semanticsLabel: status, backgroundColor: Brand.line, color: Brand.green,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
