import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/providers.dart';
import '../application/session_controller.dart';

/// Shown while the stored session is being restored. Navigation away from here is done by the router redirect.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    final api = ref.watch(apiClientProvider);
    return Scaffold(
      backgroundColor: Brand.blue,
      body: SafeArea(
        child: Column(children: [
          ServerWakeBanner(listenable: api.wake),
          Expanded(
            child: Center(
              child: s.status == SessionStatus.unavailable
                  ? Container(
                      margin: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20)),
                      child: ErrorState(
                          error: s.error ?? Exception('unavailable'),
                          onRetry: () =>
                              ref.read(sessionProvider.notifier).bootstrap()),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12)),
                            child: Image.asset(
                                'assets/images/dialoo-logo-wide.webp',
                                width: 120,
                                height: 34,
                                fit: BoxFit.contain,
                                semanticLabel: 'Dialoo')),
                        const SizedBox(height: 6),
                        Text(context.tr('tagline'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 14)),
                        const SizedBox(height: 28),
                        const SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                                strokeWidth: 3, color: Colors.white)),
                      ])),
            ),
          ),
        ]),
      ),
    );
  }
}
