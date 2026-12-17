import 'package:flutter/material.dart';
import '../partner/partner_avatar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../auth/application/session_controller.dart';
import '../auth/domain/app_user.dart';
import '../booking/booking_screens.dart' show fmtDate;
import 'notifications_data.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final async = ref.watch(notificationsProvider);
    final partner = session.actor == Actor.provider;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('notif.title')), actions: [
        IconButton(
          tooltip: context.tr('notif.markAll'),
          onPressed: () async {
            try {
              await ref.read(notificationRepositoryProvider).readAll();
              ref.invalidate(notificationsProvider);
              ref.read(unreadBadgeProvider.notifier).refresh();
            } catch (e) {
              if (context.mounted) showError(context, e);
            }
          },
          icon: const Icon(Icons.done_all_rounded),
        ),
      ]),
      body: async.when(
        loading: () => const SkeletonList(itemHeight: 76),
        error: (e, _) => ErrorState(
            error: e, onRetry: () => ref.invalidate(notificationsProvider)),
        data: (r) {
          final items = r.$1;
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(notificationsProvider);
              await ref
                  .read(notificationsProvider.future)
                  .catchError((_) => (<AppNotification>[], 0));
            },
            child: items.isEmpty
                ? ListView(children: [
                    SizedBox(
                        height: 420,
                        child: EmptyState(
                            icon: Icons.notifications_none_rounded,
                            title: context.tr('notif.none')))
                  ])
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final n = items[i];
                      final icon = CircleAvatar(backgroundColor: Brand.blueSoft,
                        child: Icon(n.entityType == 'BOOKING' ? Icons.receipt_long_rounded : Icons.notifications_rounded, color: Brand.blue));
                      return Card(
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            tileColor: n.read ? null : Brand.blueSoft,
                            leading: n.partnerId == null ? icon : SharedPartnerImage(
                              url: n.partnerImage, size: 40,
                              fallback: n.partnerAvatar > 0 ? PartnerAvatar(index: n.partnerAvatar, size: 40) : icon,
                            ),
                            title: Text(n.title,
                                style: TextStyle(
                                    fontWeight: n.read
                                        ? FontWeight.w600
                                        : FontWeight.w800)),
                            subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(n.body),
                                  const SizedBox(height: 6),
                                  Text(fmtDate(n.at, context),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                                ]),
                            onTap: () async {
                              if (!n.read) {
                                try {
                                  await ref
                                      .read(notificationRepositoryProvider)
                                      .markRead(n.id);
                                  ref.invalidate(notificationsProvider);
                                  ref
                                      .read(unreadBadgeProvider.notifier)
                                      .refresh();
                                } catch (_) {}
                              }
                              if (n.entityType == 'BOOKING' &&
                                  n.entityId != null &&
                                  context.mounted) {
                                context.push(partner
                                    ? '/p/job/${n.entityId}'
                                    : '/c/booking/${n.entityId}');
                              }
                            },
                          ));
                    },
                  ),
          );
        },
      ),
    );
  }
}
