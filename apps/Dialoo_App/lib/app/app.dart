import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/localization/strings.dart';
import '../core/providers.dart';
import '../core/push/push_host.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class DialooApp extends ConsumerWidget {
  const DialooApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    return MaterialApp.router(
        title: 'Dialoo',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(languageCode: locale.languageCode),
        locale: locale,
        supportedLocales: AppStrings.supported,
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        routerConfig: ref.watch(routerProvider),
        builder: (context, child) => PushHost(child: child ?? const SizedBox.shrink()),
      );
  }
}
