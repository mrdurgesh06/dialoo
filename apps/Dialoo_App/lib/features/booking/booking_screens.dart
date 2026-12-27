import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../partner/partner_avatar.dart';
import 'additional_work.dart';
import 'inspection_quotations.dart';
import 'booking_complaints.dart';
import '../../app/theme/app_theme.dart';
import '../../core/localization/catalog_text.dart';
import '../../core/network/json.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/detail_parts.dart';
import 'booking_data.dart';
import 'booking_photo_gallery.dart';
import 'review_editor.dart';
import '../tracking/tracking_screen.dart';
import '../tracking/tracking_controllers.dart';
import '../tracking/tracking_data.dart';

import 'package:google_maps_flutter/google_maps_flutter.dart';

String fmtDate(DateTime? date, [BuildContext? context]) {
  if (date == null) return '';
  final locale = context == null
      ? 'en'
      : Localizations.localeOf(context).languageCode;
  return DateFormat.MMMd(locale).add_jm().format(date.toLocal());
}

Future<void> callNumber(BuildContext context, String? phone) async {
  if (phone == null || phone.isEmpty) return;
  final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
  if (!ok && context.mounted) showSnack(context, phone);
}

String _rebookPath(Booking booking) {
  final service = booking.serviceId;
  return '/c/checkout/${booking.providerId}${service == null ? '' : '?service=$service'}';
}

class BookingsScreen extends ConsumerWidget {
  const BookingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myBookingsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('bk.title'))),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(myBookingsProvider),
        ),
        data: (list) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(myBookingsProvider);
            await ref
                .read(myBookingsProvider.future)
                .catchError((_) => <Booking>[]);
          },
          child: list.isEmpty
              ? ListView(
                  children: [
                    SizedBox(
                      height: 420,
                      child: EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: context.tr('bk.none'),
                        subtitle: context.tr('bk.noneSub'),
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _BookingTile(b: list[i]),
                ),
        ),
      ),
    );
  }
}

