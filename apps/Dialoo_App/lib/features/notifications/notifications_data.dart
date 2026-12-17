import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../auth/application/session_controller.dart';

class AppNotification {
  const AppNotification(this.raw);
  final JsonMap raw;
  int get id => toInt(raw['id']) ?? 0;
  String get type => toStr(raw['type']) ?? '';
  String get title => toStr(raw['title']) ?? '';
  String get body => toStr(raw['body']) ?? '';
  String? get entityType => toStr(raw['entity_type']);
  int? get entityId => toInt(raw['entity_id']);
  int? get partnerId => toInt(raw['partner_id']);
  String? get partnerImage => toStr(raw['photo_url']);
  int get partnerAvatar => toInt(raw['avatar_index']) ?? 0;
  bool get read => raw['read_at'] != null;
  DateTime? get at => toUtc(raw['created_at']);
}

class NotificationRepository {
  NotificationRepository(this._api);
  final ApiClient _api;

  Future<(List<AppNotification>, int)> list(
      {int page = 0, int size = 30}) async {
    final m = asMap(
        await _api.get('/notifications', query: {'page': page, 'size': size}));
    return (
      asMapList(m['items']).map(AppNotification.new).toList(),
      toInt(m['unread']) ?? 0
    );
  }

  Future<int> unreadCount() async =>
      toInt(asMap(await _api.get('/notifications/unread-count'))['unread']) ??
      0;
  Future<void> markRead(int id) => _api.patch('/notifications/$id/read');
  Future<void> readAll() =>
      _api.post('/notifications/read-all', idempotent: true);
}

final notificationRepositoryProvider = Provider<NotificationRepository>(
    (ref) => NotificationRepository(ref.watch(apiClientProvider)));

final notificationsProvider =
    FutureProvider.autoDispose<(List<AppNotification>, int)>((ref) async {
  final identity = ref.watch(sessionProvider.select((s) => (s.isAuthed, s.user?.id, s.actor)));
  if (!identity.$1) {
    return (const <AppNotification>[], 0);
  }
  return ref.watch(notificationRepositoryProvider).list();
});

/// Foreground polling keeps the unread badge in sync with server-side read state.
class UnreadBadge extends StateNotifier<int> with WidgetsBindingObserver {
  UnreadBadge(this._ref) : super(0) {
    WidgetsBinding.instance.addObserver(this);
    _start();
  }
  final Ref _ref;
  Timer? _t;
  bool _refreshing = false;
  bool _refreshAgain = false;

  void _start() {
    _t?.cancel();
    refresh();
    _t = Timer.periodic(const Duration(seconds: 45), (_) => refresh());
  }

  Future<void> refresh() async {
    if (!mounted) return;
    if (!_ref.read(sessionProvider).isAuthed) {
      if (state != 0) state = 0;
      return;
    }
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    final session = _ref.read(sessionProvider);
    try {
      do {
        _refreshAgain = false;
        final n = await _ref.read(notificationRepositoryProvider).unreadCount();
        if (!mounted) break;
        final current = _ref.read(sessionProvider);
        if (!current.isAuthed || current.user?.id != session.user?.id || current.actor != session.actor) break;
        state = n;
      } while (mounted && _refreshAgain && _ref.read(sessionProvider).isAuthed);
    } catch (_) {
      // The next event or foreground poll retries this read.
    } finally {
      _refreshing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else {
      _t?.cancel();
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final unreadBadgeProvider = StateNotifierProvider<UnreadBadge, int>((ref) {
  ref.watch(sessionProvider.select((s) => (s.user?.id, s.actor, s.isAuthed)));
  return UnreadBadge(ref);
});
