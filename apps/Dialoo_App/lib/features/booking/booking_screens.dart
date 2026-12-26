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
          final timeline = b.timeline;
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
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (tracking != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(
                      height: arrived ? 162 : 196,
                      child: LiveTrackMap(
                        destination:
                            tracking.snap?.destination ??
                            (b.latitude != null && b.longitude != null
                                ? LatLng(b.latitude!, b.longitude!)
                                : null),
                        partner: tracking.live,
                        route: arrived ? const [] : tracking.route,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Icon(
                            arrived ? Icons.check_circle : Icons.two_wheeler,
                            color: arrived ? Brand.green : Brand.blue,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  arrived
                                      ? context.tr('trk.arrived')
                                      : context.tr('st.ON_THE_WAY'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                ..._progressLines(context, tracking,
                                    ref.watch(trackingConfigProvider).valueOrNull ??
                                        const TrackingConfig()),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: context.tr('bk.track'),
                            onPressed: () =>
                                context.push('/c/booking/${b.id}/track'),
                            icon: const Icon(Icons.fullscreen),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SharedPartnerImage(url: b.raw['photo_url']?.toString(), size: 44, fallback: b.avatarIndex > 0 ? PartnerAvatar(index: b.avatarIndex, size: 44) : EmojiAvatar(b.avatarEmoji, size: 44)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    b.businessName ?? '',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                  Text(
                                    context.catalog(b.raw, 'service_name') ?? context.catalog(b.raw, 'category') ?? '',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (!arrived) StatusChip(b.status),
                        const SizedBox(height: 12),
                        BookingStatusSteps(status: b.status, arrived: arrived, inspectionOnly: (toInt(b.raw['inspection_only_completed']) ?? 0) > 0),
                        Wrap(
                          children: [
                            if (b.providerPhone != null &&
                                (!b.isTerminal || b.status == 'COMPLETED'))
                              IconButton(
                                tooltip: context.tr('bk.call'),
                                onPressed: () =>
                                    callNumber(context, b.providerPhone),
                                icon: const Icon(
                                  Icons.call_outlined,
                                  color: Brand.blue,
                                ),
                              ),
                            if (BookingRules.chatOpen(b.status))
                              IconButton(
                                tooltip: context.tr('bk.chat'),
                                onPressed: () =>
                                    context.push('/c/booking/${b.id}/chat'),
                                icon: const Icon(
                                  Icons.chat_bubble_outline,
                                  color: Brand.blue,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (b.startCode != null &&
                    !b.isTerminal &&
                    b.status != 'IN_PROGRESS' &&
                    b.status != 'REQUESTED')
                  Container(
                    margin: const EdgeInsets.only(top: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Brand.blueSoft,
                      borderRadius: BorderRadius.circular(Brand.radius),
                    ),
                    child: Column(
                      children: [
                        Text(
                          context.tr('bk.startCode'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Brand.blue,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          b.startCode!.split('').join('  '),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: Brand.ink,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.tr('bk.startCode.help'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Brand.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 20,
                              color: Brand.blue,
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(b.serviceAddress)),
                          ],
                        ),
                        if (b.scheduledAt != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.event,
                                  size: 20,
                                  color: Brand.blue,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(fmtDate(b.scheduledAt, context)),
                                ),
                              ],
                            ),
                          ),
                        if (b.etaMinutes != null && b.status == 'ACCEPTED')
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.timer_outlined,
                                  size: 20,
                                  color: Brand.blue,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '~${b.etaMinutes} ${context.tr('trk.min')}',
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.tr('bk.payment'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                b.paid
                                    ? context.tr('bk.paid')
                                    : context.tr('bk.unpaid'),
                                style: TextStyle(
                                  color: b.paid ? Brand.green : Brand.muted,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.tr('co.total'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                rupees(b.finalAmount ?? b.total),
                                textAlign: TextAlign.end,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                InspectionQuotationsButton(booking: b),
                AdditionalWorkButton(booking: b),
                BookingComplaintsButton(bookingId: b.id),
                BookingPhotoGallery(key: ValueKey(b.id), bookingId: b.id),
                if (b.status == 'COMPLETED' && b.providerId > 0) ...[
                  OutlinedButton(
                    onPressed: () => context.push(_rebookPath(b)),
                    child: Text(context.tr('bk.rebook')),
                  ),
                  const SizedBox(height: 12),
                ],
                if (b.status == 'COMPLETED') ...[
                  const SizedBox(height: 10),
                  BusyButton(
                    label: context.tr('bk.rate'),
                    icon: Icons.star_outline_rounded,
                    onPressed: () => _review(b),
                  ),
                ],
                if (BookingRules.customerCanCancel(b.status)) ...[
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _busy ? null : () => _cancel(b),
                    child: Text(
                      context.tr('bk.cancel'),
                      style: const TextStyle(color: Brand.red),
                    ),
                  ),
                ],
                if (timeline.isNotEmpty) ...[
                  SectionTitle(context.tr('bk.timeline')),
                  for (final t in timeline)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.circle,
                        size: 10,
                        color: identical(t, timeline.last) && b.status != 'COMPLETED' ? Brand.blue : Brand.green,
                      ),
                      title: Text(context.tr('st.${t['to_status']}')),
                      subtitle: Text(
                        '${fmtDate(toUtc(t['created_at']), context)}${t['reason'] != null ? ' · ${t['reason']}' : ''}',
                      ),
                    ),
                ],
              ],
            ),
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
        ? context.tr('trk.arrived') : context.tr('st.${flow[i]}');
    Widget marker(int i) => Container(
      height: 24, width: 24,
      decoration: BoxDecoration(color: color(i), shape: BoxShape.circle),
      child: Icon(done(i) ? Icons.check : Icons.circle, size: done(i) ? 15 : 7,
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
      Positioned(top: 11, left: 0, right: 0, child: Row(children: [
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

/// ETA / distance / freshness lines for the booking card. Distance and ETA appear only for a recent fix;
/// a delayed or lost signal is stated with the time of the last update instead of showing old numbers.
List<Widget> _progressLines(BuildContext context, TrackingView t, TrackingConfig cfg) {
  if (t.arrived) return const [];
  final now = DateTime.now();
  final freshness = t.freshness(now, cfg);
  final lines = <Widget>[];
  if (t.showProgress(now, cfg)) {
    if (isArrivingNow(t.remainingMeters, cfg)) {
      lines.add(Text(context.tr('trk.arrivingNow')));
    } else if (t.etaMinutes != null) {
      lines.add(Text('${context.tr('trk.eta')} ${t.etaMinutes} ${context.tr('trk.min')}'));
    }
    lines.add(Text(formatRemainingDistance(t.remainingMeters!)));
  } else if (t.active && freshness == LocationFreshness.none) {
    lines.add(Text(context.tr('trk.waiting')));
  }
  if (t.active && (freshness == LocationFreshness.delayed || freshness == LocationFreshness.unavailable)) {
    lines.add(Text(
      '${context.tr(freshness == LocationFreshness.unavailable ? 'trk.unavailable' : 'trk.stale')} · ${trackingAgeLabel(context, t.ageSeconds(now))}',
      style: const TextStyle(color: Brand.orange),
    ));
  }
  return lines;
}
