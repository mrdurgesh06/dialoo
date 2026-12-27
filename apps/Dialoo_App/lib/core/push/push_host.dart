import 'dart:async';
import 'dart:developer' as developer;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/router/app_router.dart';
import '../../features/auth/application/session_controller.dart';
import '../../features/notifications/notifications_data.dart';
import '../providers.dart';
import '../network/json.dart';
import 'push_service.dart';

class PushHost extends ConsumerStatefulWidget {
  const PushHost({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<PushHost> createState() => _PushHostState();
}

class _PushHostState extends ConsumerState<PushHost>
    with WidgetsBindingObserver {
  StreamSubscription<RemoteMessage>? _foreground;
  StreamSubscription<RemoteMessage>? _opened;
  RemoteMessage? _pending;
  (RemoteMessage, JsonMap)? _banner;
  Timer? _bannerTimer;
  bool _started = false;
  int _generation = 0;
  final _taps = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
  }

  Future<void> _start() async {
    if (_started) return;
    final timing = developer.TimelineTask()..start('Dialoo notification initialization');
    try {
      await initializeForegroundPush();
    } finally {
      timing.finish();
    }
    if (!mounted || _started || !ref.read(pushServiceProvider).available) return;
    _started = true;
    _foreground = FirebaseMessaging.onMessage.listen((message) async {
      final generation = _generation;
      final entry = await _authorized(message, generation);
      if (entry == null || !_current(generation)) return;
      _refresh();
      _bannerTimer?.cancel();
      setState(() => _banner = (message, entry));
      _bannerTimer = Timer(const Duration(seconds: 7), () {
        if (_current(generation)) setState(() => _banner = null);
      });
    });
    _opened = FirebaseMessaging.onMessageOpenedApp.listen((message) => unawaited(_open(message)));
    _sync();
    try {
      final generation = _generation;
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (mounted && generation == _generation && initial != null) await _open(initial);
    } catch (_) {
      debugPrint('Dialoo initial push unavailable.');
    }
  }

  void _refresh() {
    ref.invalidate(notificationsProvider);
    unawaited(ref.read(unreadBadgeProvider.notifier).refresh());
  }

  void _sync() {
    if (!mounted || !_started) return;
    final session = ref.read(sessionProvider);
    final service = ref.read(pushServiceProvider);
    if (session.isAuthed) {
      unawaited(service.register(ref.read(localeProvider).languageCode));
      final pending = _pending;
      if (pending != null) unawaited(_open(pending));
    } else {
      service.deactivate();
      if (session.status == SessionStatus.unauthenticated) _pending = null;
      if (_banner != null) setState(() => _banner = null);
    }
  }

  bool _current(int generation) => mounted && generation == _generation &&
      ref.read(sessionProvider).isAuthed;

  Future<JsonMap?> _authorized(RemoteMessage message, int generation) async {
    final id = int.tryParse('${message.data['notificationId'] ?? ''}');
    if (!_current(generation) || id == null || id <= 0) return null;
    try {
      final result = asMap(await ref.read(apiClientProvider).get('/notifications/$id'));
      return _current(generation) && toInt(result['id']) == id ? result : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _open(RemoteMessage message) async {
    if (!mounted) return;
    final session = ref.read(sessionProvider);
    if (!session.isAuthed || session.actor == null) {
      if (session.status == SessionStatus.loading || session.status == SessionStatus.unavailable) _pending = message;
      return;
    }
    _pending = null;
    final generation = _generation;
    final id = int.tryParse('${message.data['notificationId'] ?? ''}');
    if (id == null || !_taps.add(id)) return;
    if (_taps.length > 64) _taps.remove(_taps.first);
    final entry = await _authorized(message, generation);
    if (entry == null || !_current(generation)) {
      if (_current(generation)) _taps.remove(id);
      return;
    }
    final booking = entry['entity_type'] == 'BOOKING' ? toInt(entry['entity_id']) : null;
    if (booking != null) {
      try { await ref.read(apiClientProvider).get('/bookings/$booking'); }
      catch (_) { if (_current(generation)) _taps.remove(id); return; }
    }
    if (!_current(generation)) return;
    _refresh();
    ref.read(routerProvider).go(routeForPush({
      if (booking != null) 'bookingId': booking,
      'targetScreen': message.data['targetScreen'],
    }, session.actor!));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sync();
      if (mounted && ref.read(sessionProvider).isAuthed) _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider.select((s) => (s.status, s.user?.id, s.actor)),
        (before, after) {
      if (before?.$2 != null && (before?.$2 != after.$2 || before?.$3 != after.$3)) {
        _generation++;
        _taps.clear();
        ref.read(pushServiceProvider).deactivate();
        _pending = null;
        _bannerTimer?.cancel();
        _banner = null;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sync();
      });
    });
    ref.listen(localeProvider, (_, __) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sync();
      });
    });
    final banner = _banner;
    return Stack(children: [
      widget.child,
      if (banner != null)
        Positioned(
            top: 0,
            left: 12,
            right: 12,
            child: SafeArea(
                child: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(12),
              color: Theme.of(context).colorScheme.surface,
              child: ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: Text(toStr(banner.$2['title']) ?? 'Dialoo'),
                subtitle: Text(toStr(banner.$2['body']) ?? ''),
                onTap: () {
                  setState(() => _banner = null);
                  _open(banner.$1);
                },
                trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _banner = null)),
              ),
            ))),
    ]);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _foreground?.cancel();
    _opened?.cancel();
    _bannerTimer?.cancel();
    super.dispose();
  }
}