class _BookingTile extends StatelessWidget {
  const _BookingTile({required this.b});
  final Booking b;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(Brand.radius),
    onTap: () => context.push('/c/booking/${b.id}'),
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
          Row(
            children: [
              SharedPartnerImage(url: b.raw['photo_url']?.toString(), size: 44, fallback: b.avatarIndex > 0 ? PartnerAvatar(index: b.avatarIndex, size: 44) : EmojiAvatar(b.avatarEmoji, size: 44)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.businessName ?? '',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      context.catalog(b.raw, 'service_name') ?? context.catalog(b.raw, 'category') ?? '',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          StatusChip(b.status),
          const SizedBox(height: 10),
          Text(
            b.serviceAddress,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(b.code, style: Theme.of(context).textTheme.bodySmall),
              Text(
                fmtDate(b.createdAt, context),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                rupees(b.total),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          if (b.status == 'COMPLETED' && b.providerId > 0)
            OutlinedButton(
              onPressed: () => context.push(_rebookPath(b)),
              child: Text(context.tr('bk.rebook')),
            ),
        ],
      ),
    ),
  );
}

class BookingDetailScreen extends ConsumerStatefulWidget {
  const BookingDetailScreen({super.key, required this.id});
  final int id;
  @override
  ConsumerState<BookingDetailScreen> createState() =>
      _BookingDetailScreenState();
}

class _BookingDetailScreenState extends ConsumerState<BookingDetailScreen> {
  Timer? _poll;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Status changes are driven by the partner; poll gently (20 s) while this screen is open.
    _poll = Timer.periodic(const Duration(seconds: 6), (_) {
      final b = ref.read(bookingDetailProvider(widget.id)).valueOrNull;
      if (b != null && !b.isTerminal) {
        ref.invalidate(bookingDetailProvider(widget.id));
      }
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _cancel(Booking b) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('bk.cancel.ask')),
        content: TextField(
          controller: reason,
          maxLength: 255,
          decoration: InputDecoration(labelText: ctx.tr('bk.cancel.reason')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.tr('close')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 44),
              backgroundColor: Brand.red,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('bk.cancel')),
          ),
        ],
      ),
    );
    final text = reason.text;
    reason.dispose();
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(bookingRepositoryProvider)
          .setStatus(b.id, 'CANCELLED', reason: text);
      ref.invalidate(bookingDetailProvider(b.id));
      ref.invalidate(myBookingsProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review(Booking b) async {
    final saved = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, builder: (_) => ReviewEditor(bookingId: b.id),
    );
    if (saved == true && mounted) {
      ref.invalidate(bookingDetailProvider(b.id));
      showSnack(context, context.tr('bk.rated'));
    }
  }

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

  /// Compact booking detail: live map (or arrival banner), partner card with stepper and Call / Chat,
  /// start code, address + total, then one grouped list of secondary actions.
  Widget _detailList(BuildContext context, Booking b, TrackingView? tracking, bool arrived) {
    final cfg = ref.watch(trackingConfigProvider).valueOrNull ?? const TrackingConfig();
    final service = context.catalog(b.raw, 'service_name') ?? context.catalog(b.raw, 'category') ?? '';
    final (_, statusColor) = StatusChip.colors(b.status);
    final statusLabel = arrived ? context.tr('trk.arrivedShort') : context.tr('st.${b.status}');
    final canCall = b.providerPhone != null && (!b.isTerminal || b.status == 'COMPLETED');
    final canChat = BookingRules.chatOpen(b.status);
    final showCode = b.startCode != null && !b.isTerminal && b.status != 'IN_PROGRESS' && b.status != 'REQUESTED';
    final inspectionOnly = (toInt(b.raw['inspection_only_completed']) ?? 0) > 0;
    const gap = SizedBox(height: 10);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
      children: [
        if (tracking != null) ...[
          if (arrived)
            const _ArrivedBanner()
          else
            _TrackingMapCard(
              booking: b,
              tracking: tracking,
              cfg: cfg,
              onExpand: () => context.push('/c/booking/${b.id}/track'),
              onRetry: () => ref.read(trackingFeedProvider(b.id).notifier).refresh(),
            ),
          gap,
        ],
        DetailCard(
          child: Column(children: [
            Row(children: [
              SharedPartnerImage(
                url: b.raw['photo_url']?.toString(),
                size: 48,
                fallback: b.avatarIndex > 0 ? PartnerAvatar(index: b.avatarIndex, size: 48) : EmojiAvatar(b.avatarEmoji, size: 48),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.businessName ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Brand.ink)),
                  if (service.isNotEmpty)
                    Text(service, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 3),
                  StatusDotLabel(label: statusLabel, color: arrived ? Brand.green : statusColor),
                ]),
              ),
              if (canCall) ...[
                const SizedBox(width: 6),
                RoundIconAction(icon: Icons.call_outlined, tooltip: context.tr('bk.call'), onPressed: () => callNumber(context, b.providerPhone)),
              ],
              if (canChat) ...[
                const SizedBox(width: 8),
                RoundIconAction(icon: Icons.chat_bubble_outline, tooltip: context.tr('bk.chat'), onPressed: () => context.push('/c/booking/${b.id}/chat')),
              ],
            ]),
            if (BookingStatusSteps.stages.contains(b.status)) ...[
              const SizedBox(height: 12),
              BookingStatusSteps(status: b.status, arrived: arrived, inspectionOnly: inspectionOnly),
            ],
          ]),
        ),
        if (showCode) ...[gap, StartCodeCard(code: b.startCode!)],
        gap,
        DetailCard(
          child: Column(children: [
            _InfoRow(icon: Icons.location_on_outlined, text: b.serviceAddress),
            if (b.scheduledAt != null) _InfoRow(icon: Icons.event_outlined, text: fmtDate(b.scheduledAt, context)),
            if (b.etaMinutes != null && b.status == 'ACCEPTED')
              _InfoRow(icon: Icons.timer_outlined, text: '~${b.etaMinutes} ${context.tr('trk.min')}'),
            const Divider(height: 18),
            _TotalRow(amount: rupees(b.finalAmount ?? b.total), note: context.tr(b.paid ? 'bk.paid' : 'bk.unpaid'), paid: b.paid),
          ]),
        ),
        gap,
        ActionGroup(children: [
          if (b.raw['snapshot_pricing_type'] == 'INSPECTION_QUOTE') InspectionQuotationsButton(booking: b, tile: true),
          AdditionalWorkButton(booking: b, tile: true),
          BookingPhotoGallery(key: ValueKey(b.id), bookingId: b.id, compact: true),
          if (b.timeline.isNotEmpty) ActionTile(icon: Icons.history_rounded, label: context.tr('bk.timeline'), onTap: () => _showTimeline(b)),
          BookingComplaintsButton(bookingId: b.id, tile: true),
        ]),
        if (b.status == 'COMPLETED') ...[
          const SizedBox(height: 14),
          BusyButton(label: context.tr('bk.rate'), icon: Icons.star_outline_rounded, onPressed: () => _review(b)),
          if (b.providerId > 0) ...[
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => context.push(_rebookPath(b)), child: Text(context.tr('bk.rebook'))),
          ],
        ],
        if (BookingRules.customerCanCancel(b.status)) ...[
          const SizedBox(height: 16),
          Center(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Brand.red,
                minimumSize: const Size(200, 44),
                side: const BorderSide(color: Color(0xFFF3B4B4), width: 1.2),
              ),
              onPressed: _busy ? null : () => _cancel(b),
              child: Text(context.tr('bk.cancel')),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bookingDetailProvider(widget.id));
    return Scaffold(
      appBar: AppBar(
        title: Text(async.valueOrNull?.code ?? context.tr('bk.code')),
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/c/bookings'),
        ),
      ),
      // A failed background refresh keeps the last loaded booking on screen (the tracking card shows its own
      // delayed/unavailable state); the full-page error is only for a booking that never loaded.
      body: async.when(
        skipError: async.hasValue,
        loading: () => const SkeletonList(count: 4, itemHeight: 110),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(bookingDetailProvider(widget.id)),
        ),
        data: (b) {
          final tracking = b.status == 'ON_THE_WAY'
              ? ref.watch(trackingFeedProvider(b.id))
              : null;
          final arrived = tracking?.arrived == true;
          if (tracking != null) {
            ref.listen(trackingFeedProvider(b.id), (previous, next) {
              if (previous?.arrived != next.arrived ||
                  previous?.ended != next.ended) {
                ref.invalidate(bookingDetailProvider(b.id));
              }
            });
          }
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(bookingDetailProvider(widget.id));
              await ref
                  .read(bookingDetailProvider(widget.id).future)
                  .catchError((_) => b);
            },
            child: _detailList(context, b, tracking, arrived),
          );
        },
      ),
    );
  }
}

