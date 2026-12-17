import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/strings.dart';
import '../../features/notifications/notifications_data.dart';

class _Shell extends ConsumerWidget {
  const _Shell({required this.shell, required this.items});
  final StatefulNavigationShell shell;
  final List<(IconData, IconData, String)> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadBadgeProvider);
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        labelBehavior: MediaQuery.textScalerOf(context).scale(12) > 17
            ? NavigationDestinationLabelBehavior.onlyShowSelected
            : NavigationDestinationLabelBehavior.alwaysShow,
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          for (var i = 0; i < items.length; i++)
            NavigationDestination(
              icon: i == 2
                  ? Badge(
                      isLabelVisible: unread > 0,
                      label: Text('$unread'),
                      child: Icon(items[i].$1))
                  : Icon(items[i].$1),
              selectedIcon: i == 2
                  ? Badge(
                      isLabelVisible: unread > 0,
                      label: Text('$unread'),
                      child: Icon(items[i].$2))
                  : Icon(items[i].$2),
              label: context.tr(items[i].$3),
            ),
        ],
      ),
    );
  }
}

class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key, required this.shell});
  final StatefulNavigationShell shell;
  @override
  Widget build(BuildContext context) => _Shell(shell: shell, items: const [
        (Icons.home_outlined, Icons.home_rounded, 'nav.home'),
        (
          Icons.receipt_long_outlined,
          Icons.receipt_long_rounded,
          'nav.bookings'
        ),
        (
          Icons.notifications_none_rounded,
          Icons.notifications_rounded,
          'nav.alerts'
        ),
        (Icons.person_outline_rounded, Icons.person_rounded, 'nav.profile'),
      ]);
}

class PartnerShell extends StatelessWidget {
  const PartnerShell({super.key, required this.shell});
  final StatefulNavigationShell shell;
  @override
  Widget build(BuildContext context) => _Shell(shell: shell, items: const [
        (Icons.dashboard_outlined, Icons.dashboard_rounded, 'nav.home'),
        (Icons.work_outline_rounded, Icons.work_rounded, 'nav.jobs'),
        (
          Icons.notifications_none_rounded,
          Icons.notifications_rounded,
          'nav.alerts'
        ),
        (Icons.person_outline_rounded, Icons.person_rounded, 'nav.profile'),
      ]);
}
