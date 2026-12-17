import 'dart:developer' as developer;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/push/push_service.dart';
import '../data/auth_repository.dart';
import '../data/otp_gateway.dart';
import '../domain/app_user.dart';

enum SessionStatus { loading, unauthenticated, authenticated, unavailable }

class SessionState {
  const SessionState({this.status = SessionStatus.loading, this.user, this.error});
  final SessionStatus status;
  final AppUser? user;
  final ApiException? error;

  bool get isAuthed => status == SessionStatus.authenticated && user != null;
  Actor? get actor => user?.actor;
}

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository(ref.watch(apiClientProvider)));
final otpWidgetGatewayProvider = Provider<OtpWidgetGateway>((ref) => Msg91OtpWidgetGateway());

final sessionProvider = StateNotifierProvider<SessionController, SessionState>((ref) => SessionController(ref));

class SessionController extends StateNotifier<SessionState> {
  SessionController(this._ref) : super(const SessionState()) {
    _sub = _ref.read(apiClientProvider).onSessionExpired.listen((_) {
      if (state.status == SessionStatus.authenticated) state = const SessionState(status: SessionStatus.unauthenticated);
    });
    bootstrap();
  }

  final Ref _ref;
  StreamSubscription<void>? _sub;
  int _operation = 0;

  AuthRepository get _repo => _ref.read(authRepositoryProvider);

  /// Session restoration. Network trouble must NOT log the user out: tokens stay, the splash offers a retry.
  Future<void> bootstrap() async {
    final operation = ++_operation;
    final timing = developer.TimelineTask()..start('Dialoo session restoration');
    state = const SessionState(status: SessionStatus.loading);
    final tokens = _ref.read(tokenStoreProvider);
    try {
      final stored = await Future.wait([tokens.refreshToken, tokens.accessToken]).timeout(const Duration(seconds: 5));
      if (!mounted || operation != _operation) return;
      if (stored.every((value) => value == null || value.isEmpty)) {
        state = const SessionState(status: SessionStatus.unauthenticated);
        return;
      }
      final u = await _repo.me().timeout(const Duration(seconds: 65));
      if (!mounted || operation != _operation) return;
      state = SessionState(status: SessionStatus.authenticated, user: u);
      await _ref.read(localeProvider.notifier).set(u.language ?? _ref.read(localeProvider).languageCode);
    } on ApiException catch (e) {
      if (!mounted || operation != _operation) return;
      if (e.kind == ApiErrorKind.unauthorized || e.kind == ApiErrorKind.forbidden) {
        await tokens.clear();
        if (!mounted || operation != _operation) return;
        state = const SessionState(status: SessionStatus.unauthenticated);
      } else {
        state = SessionState(status: SessionStatus.unavailable, error: e);
      }
    } catch (error) {
      // Non-API failures (storage or request timeouts) keep the tokens and offer a retry, like connectivity errors.
      final failure = error is TimeoutException
          ? ApiException(ApiErrorKind.serverTimeout, 'The server took too long to respond. Please try again.')
          : ApiException(ApiErrorKind.unknown, 'Something went wrong. Please try again.');
      if (mounted && operation == _operation && !state.isAuthed) {
        state = SessionState(status: SessionStatus.unavailable, error: failure);
      }
    } finally {
      timing.finish();
    }
  }

  Future<void> completeLogin(AuthResult r) async {
    final operation = ++_operation;
    _ref.read(pushServiceProvider).deactivate();
    await _ref.read(tokenStoreProvider).save(access: r.access, refresh: r.refresh);
    if (!mounted || operation != _operation) return;
    state = SessionState(status: SessionStatus.authenticated, user: r.user);
    final lang = r.user.language;
    if (lang != null && (lang == 'en' || lang == 'hi')) {
      // Account language wins over the device default only when the user previously chose one.
      await _ref.read(localeProvider.notifier).set(lang);
    }
  }

  Future<void> logout() async {
    final operation = ++_operation;
    final tokens = _ref.read(tokenStoreProvider);
    final rt = await tokens.refreshToken;
    if (!mounted || operation != _operation) return;
    await _ref.read(pushServiceProvider).unregister(); // detach this device while the access token is still valid
    if (!mounted || operation != _operation) return;
    await _repo.logout(rt);
    if (!mounted || operation != _operation) return;
    await tokens.clear();
    if (!mounted || operation != _operation) return;
    state = const SessionState(status: SessionStatus.unauthenticated);
  }

  Future<void> clearAfterCredentialChange() async {
    final operation = ++_operation;
    _ref.read(pushServiceProvider).deactivate();
    await _ref.read(tokenStoreProvider).clear();
    if (!mounted || operation != _operation) return;
    state = const SessionState(status: SessionStatus.unauthenticated);
  }

  void updateUser(AppUser u) {
    if (state.isAuthed) state = SessionState(status: SessionStatus.authenticated, user: u);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