class BookingStatusSteps extends StatelessWidget {
  const BookingStatusSteps({super.key, required this.status, this.arrived = false, this.inspectionOnly = false});
  final bool arrived, inspectionOnly;
  final String status;
  static const stages = [
    'REQUESTED',
    'ACCEPTED',
    'ON_THE_WAY',
    'IN_PROGRESS',
    'COMPLETED',
  ];
  @override
  Widget build(BuildContext context) {
    final flow = inspectionOnly ? stages.where((stage) => stage != 'IN_PROGRESS').toList() : stages;
    final idx = flow.indexOf(status);
    if (idx < 0) {
      return const SizedBox.shrink(); // cancelled / rejected / expired are shown by the status chip
    }
    final vertical = MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(11) > 14;
    bool done(int i) => i < idx || status == 'COMPLETED';
    Color color(int i) => done(i) ? Brand.green : i == idx ? Brand.blue : Brand.line;
    String label(int i) => arrived && flow[i] == 'ON_THE_WAY'
        ? context.tr('trk.arrivedShort') : context.tr('st.${flow[i]}');
    Widget marker(int i) => Container(
      height: 22, width: 22,
      decoration: BoxDecoration(color: color(i), shape: BoxShape.circle,
        border: i == idx && !done(i) ? Border.all(color: Brand.blueSoft, width: 3) : null),
      child: Icon(done(i) ? Icons.check : Icons.circle, size: done(i) ? 14 : 7,
        color: i <= idx ? Colors.white : Brand.muted),
    );
    if (vertical) {
      return Column(children: [
        for (var i = 0; i < flow.length; i++) IntrinsicHeight(child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 24, child: Column(children: [
              marker(i),
              if (i < flow.length - 1) Expanded(child: Container(width: 2, color: color(i + 1))),
            ])),
            const SizedBox(width: 10),
            Expanded(child: Padding(padding: EdgeInsets.only(bottom: i == flow.length - 1 ? 0 : 10), child: Text(label(i)))),
          ],
        )),
      ]);
    }
    return Stack(children: [
      Positioned(top: 10, left: 0, right: 0, child: Row(children: [
        const Spacer(),
        for (var i = 1; i < flow.length; i++)
          Expanded(flex: 2, child: Container(height: 2, color: color(i))),
        const Spacer(),
      ])),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < flow.length; i++) Expanded(child: Column(children: [
          marker(i),
          const SizedBox(height: 4),
          Text(label(i), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, fontWeight: i == idx ? FontWeight.w800 : FontWeight.w500)),
        ])),
      ]),
    ]);
  }
}

