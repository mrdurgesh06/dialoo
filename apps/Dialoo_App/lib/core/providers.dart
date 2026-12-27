import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'network/api_client.dart';
import 'network/connectivity_service.dart';
import 'storage/token_store.dart';

/// Overridden in main() with the real instance.
final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('sharedPrefsProvider must be overridden'));

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());
final connectivityProvider = Provider<ConnectivityService>((ref) => PlatformConnectivityService());

final apiClientProvider = Provider<ApiClient>((ref) {
  final c = ApiClient(
    tokens: ref.watch(tokenStoreProvider),
    connectivity: ref.watch(connectivityProvider),
    language: () => ref.read(localeProvider).languageCode,
  );
  ref.onDispose(c.dispose);
  return c;
});

/// Non-sensitive preferences only (language, onboarding flag, chosen side). No tokens, addresses or phone numbers.
class PrefsKeys {
  static const language = 'pref.language';
  static const onboarded = 'pref.onboarded';
  static const role = 'pref.role'; // CUSTOMER | PROVIDER
}

class LocaleController extends StateNotifier<Locale> {
  LocaleController(this._prefs) : super(Locale(_prefs.getString(PrefsKeys.language) ?? 'en'));
  final SharedPreferences _prefs;

  Future<void> set(String code) async {
    final next = Locale(code == 'hi' ? 'hi' : 'en');
    if (state != next) state = next;
    if (_prefs.getString(PrefsKeys.language) != next.languageCode) {
      await _prefs.setString(PrefsKeys.language, next.languageCode);
    }
  }
}

final localeProvider = StateNotifierProvider<LocaleController, Locale>((ref) => LocaleController(ref.watch(sharedPrefsProvider)));
