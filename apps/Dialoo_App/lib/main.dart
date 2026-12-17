import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/providers.dart';

Future<void> main() async {
  final startup = Stopwatch()..start();
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final configError = AppConfig.configurationError;
  if (configError != null) {
    // Never fall back to another API (in particular production) when the build is misconfigured.
    runApp(MaterialApp(home: Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.all(24), child: Text(configError))))));
    return;
  }
  binding.addPostFrameCallback((_) {
    developer.Timeline.instantSync('Dialoo first Flutter frame',
        arguments: {'elapsedMs': startup.elapsedMilliseconds});
  });
  final prefsTiming = developer.TimelineTask()..start('Dialoo preferences initialization');
  final SharedPreferences prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } finally {
    prefsTiming.finish();
  }
  runApp(
    ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: const DialooApp(),
    ),
  );
}