/// Booking chat (GET/POST /bookings/{id}/messages). The backend has no push channel for chat, so the thread is polled every 8 s while open.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.bookingId});
  final int bookingId;
  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _c = TextEditingController();
  Timer? _t;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(
      const Duration(seconds: 8),
      (_) => ref.invalidate(bookingMessagesProvider(widget.bookingId)),
    );
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _c.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(bookingRepositoryProvider)
          .sendMessage(widget.bookingId, text);
      _c.clear();
      ref.invalidate(bookingMessagesProvider(widget.bookingId));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final msgs = ref.watch(bookingMessagesProvider(widget.bookingId));
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('bk.chat'))),
      body: Column(
        children: [
          Expanded(
            child: msgs.when(
              loading: () => const SkeletonList(count: 5, itemHeight: 52),
              error: (e, _) => ErrorState(
                error: e,
                onRetry: () =>
                    ref.invalidate(bookingMessagesProvider(widget.bookingId)),
              ),
              data: (list) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.chat_bubble_outline,
                      title: context.tr('chat.none'),
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final m = list[list.length - 1 - i];
                        return Align(
                          alignment: m.mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 3),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.of(context).size.width * .75,
                            ),
                            decoration: BoxDecoration(
                              color: m.mine ? Brand.blue : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: m.mine
                                  ? null
                                  : Border.all(color: Brand.line),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (!m.mine && toBool(m.raw['partner_sender']))
                                  SharedPartnerImage(
                                    url: toStr(m.raw['photo_url']),
                                    size: 28,
                                    fallback: PartnerAvatar(
                                      index: toInt(m.raw['avatar_index']) ?? 0,
                                      size: 28,
                                    ),
                                  ),
                                Text(
                                  m.body,
                                  style: TextStyle(
                                    color: m.mine ? Colors.white : Brand.ink,
                                  ),
                                ),
                                Text(
                                  fmtDate(m.at, context),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: m.mine
                                        ? Colors.white70
                                        : Brand.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _c,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: context.tr('chat.hint'),
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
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

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.amount, required this.note, required this.paid});
  final String amount, note;
  final bool paid;
  @override
  Widget build(BuildContext context) => Row(children: [
    const Icon(Icons.receipt_long_outlined, size: 20, color: Brand.blue),
    const SizedBox(width: 10),
    Expanded(
      flex: 3,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('co.total'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        Text(note, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: paid ? Brand.green : Brand.muted)),
      ]),
    ),
    const SizedBox(width: 8),
    // Align fills the flexible slot so the amount sits at the right edge, yet can still wrap on huge text.
    Flexible(
      flex: 2,
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(amount, textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Brand.ink)),
      ),
    ),
  ]);
}

class _ArrivedBanner extends StatelessWidget {
  const _ArrivedBanner();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFE8F8EF),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFBFE8CF)),
    ),
    child: Row(children: [
      const Icon(Icons.check_circle_rounded, color: Brand.green, size: 30),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('trk.arrived'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: Brand.ink)),
          Text(context.tr('trk.arrivedSub'), style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    ]),
  );
}

/// Live map with the tracking state and ETA / distance as pills over the map. Distance and ETA appear only
/// for a recent fix; a delayed or lost signal says when the last update came instead of showing old numbers.
class _TrackingMapCard extends StatelessWidget {
  const _TrackingMapCard({required this.booking, required this.tracking, required this.cfg, required this.onExpand, required this.onRetry});
  final Booking booking;
  final TrackingView tracking;
  final TrackingConfig cfg;
  final VoidCallback onExpand, onRetry;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final freshness = tracking.freshness(now, cfg);
    final showProgress = tracking.showProgress(now, cfg);
    final arriving = showProgress && isArrivingNow(tracking.remainingMeters, cfg);
    final stale = tracking.active && (freshness == LocationFreshness.delayed || freshness == LocationFreshness.unavailable);
    final (stateLabel, stateColor) = switch (freshness) {
      LocationFreshness.live => (context.tr('trk.live'), Brand.green),
      LocationFreshness.delayed => (context.tr('trk.delayedShort'), Brand.orange),
      LocationFreshness.unavailable => (context.tr('trk.lostShort'), Brand.red),
      LocationFreshness.none => (context.tr('trk.waiting'), Brand.muted),
    };
    final destination = tracking.snap?.destination ??
        (booking.latitude != null && booking.longitude != null ? LatLng(booking.latitude!, booking.longitude!) : null);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 210,
          child: Stack(children: [
            Positioned.fill(
              child: LiveTrackMap(
                destination: destination,
                partner: tracking.live,
                route: tracking.route,
                onExpand: onExpand,
                topInset: 44,
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              // Each pill sizes to its text (no Spacer stealing a flex share); the ETA pill keeps
              // "5 min · 1.9 km" short so both fit side by side on a 320 dp screen.
              child: Row(children: [
                Flexible(child: MapPill(child: StatusDotLabel(label: stateLabel, color: stateColor))),
                const SizedBox(width: 8),
                if (showProgress)
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: MapPill(
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.schedule_rounded, size: 15, color: Brand.blue),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              [
                                if (arriving) context.tr('trk.arrivingNow')
                                else if (tracking.etaMinutes != null) '${tracking.etaMinutes} ${context.tr('trk.min')}',
                                formatRemainingDistance(tracking.remainingMeters!),
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
        if (stale)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
            child: Row(children: [
              Icon(freshness == LocationFreshness.unavailable ? Icons.signal_wifi_connected_no_internet_4 : Icons.sync,
                  size: 16, color: Brand.orange),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${context.tr(freshness == LocationFreshness.unavailable ? 'trk.unavailable' : 'trk.stale')} · ${trackingAgeLabel(context, tracking.ageSeconds(now))}',
                  style: const TextStyle(fontSize: 12.5, color: Brand.orange, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(onPressed: onRetry, child: Text(context.tr('retry'))),
            ]),
          )
        else if (tracking.active && freshness == LocationFreshness.none)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Text(context.tr('trk.waiting'), style: Theme.of(context).textTheme.bodySmall),
          ),
      ]),
    );
  }
}
